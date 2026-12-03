package bf.fasoguardian.telemetrie.infrastructure;

import java.nio.file.Path;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Connexion du serveur au broker MQTT. Sans adresse, l'abonné n'est pas démarré (tests, poste sans broker).
 * Deux façons de s'authentifier : certificat client (Mosquitto de l'équipe, TLS mutuel) ou identifiant et mot de
 * passe dans une connexion TLS (broker en ligne de type EMQX Serverless, qui n'accepte pas les certificats clients).
 *
 * @param url               adresse du broker, {@code ssl://hôte:8883}
 * @param autorite          certificat de l'autorité du broker (PEM) ; absent, les autorités connues de Java
 * @param certificat        certificat client du serveur (PEM), avec {@code cle}
 * @param cle               clé privée du serveur (PEM, PKCS#8)
 * @param utilisateur       identifiant MQTT du serveur, avec {@code motDePasse}
 * @param motDePasse        mot de passe MQTT du serveur
 * @param identifiantClient identifiant de session, propre à chaque instance du serveur
 * @param groupe            groupe d'abonnement partagé, qui répartit les messages entre les instances
 */
@ConfigurationProperties("fasoguardian.mqtt")
public record ProprietesMqtt(String url, Path autorite, Path certificat, Path cle, String utilisateur,
        String motDePasse, String identifiantClient, String groupe) {

    public boolean chiffre() {
        return url != null && url.startsWith("ssl://");
    }

    /** Certificat et clé du serveur fournis : authentification mutuelle TLS. */
    public boolean certificatClient() {
        return renseigne(certificat) && renseigne(cle);
    }

    /** Identifiant et mot de passe fournis : authentification MQTT par mot de passe. */
    public boolean motDePasseClient() {
        return utilisateur != null && !utilisateur.isBlank() && motDePasse != null && !motDePasse.isBlank();
    }

    static boolean renseigne(Path chemin) {
        return chemin != null && !chemin.toString().isBlank();
    }
}
