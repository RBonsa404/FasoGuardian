/*
 * Configuration propre à chaque bracelet, écrite à l'atelier par outils/provisionner.py : identifiant, clés,
 * certificats TLS, adresse du broker (et mot de passe MQTT s'il en demande un), APN, numéro de la passerelle SMS. Elle occupe la dernière page (8 Kio) de
 * chaque banque de flash ; la mise à jour la recopie dans la banque qu'elle remplit, si bien qu'elle reste à la même
 * adresse après la bascule. Format fixe, petit-boutiste, protégé par un CRC-32 (celui de zlib).
 */
#ifndef FG_CONFIG_H
#define FG_CONFIG_H

#include <stdbool.h>
#include <stdint.h>

#define FG_CONFIG_ADRESSE      0x080FE000UL   /* dernière page de la banque active */
#define FG_CONFIG_ADRESSE_AUTRE 0x081FE000UL  /* même page dans la banque inactive */
#define FG_CONFIG_TAILLE       8192U
#define FG_CONFIG_MAGIQUE      0x46434746UL   /* « FGCF » */
#define FG_CONFIG_VERSION      1U
#define FG_CONFIG_PEM_MAX      7168U

/* Options. */
#define FG_OPTION_CAPTEURS_RETRAIT 0x01U /* boucle et électrode câblées ; sinon le bracelet les tient pour fermés */
/* Broker à mot de passe (EMQX Serverless, ADR 0044) : TLS sans certificat client, identifiant MQTT = `identifiant`,
 * mot de passe dans `mqtt_mot_de_passe` ; `pem` ne porte alors que l'autorité du broker. */
#define FG_OPTION_MOT_DE_PASSE     0x02U

typedef struct __attribute__((packed)) {
    uint32_t magique;
    uint16_t version;
    uint16_t options;
    char identifiant[17];
    char apn[33];
    char hote[65];
    uint16_t port;
    char sms_passerelle[21];
    uint8_t cle_privee[32];       /* clé du bracelet (P-256), la même que celle de son certificat TLS */
    uint8_t cle_plateforme[64];   /* clé publique qui signe les commandes, X‖Y */
    uint8_t cle_publication[64];  /* clé publique qui signe les images du logiciel, X‖Y */
    uint16_t taille_autorite;     /* trois PEM mis bout à bout dans `pem` : autorité, certificat, clé */
    uint16_t taille_certificat;
    uint16_t taille_cle;
    char pem[FG_CONFIG_PEM_MAX];
    /* Ajouté après `pem` sans changer de version : sur une page plus ancienne, ces octets valent 0xFF et l'option
     * FG_OPTION_MOT_DE_PASSE est absente, donc ils ne sont pas lus. */
    char mqtt_mot_de_passe[65];
} fg_config_t;

/* Lue en flash et vérifiée au démarrage ; NULL si la page est vide ou abîmée. */
const fg_config_t *fg_config(void);

/* CRC-32 (polynôme réfléchi 0xEDB88320), identique à zlib.crc32. */
uint32_t fg_crc32(const uint8_t *donnees, uint32_t taille);

/* Vérifie une page brute (taille FG_CONFIG_TAILLE) : magique, version, longueurs, CRC des 4 derniers octets. */
bool fg_config_valide(const uint8_t *page);

#endif
