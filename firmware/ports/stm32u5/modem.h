/*
 * Pilote du module SIMCom A7670E-FASE par commandes AT (manuel « A76XX Series AT Command Manual ») : mise en
 * marche, inscription au réseau (4G puis 2G), MQTT sur TLS mutuel natif du module, SMS, GNSS, heure du réseau et
 * téléchargement HTTPS des images de mise à jour. Toutes les fonctions sont bloquantes et prennent le verrou de la
 * liaison : elles s'appellent depuis les tâches, jamais depuis une interruption.
 */
#ifndef FG_MODEM_H
#define FG_MODEM_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#include "../../noyau/fg_types.h"
#include "config.h"

/* Une commande reçue sur fg/<id>/cmd, à remettre au noyau. */
typedef struct {
    char texte[FG_MESSAGE_MAX + 1];
} modem_commande_t;

/* Crée le verrou et la file des commandes ; à appeler avant le lancement des tâches. */
void modem_init(const fg_config_t *config);

/* Tâche du modem : mise en marche, inscription, connexion MQTT, relève de l'état radio, reprise après coupure. */
void modem_tache(void *argument);

/* Commande reçue, si la file en contient une (sans attente). */
bool modem_commande_recue(modem_commande_t *commande);

/* Vrai juste après chaque (re)connexion MQTT, une seule fois : le noyau annonce alors « en ligne ». */
bool modem_vient_de_se_connecter(void);

bool modem_mqtt_connecte(void);
bool modem_publier(const char *flux, const char *message, bool retenu);
bool modem_envoyer_sms(const char *numero, const char *texte);

fg_reseau_t modem_reseau(void);
int modem_rssi_dbm(void);
const char *modem_operateur(void);

/* Heure Unix tirée du réseau ou du GNSS, entretenue par l'horloge des tâches ; 0 tant qu'elle est inconnue. */
uint32_t modem_heure(void);

/* Dernier point du GNSS ; `position->valide` reste faux sans point. */
void modem_position(fg_position_t *position);

/*
 * Télécharge `url` en HTTPS et remet l'image par blocs à `recevoir`, qui renvoie faux pour arrêter. `pendant` est
 * appelée entre deux blocs (lecture du bouton SOS). Renvoie vrai si toute l'image a été remise.
 */
bool modem_telecharger(const char *url, bool (*recevoir)(const uint8_t *donnees, size_t taille), void (*pendant)(void));

/* Réception d'un octet du module (interruption USART1). */
void modem_octet_recu(uint8_t octet);

#endif
