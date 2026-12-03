package bf.fasoguardian.telemetrie;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import java.time.Duration;

import bf.fasoguardian.telemetrie.infrastructure.AbonneMqtt;
import bf.fasoguardian.telemetrie.infrastructure.ProprietesMqtt;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.testcontainers.containers.GenericContainer;
import org.testcontainers.images.builder.Transferable;
import org.testcontainers.utility.DockerImageName;

/**
 * Authentification du serveur par identifiant et mot de passe, comme chez un broker en ligne (EMQX Serverless,
 * ADR 0044) : un broker qui refuse les connexions anonymes accepte le bon mot de passe et refuse le mauvais.
 */
class AbonneMqttMotDePasseIT {

    @SuppressWarnings("resource")
    private static final GenericContainer<?> broker = new GenericContainer<>(DockerImageName.parse("eclipse-mosquitto:2.0"))
            .withExposedPorts(1883)
            .withCopyToContainer(Transferable.of("listener 1883\nallow_anonymous false\npassword_file /mosquitto/config/mots\n"),
                    "/mosquitto/config/mosquitto.conf")
            .withCommand("sh", "-c", "mosquitto_passwd -b -c /mosquitto/config/mots serveur-fg secret-essai"
                    + " && chown mosquitto /mosquitto/config/mots && mosquitto -c /mosquitto/config/mosquitto.conf");

    private static String url;

    @BeforeAll
    static void demarrer() {
        broker.start();
        url = "tcp://" + broker.getHost() + ":" + broker.getMappedPort(1883);
    }

    @AfterAll
    static void arreter() {
        broker.stop();
    }

    @Test
    void leBonMotDePasseOuvreLaConnexion() throws Exception {
        AbonneMqtt abonne = abonne("secret-essai");
        try {
            abonne.demarrer();
            await().atMost(Duration.ofSeconds(20)).until(abonne::connecte);
        } finally {
            abonne.arreter();
        }
    }

    @Test
    void unMauvaisMotDePasseEstRefuse() throws Exception {
        AbonneMqtt abonne = abonne("mauvais");
        try {
            abonne.demarrer();
            await().during(Duration.ofSeconds(3)).atMost(Duration.ofSeconds(5)).until(() -> !abonne.connecte());
            assertThat(abonne.connecte()).isFalse();
        } finally {
            abonne.arreter();
        }
    }

    private static AbonneMqtt abonne(String motDePasse) {
        return new AbonneMqtt(new ProprietesMqtt(url, null, null, null, "serveur-fg", motDePasse, "serveur-" + motDePasse,
                "fg-serveur"), null, (flux, appareil, message) -> { });
    }
}
