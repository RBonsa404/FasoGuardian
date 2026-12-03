package bf.fasoguardian.notifications.infrastructure;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.Map;

import bf.fasoguardian.notifications.ServiceSms;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;
import tools.jackson.databind.json.JsonMapper;

/**
 * Adaptateur SMS Brevo (API « transactionalSMS »). Activé par {@code fasoguardian.sms.adaptateur=brevo}. Le
 * numéro part sans « + » (format attendu par Brevo) ; ni le numéro ni le texte ne sont journalisés. Un refus de
 * Brevo lève une exception, comme une panne réseau : l'appelant décide de la suite.
 */
@Component
@ConditionalOnProperty(name = "fasoguardian.sms.adaptateur", havingValue = "brevo")
public class SmsBrevo implements ServiceSms {

    static final URI ADRESSE = URI.create("https://api.brevo.com/v3/transactionalSMS/send");
    private static final Logger JOURNAL = LoggerFactory.getLogger(SmsBrevo.class);

    private final HttpClient client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5))
            .followRedirects(HttpClient.Redirect.NEVER).build();
    private final URI adresse;
    private final String cle;
    private final String expediteur;
    private final JsonMapper json;

    @Autowired
    SmsBrevo(@Value("${fasoguardian.sms.brevo.cle-api:}") String cle,
            @Value("${fasoguardian.sms.brevo.expediteur:FasoGuard}") String expediteur, JsonMapper json) {
        this(ADRESSE, cle, expediteur, json);
    }

    SmsBrevo(URI adresse, String cle, String expediteur, JsonMapper json) {
        if (cle == null || cle.isBlank()) {
            throw new IllegalStateException("fasoguardian.sms.brevo.cle-api (FG_BREVO_CLE_API) est requise avec l'adaptateur brevo");
        }
        if (expediteur == null || !expediteur.matches("[A-Za-z0-9 ]{1,11}|[0-9]{1,15}")) {
            throw new IllegalStateException("fasoguardian.sms.brevo.expediteur : 11 caractères alphanumériques ou 15 chiffres au plus");
        }
        this.adresse = adresse;
        this.cle = cle.strip();
        this.expediteur = expediteur;
        this.json = json;
    }

    @Override
    public void envoyer(String destinataireE164, String texte) {
        String numero = destinataireE164.startsWith("+") ? destinataireE164.substring(1) : destinataireE164;
        Map<String, Object> corps = new LinkedHashMap<>();
        corps.put("sender", expediteur);
        corps.put("recipient", numero);
        corps.put("content", texte);
        corps.put("type", "transactional");
        corps.put("unicodeEnabled", !texte.chars().allMatch(c -> c < 128));
        HttpRequest requete = HttpRequest.newBuilder(adresse).timeout(Duration.ofSeconds(10))
                .header("api-key", cle).header("content-type", "application/json").header("accept", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(json.writeValueAsString(corps))).build();
        HttpResponse<String> reponse;
        try {
            reponse = client.send(requete, HttpResponse.BodyHandlers.ofString());
        } catch (IOException erreur) {
            throw new IllegalStateException("Brevo injoignable pour l'envoi d'un SMS", erreur);
        } catch (InterruptedException interruption) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException("Envoi du SMS interrompu", interruption);
        }
        if (reponse.statusCode() / 100 != 2) {
            // Seul le code d'erreur de Brevo est journalisé : son message pourrait reprendre le numéro.
            JOURNAL.warn("SMS refusé par Brevo : statut {}, code {}", reponse.statusCode(), codeErreur(reponse.body()));
            throw new IllegalStateException("SMS refusé par Brevo (statut " + reponse.statusCode() + ")");
        }
    }

    private String codeErreur(String corps) {
        try {
            return json.readTree(corps).path("code").asString("inconnu");
        } catch (RuntimeException illisible) {
            return "illisible";
        }
    }
}
