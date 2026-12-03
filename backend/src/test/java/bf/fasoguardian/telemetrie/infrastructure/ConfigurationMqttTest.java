package bf.fasoguardian.telemetrie.infrastructure;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.nio.file.Path;

import org.junit.jupiter.api.Test;
import org.springframework.mock.env.MockEnvironment;

/** Choix de l'authentification auprès du broker selon la configuration. */
class ConfigurationMqttTest {

    private static final String URL = "ssl://broker.exemple:8883";

    @Test
    void sansCertificatNiMotDePasseUnBrokerChiffreEstRefuse() {
        ProprietesMqtt proprietes = new ProprietesMqtt(URL, null, Path.of(""), Path.of(""), "", "", "s", "g");
        assertThatThrownBy(() -> new ConfigurationMqtt().abonneMqtt(proprietes, (f, a, m) -> { }, recette()))
                .isInstanceOf(IllegalStateException.class).hasMessageContaining("identifiant et mot de passe");
    }

    @Test
    void unBrokerEnClairEstRefuseEnRecette() {
        ProprietesMqtt proprietes = new ProprietesMqtt("tcp://broker:1883", null, null, null, "u", "p", "s", "g");
        assertThatThrownBy(() -> new ConfigurationMqtt().abonneMqtt(proprietes, (f, a, m) -> { }, recette()))
                .isInstanceOf(IllegalStateException.class).hasMessageContaining("ssl://");
    }

    @Test
    void lIdentifiantEtLeMotDePasseSuffisentAvecLesAutoritesDeJava() throws Exception {
        ProprietesMqtt proprietes = new ProprietesMqtt(URL, null, null, null, "serveur", "secret", "s", "g");
        assertThat(proprietes.motDePasseClient()).isTrue();
        assertThat(proprietes.certificatClient()).isFalse();
        assertThat(ConfigurationMqtt.tls(proprietes)).isNotNull();
        assertThat(new ConfigurationMqtt().abonneMqtt(proprietes, (f, a, m) -> { }, recette())).isNotNull();
    }

    private static MockEnvironment recette() {
        MockEnvironment environnement = new MockEnvironment();
        environnement.setActiveProfiles("recette");
        return environnement;
    }
}
