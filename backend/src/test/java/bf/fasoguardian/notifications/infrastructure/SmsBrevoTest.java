package bf.fasoguardian.notifications.infrastructure;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicReference;

import com.sun.net.httpserver.HttpServer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

class SmsBrevoTest {

    private final JsonMapper json = JsonMapper.builder().build();
    private final AtomicReference<String> corpsRecu = new AtomicReference<>();
    private final AtomicReference<String> cleRecue = new AtomicReference<>();
    private HttpServer serveur;

    private URI demarrer(int statut, String reponse) throws IOException {
        serveur = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        serveur.createContext("/v3/transactionalSMS/send", echange -> {
            cleRecue.set(echange.getRequestHeaders().getFirst("api-key"));
            corpsRecu.set(new String(echange.getRequestBody().readAllBytes(), StandardCharsets.UTF_8));
            byte[] octets = reponse.getBytes(StandardCharsets.UTF_8);
            echange.sendResponseHeaders(statut, octets.length);
            echange.getResponseBody().write(octets);
            echange.close();
        });
        serveur.start();
        return URI.create("http://127.0.0.1:" + serveur.getAddress().getPort() + "/v3/transactionalSMS/send");
    }

    @AfterEach
    void arreter() {
        if (serveur != null) {
            serveur.stop(0);
        }
    }

    @Test
    void envoie_le_sms_au_format_de_brevo() throws IOException {
        SmsBrevo sms = new SmsBrevo(demarrer(201, "{\"messageId\":1}"), "cle-essai", "FasoGuard", json);

        sms.envoyer("+22670000001", "Votre code FasoGuardian : 123456");

        assertThat(cleRecue.get()).isEqualTo("cle-essai");
        JsonNode corps = json.readTree(corpsRecu.get());
        assertThat(corps.path("recipient").asString()).isEqualTo("22670000001");
        assertThat(corps.path("sender").asString()).isEqualTo("FasoGuard");
        assertThat(corps.path("type").asString()).isEqualTo("transactional");
        assertThat(corps.path("content").asString()).isEqualTo("Votre code FasoGuardian : 123456");
        assertThat(corps.path("unicodeEnabled").asBoolean()).isFalse();
    }

    @Test
    void active_l_unicode_pour_les_accents() throws IOException {
        SmsBrevo sms = new SmsBrevo(demarrer(201, "{}"), "cle-essai", "FasoGuard", json);
        sms.envoyer("+22670000001", "Alerte : sortie de la zone « École »");
        assertThat(json.readTree(corpsRecu.get()).path("unicodeEnabled").asBoolean()).isTrue();
    }

    @Test
    void un_refus_de_brevo_leve_une_exception() throws IOException {
        SmsBrevo sms = new SmsBrevo(demarrer(400, "{\"code\":\"not_enough_credits\",\"message\":\"x\"}"), "cle-essai",
                "FasoGuard", json);
        assertThatThrownBy(() -> sms.envoyer("+22670000001", "code")).isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("400");
    }

    @Test
    void refuse_une_configuration_incomplete() {
        assertThatThrownBy(() -> new SmsBrevo(URI.create("http://x"), "", "FasoGuard", json))
                .isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> new SmsBrevo(URI.create("http://x"), "cle", "FasoGuardianTropLong", json))
                .isInstanceOf(IllegalStateException.class);
    }
}
