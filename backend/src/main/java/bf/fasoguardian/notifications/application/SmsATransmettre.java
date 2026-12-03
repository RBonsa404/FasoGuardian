package bf.fasoguardian.notifications.application;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import bf.fasoguardian.audit.JournalAudit;
import bf.fasoguardian.audit.JournalAudit.Resultat;
import bf.fasoguardian.notifications.ServiceSms;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/**
 * Envoi manuel des SMS ({@code fasoguardian.sms.adaptateur=manuel}) : aucun message ne part sur le réseau. Chacun
 * attend dans la console, où un administrateur le lit et le transmet lui-même au destinataire (appel, messagerie),
 * puis le marque transmis. Solution de démarrage, tant qu'aucun agrégateur SMS n'est payé.
 *
 * <p>Les messages restent en mémoire seulement, 48 heures au plus : rien n'est écrit en base (numéros et codes
 * compris), et un redémarrage du serveur les efface. Chaque consultation et chaque transmission sont journalisées.
 */
@Component
@ConditionalOnProperty(name = "fasoguardian.sms.adaptateur", havingValue = "manuel")
public class SmsATransmettre implements ServiceSms {

    static final Duration CONSERVATION = Duration.ofHours(48);
    private static final int CAPACITE = 500;

    /** Message en attente ; {@code transmisLe} est vide tant que l'administrateur ne l'a pas transmis. */
    public record Message(UUID id, String destinataire, String texte, Instant creeLe, Instant transmisLe) {
    }

    private final Deque<Message> boite = new ArrayDeque<>();
    private final JournalAudit journal;
    private final Clock horloge;

    SmsATransmettre(JournalAudit journal, Clock horloge) {
        this.journal = journal;
        this.horloge = horloge;
    }

    @Override
    public synchronized void envoyer(String destinataireE164, String texte) {
        purger();
        if (boite.size() == CAPACITE) {
            boite.removeFirst();
        }
        boite.addLast(new Message(UUID.randomUUID(), destinataireE164, texte, horloge.instant(), null));
    }

    /** Messages des 48 dernières heures, du plus récent au plus ancien (consultation journalisée). */
    public synchronized List<Message> consulter(UUID administrateur) {
        purger();
        journal.consigner(administrateur, "ADMIN", "SMS_MANUELS_CONSULTES", "SMS", null, Resultat.SUCCES);
        return List.copyOf(boite.reversed());
    }

    /** Marque un message transmis ; vide s'il n'existe plus (effacé ou trop ancien). */
    public synchronized Optional<Message> marquerTransmis(UUID administrateur, UUID id) {
        purger();
        for (Message message : List.copyOf(boite)) {
            if (message.id().equals(id)) {
                Message transmis = message.transmisLe() != null ? message
                        : new Message(message.id(), message.destinataire(), message.texte(), message.creeLe(), horloge.instant());
                remplacer(message, transmis);
                journal.consigner(administrateur, "ADMIN", "SMS_MANUEL_TRANSMIS", "SMS", id.toString(), Resultat.SUCCES);
                return Optional.of(transmis);
            }
        }
        return Optional.empty();
    }

    private void remplacer(Message ancien, Message nouveau) {
        Deque<Message> copie = new ArrayDeque<>();
        boite.forEach(message -> copie.addLast(message == ancien ? nouveau : message));
        boite.clear();
        boite.addAll(copie);
    }

    private void purger() {
        Instant limite = horloge.instant().minus(CONSERVATION);
        while (!boite.isEmpty() && boite.peekFirst().creeLe().isBefore(limite)) {
            boite.removeFirst();
        }
    }
}
