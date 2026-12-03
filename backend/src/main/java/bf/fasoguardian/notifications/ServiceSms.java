package bf.fasoguardian.notifications;

/**
 * Envoi d'un SMS par l'agrégateur retenu (port). Les textes ne contiennent jamais de donnée de santé ni de
 * coordonnée géographique (FG-DOC-06 §6.6). Adaptateurs : « bac à sable » (aucun envoi) et Brevo ; le choix se
 * fait par configuration ({@code fasoguardian.sms.adaptateur}).
 */
public interface ServiceSms {

    void envoyer(String destinataireE164, String texte);
}
