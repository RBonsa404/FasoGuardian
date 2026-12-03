/*
 * Essais sur machine hôte de la partie du port qui ne touche pas au matériel : page de configuration produite par
 * outils/provisionner.py, signatures (micro-ecc face à la bibliothèque « cryptography » de Python), vérification de
 * bout en bout d'une commande signée comme par la plateforme, SMS de repli signé, lecture des réponses du A7670E.
 * Lancé par essais/essais.py, qui prépare les clés et vérifie ce que ce programme écrit.
 *   essais_port <config.bin> <commande.txt> <signature-sortie.bin> <sms-sortie.txt>
 */
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "../../../noyau/fg_commandes.h"
#include "../../../noyau/fg_messages.h"
#include "../../fg_port.h"
#include "../analyse_at.h"
#include "../config.h"
#include "../crypto.h"

static int echecs;
static const fg_config_t *config;

#define VERIFIER(condition)                                                                                            \
    do {                                                                                                               \
        if (!(condition)) {                                                                                            \
            fprintf(stderr, "ÉCHEC ligne %d : %s\n", __LINE__, #condition);                                            \
            echecs++;                                                                                                  \
        }                                                                                                              \
    } while (0)

static bool alea(uint8_t *destination, size_t taille)
{
    FILE *f = fopen("/dev/urandom", "rb");
    bool ok = f != NULL && fread(destination, 1, taille, f) == taille;
    if (f != NULL) {
        fclose(f);
    }
    return ok;
}

/* Le noyau vérifie les commandes par fg_port_verifier : même réalisation que sur la carte. */
bool fg_port_verifier(fg_cle_t cle, const uint8_t *message, size_t taille, const uint8_t signature[FG_SIGNATURE_TAILLE])
{
    return fg_crypto_verifier(cle == FG_CLE_PLATEFORME ? config->cle_plateforme : config->cle_publication, message, taille,
                              signature);
}

static bool signer(const uint8_t *message, size_t taille, uint8_t signature[FG_SIGNATURE_TAILLE])
{
    return fg_crypto_signer(config->cle_privee, message, taille, signature);
}

static uint8_t *lire_fichier(const char *chemin, size_t *taille)
{
    FILE *f = fopen(chemin, "rb");
    if (f == NULL) {
        return NULL;
    }
    static uint8_t contenu[16384];
    *taille = fread(contenu, 1, sizeof contenu - 1, f);
    contenu[*taille] = 0;
    fclose(f);
    return contenu;
}

static void essais_configuration(uint8_t *page)
{
    VERIFIER(fg_config_valide(page));
    config = (const fg_config_t *)page;
    VERIFIER(strcmp(config->identifiant, "FG-ESSAI") == 0);
    VERIFIER(strcmp(config->hote, "broker.essai.bf") == 0);
    VERIFIER(config->port == 8883);
    VERIFIER(strcmp(config->apn, "internet") == 0);
    VERIFIER(strcmp(config->sms_passerelle, "+22670000000") == 0);
    VERIFIER(config->options == FG_OPTION_CAPTEURS_RETRAIT);
    VERIFIER(strncmp(config->pem, "-----BEGIN CERTIFICATE-----", 27) == 0);
    VERIFIER(strncmp(config->pem + config->taille_autorite, "-----BEGIN CERTIFICATE-----", 27) == 0);
    VERIFIER(strncmp(config->pem + config->taille_autorite + config->taille_certificat, "-----BEGIN PRIVATE KEY-----", 27) == 0);
    /* Un octet abîmé suffit à refuser la page. */
    static uint8_t abimee[FG_CONFIG_TAILLE];
    memcpy(abimee, page, sizeof abimee);
    abimee[100] ^= 1U;
    VERIFIER(!fg_config_valide(abimee));
    memset(abimee, 0xFF, sizeof abimee);
    VERIFIER(!fg_config_valide(abimee));
}

/* Page d'un bracelet pour broker à mot de passe : autorité seule dans `pem`, mot de passe après. */
static void essais_configuration_mot_de_passe(const uint8_t *page)
{
    VERIFIER(fg_config_valide(page));
    const fg_config_t *autre = (const fg_config_t *)page;
    VERIFIER(autre->options == FG_OPTION_MOT_DE_PASSE);
    VERIFIER(strcmp(autre->mqtt_mot_de_passe, "Mdp-essai_2026") == 0);
    VERIFIER(autre->taille_autorite > 0U && autre->taille_certificat == 0U && autre->taille_cle == 0U);
    VERIFIER(strncmp(autre->pem, "-----BEGIN CERTIFICATE-----", 27) == 0);
    /* Option présente mais mot de passe vide : page refusée (CRC recalculé pour n'éprouver que cette règle). */
    static uint8_t vide[FG_CONFIG_TAILLE];
    memcpy(vide, page, sizeof vide);
    memset(vide + offsetof(fg_config_t, mqtt_mot_de_passe), 0, sizeof autre->mqtt_mot_de_passe);
    uint32_t crc = fg_crc32(vide, FG_CONFIG_TAILLE - 4U);
    memcpy(vide + FG_CONFIG_TAILLE - 4U, &crc, sizeof crc);
    VERIFIER(!fg_config_valide(vide));
}

static void essais_commande(const char *texte)
{
    /* Commande « alert » signée par la clé de la plateforme, adressée à FG-ESSAI, valable jusqu'en 2033. */
    fg_verificateur_t verificateur;
    fg_cmd_init(&verificateur, "FG-ESSAI");
    static fg_resultat_t resultat;
    fg_cmd_verifier(&verificateur, texte, 1791540000U, &resultat);
    VERIFIER(resultat.rejet == FG_REJET_AUCUN);
    VERIFIER(resultat.code == FG_CMD_ALERT);
    /* La même commande dont un caractère du corps a changé : signature refusée. */
    static char modifiee[FG_MESSAGE_MAX + 1];
    strncpy(modifiee, texte, sizeof modifiee - 1);
    modifiee[3] = modifiee[3] == 'A' ? 'B' : 'A';
    fg_verificateur_t autre;
    fg_cmd_init(&autre, "FG-ESSAI");
    fg_cmd_verifier(&autre, modifiee, 1791540000U, &resultat);
    VERIFIER(resultat.rejet != FG_REJET_AUCUN);
}

static void essais_signature(const char *sortie_signature, const char *sortie_sms)
{
    static const char message[] = "FG1|FG-ESSAI|ALR|SOS|";
    uint8_t signature[64];
    VERIFIER(fg_crypto_signer(config->cle_privee, (const uint8_t *)message, strlen(message), signature));
    FILE *f = fopen(sortie_signature, "wb");
    if (f != NULL) {
        fwrite(signature, 1, sizeof signature, f);
        fclose(f);
    }
    fg_position_t position = {.valide = true, .t = 1791540000U, .lat_e5 = 1237140, .lon_e5 = -151970, .acc_m = 8,
                              .src = FG_SRC_GNSS};
    char sms[200];
    int longueur = fg_sms_alerte(sms, sizeof sms, "FG-ESSAI", FG_EV_SOS, &position, 76, 1791540000U, signer);
    VERIFIER(longueur > 0 && longueur <= 160);
    f = fopen(sortie_sms, "w");
    if (f != NULL && longueur > 0) {
        fputs(sms, f);
        fclose(f);
    }
}

static void essais_analyse(void)
{
    uint32_t heure_unix = 0;
    VERIFIER(at_heure_cclk("+CCLK: \"26/11/26,14:03:22+00\"", &heure_unix) && heure_unix == 1795701802U);
    /* Heure locale avec décalage (+4 quarts d'heure = UTC+1) : ramenée en UTC. */
    VERIFIER(at_heure_cclk("+CCLK: \"26/11/26,15:03:22+04\"", &heure_unix) && heure_unix == 1795701802U);
    VERIFIER(!at_heure_cclk("+CCLK: \"70/01/01,00:00:12+00\"", &heure_unix));
    VERIFIER(at_champ_entier("+CMQTTCONNECT: 0,0", 1) == 0);
    VERIFIER(at_champ_entier("+CMQTTCONNECT: 0,32", 1) == 32);
    VERIFIER(at_champ_entier("+HTTPACTION: 0,200,183424", 2) == 183424);
    VERIFIER(at_champ_entier("+CSQ: 21,99", 0) == 21);
    VERIFIER(at_champ_entier("+CEREG: 0,", 1) == AT_SANS_VALEUR);

    int32_t e5;
    VERIFIER(at_coordonnee("1222.284000", false, &e5) && e5 == 1237140);   /* 12°22,284' */
    VERIFIER(at_coordonnee("00131.182000", true, &e5) && e5 == 151970);    /* 1°31,182' */
    VERIFIER(at_coordonnee("12.371400", false, &e5) && e5 == 1237140);     /* degrés décimaux */
    VERIFIER(at_coordonnee("1.519700", true, &e5) && e5 == 151970);

    fg_position_t position;
    uint32_t heure_point;
    char ddmm[] = "+CGNSSINFO: 2,09,05,00,1222.284000,N,00131.182000,W,261126,140322.0,300.5,0.0,0.0,1.8,1.2,1.3";
    VERIFIER(at_position_gnss(ddmm, 0, &position, &heure_point));
    VERIFIER(position.valide && position.lat_e5 == 1237140 && position.lon_e5 == -151970);
    VERIFIER(heure_point == 1795701802U && position.t == heure_point && position.acc_m == 6);
    /* Variante avec un champ de satellites Galileo et des degrés décimaux. */
    char decimal[] = "+CGNSSINFO: 3,10,04,02,01,12.371400,N,1.519700,W,261126,140322.00,301.2,0.0,,1.1,0.8,0.7";
    VERIFIER(at_position_gnss(decimal, 0, &position, &heure_point) && position.lat_e5 == 1237140 && position.lon_e5 == -151970);
    char sans_point[] = "+CGNSSINFO: ,,,,,,,,,,,,,,,";
    VERIFIER(!at_position_gnss(sans_point, 1795701802U, &position, &heure_point) && !position.valide);
}

int main(int argc, char **argv)
{
    if (argc != 5 && argc != 6) {
        fprintf(stderr, "usage : essais_port config.bin commande.txt signature.bin sms.txt [config-mot-de-passe.bin]\n");
        return 2;
    }
    fg_crypto_init(alea);
    size_t taille = 0;
    uint8_t *page = lire_fichier(argv[1], &taille);
    VERIFIER(page != NULL && taille == FG_CONFIG_TAILLE);
    if (page == NULL || taille != FG_CONFIG_TAILLE) {
        return 1;
    }
    static uint8_t copie[FG_CONFIG_TAILLE];
    memcpy(copie, page, sizeof copie);
    essais_configuration(copie);
    /* Une page sans l'option mot de passe reste valide : les octets ajoutés après `pem` y valent 0xFF. */
    VERIFIER((config->options & FG_OPTION_MOT_DE_PASSE) == 0U);
    if (argc == 6) {
        size_t taille_mdp = 0;
        uint8_t *page_mdp = lire_fichier(argv[5], &taille_mdp);
        VERIFIER(page_mdp != NULL && taille_mdp == FG_CONFIG_TAILLE);
        if (page_mdp != NULL && taille_mdp == FG_CONFIG_TAILLE) {
            essais_configuration_mot_de_passe(page_mdp);
        }
    }
    size_t taille_commande = 0;
    const char *commande = (const char *)lire_fichier(argv[2], &taille_commande);
    VERIFIER(commande != NULL);
    if (commande != NULL) {
        essais_commande(commande);
    }
    essais_signature(argv[3], argv[4]);
    essais_analyse();
    if (echecs > 0) {
        fprintf(stderr, "%d échec(s)\n", echecs);
        return 1;
    }
    printf("essais du port : tout est conforme\n");
    return 0;
}
