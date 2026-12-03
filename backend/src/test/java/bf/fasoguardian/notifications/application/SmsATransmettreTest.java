package bf.fasoguardian.notifications.application;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.OptionalLong;
import java.util.UUID;

import bf.fasoguardian.audit.JournalAudit;
import bf.fasoguardian.notifications.application.SmsATransmettre.Message;
import org.junit.jupiter.api.Test;

class SmsATransmettreTest {

    private static final UUID ADMIN = UUID.randomUUID();

    private final List<String> journal = new ArrayList<>();
    private final JournalAudit audit = new JournalAudit() {
        @Override
        public void consigner(UUID acteurId, String role, String action, String typeCible, String cibleId, Resultat resultat) {
            journal.add(action);
        }

        @Override
        public OptionalLong premiereEntreeAlteree() {
            return OptionalLong.empty();
        }
    };
    private Instant maintenant = Instant.parse("2026-12-03T10:00:00Z");
    private final Clock horloge = new Clock() {
        @Override
        public Instant instant() {
            return maintenant;
        }

        @Override
        public java.time.ZoneId getZone() {
            return ZoneOffset.UTC;
        }

        @Override
        public Clock withZone(java.time.ZoneId zone) {
            return this;
        }
    };
    private final SmsATransmettre boite = new SmsATransmettre(audit, horloge);

    @Test
    void lesMessagesAttendentDuPlusRecentAuPlusAncienEtLaConsultationEstJournalisee() {
        boite.envoyer("+22670000001", "code 111111");
        maintenant = maintenant.plusSeconds(60);
        boite.envoyer("+22670000002", "code 222222");

        List<Message> messages = boite.consulter(ADMIN);

        assertThat(messages).extracting(Message::destinataire).containsExactly("+22670000002", "+22670000001");
        assertThat(messages).allMatch(message -> message.transmisLe() == null);
        assertThat(journal).containsExactly("SMS_MANUELS_CONSULTES");
    }

    @Test
    void unMessageMarqueTransmisLeResteEtLActionEstJournalisee() {
        boite.envoyer("+22670000001", "code 111111");
        UUID id = boite.consulter(ADMIN).getFirst().id();
        maintenant = maintenant.plusSeconds(30);

        assertThat(boite.marquerTransmis(ADMIN, id)).hasValueSatisfying(m -> assertThat(m.transmisLe()).isEqualTo(maintenant));
        assertThat(boite.consulter(ADMIN).getFirst().transmisLe()).isEqualTo(maintenant);
        assertThat(boite.marquerTransmis(ADMIN, UUID.randomUUID())).isEmpty();
        assertThat(journal).contains("SMS_MANUEL_TRANSMIS");
    }

    @Test
    void lesMessagesDePlusDe48HeuresDisparaissent() {
        boite.envoyer("+22670000001", "ancien");
        maintenant = maintenant.plus(SmsATransmettre.CONSERVATION).plus(Duration.ofMinutes(1));
        boite.envoyer("+22670000002", "récent");

        assertThat(boite.consulter(ADMIN)).extracting(Message::texte).containsExactly("récent");
    }
}
