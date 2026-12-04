package bf.fasoguardian.alertes.infrastructure;

import bf.fasoguardian.alertes.application.PasserelleFds;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

/**
 * Passerelle vers les forces de sécurité, selon le réglage {@code fasoguardian.alertes.fds.liaison-directe}.
 *
 * <p>Fermée (par défaut) : c'est l'état réel du projet, aucune convention n'est signée avec la Police nationale ni la
 * Gendarmerie (FG-DOC-04 §6). Toute transmission est refusée ; le parent remet lui-même le dossier, et l'agent le
 * retrouve par sa référence.
 *
 * <p>Ouverte : le dossier d'un signalement est déposé, chiffré, dans l'espace des forces de sécurité de la console dès
 * sa création. Les agents au rôle FDS le voient dans la liste des dossiers reçus et le téléchargent sans attendre que
 * le parent le leur remette. Le dépôt lui-même est fait par l'escalade (le dossier chiffré est enregistré avec le
 * signalement) ; rien ne sort de la plateforme. À n'ouvrir que si les comptes FDS de la console sont tenus par un point
 * de contact habilité, ou pour une démonstration : cela ne vaut pas convention avec les forces de sécurité.
 */
@Component
class LiaisonDirecteFds implements PasserelleFds {

    private static final Logger JOURNAL = LoggerFactory.getLogger(LiaisonDirecteFds.class);

    private volatile boolean ouverte;

    LiaisonDirecteFds(@Value("${fasoguardian.alertes.fds.liaison-directe:false}") boolean ouverte) {
        this.ouverte = ouverte;
    }

    @Override
    public boolean conventionActive() {
        return ouverte;
    }

    @Override
    public void transmettre(String reference, byte[] dossierPdf) {
        if (!ouverte) {
            throw new IllegalStateException("Aucune convention active avec les forces de sécurité");
        }
        JOURNAL.info("Dossier {} déposé dans l'espace des forces de sécurité ({} octets)", reference, dossierPdf.length);
    }
}
