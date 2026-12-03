/*
 * Pilote AT du SIMCom A7670E-FASE. Une seule liaison série, partagée par deux tâches : la tâche du modem (mise en
 * marche, inscription, connexion, relève radio) et la tâche du bracelet (publication, SMS, position). Chaque
 * commande prend le verrou ; une suite qui doit rester d'un seul tenant (publication, SMS, téléchargement) le
 * garde de bout en bout (verrou récursif).
 *
 * Les messages non sollicités (URC) peuvent arriver au milieu de n'importe quelle réponse : tout lecteur de ligne
 * les remet à `traiter_urc`, qui note les résultats attendus par ailleurs (+CMQTTCONNECT, +CMQTTSUB…) et range les
 * commandes reçues de la plateforme dans une file.
 */
#include "modem.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "FreeRTOS.h"
#include "queue.h"
#include "semphr.h"
#include "task.h"

#include "../../noyau/fg_messages.h"
#include "../../noyau/fg_ota.h"
#include "analyse_at.h"
#include "carte.h"

/* ------------------------------------------------------------------ délais (A76XX Hardware Design, AT Manual) */
#define DELAI_COMMANDE_MS     5000U
#define DELAI_INSCRIPTION_S   180U
#define DELAI_CONNEXION_MS    45000U
#define DELAI_PUBLICATION_MS  20000U
#define DELAI_SMS_MS          60000U
#define DELAI_HTTP_MS         120000U
#define RELEVE_RADIO_S        15U
#define RECALAGE_HEURE_S      3600U
#define BLOC_HTTP             1024U

#define SANS_RESULTAT         AT_SANS_VALEUR

/* ------------------------------------------------------------------ réception */
#define TAMPON_TAILLE 4096U
static volatile uint8_t tampon[TAMPON_TAILLE];
static volatile uint32_t tete;   /* écrit par l'interruption */
static volatile uint32_t queue_; /* lu par les tâches */

void modem_octet_recu(uint8_t octet)
{
    uint32_t suivante = (tete + 1U) % TAMPON_TAILLE;
    if (suivante != queue_) { /* tampon plein : l'octet est perdu, la commande en cours échouera sur délai */
        tampon[tete] = octet;
        tete = suivante;
    }
}

static bool octet_disponible(uint8_t *octet)
{
    if (queue_ == tete) {
        return false;
    }
    *octet = tampon[queue_];
    queue_ = (queue_ + 1U) % TAMPON_TAILLE;
    return true;
}

static bool lire_octet(uint8_t *octet, uint32_t delai_ms)
{
    TickType_t fin = xTaskGetTickCount() + pdMS_TO_TICKS(delai_ms);
    while (!octet_disponible(octet)) {
        if ((int32_t)(xTaskGetTickCount() - fin) >= 0) {
            return false;
        }
        vTaskDelay(1);
    }
    return true;
}

/* ------------------------------------------------------------------ état partagé */
static const fg_config_t *config;
static SemaphoreHandle_t verrou;
static QueueHandle_t commandes;

static volatile bool allume;
static volatile bool inscrit;
static volatile bool mqtt_connecte;
static volatile bool annonce_a_faire;
static volatile bool gnss_pret;
static volatile fg_reseau_t reseau = FG_NET_AUCUN;
static volatile int rssi_dbm;
static char operateur[33];

/* Heure : référence Unix et compteur de ticks au moment du recalage. */
static volatile uint32_t heure_reference;
static volatile TickType_t tick_reference;

/* Résultats d'URC attendus par une autre fonction. */
static volatile int code_start = SANS_RESULTAT;
static volatile int code_connexion = SANS_RESULTAT;
static volatile int code_abonnement = SANS_RESULTAT;
static volatile int code_publication = SANS_RESULTAT;
static volatile int code_http = SANS_RESULTAT;
static volatile uint32_t longueur_http;

/* Message MQTT en cours de réception. */
static char rx_sujet[96];
static modem_commande_t rx_message;
static size_t rx_longueur;

static void prendre(void)
{
    xSemaphoreTakeRecursive(verrou, portMAX_DELAY);
}

static void rendre(void)
{
    xSemaphoreGiveRecursive(verrou);
}

/* ------------------------------------------------------------------ lignes */
static char ligne[600];
static size_t ligne_longueur;

static void lire_brut(char *destination, size_t taille, size_t capacite)
{
    for (size_t i = 0; i < taille; i++) {
        uint8_t octet = 0;
        if (!lire_octet(&octet, 2000)) {
            break;
        }
        if (i + 1U < capacite) {
            destination[i] = (char)octet;
            destination[i + 1U] = '\0';
        }
    }
}

static bool commence(const char *texte, const char *prefixe)
{
    return strncmp(texte, prefixe, strlen(prefixe)) == 0;
}

static bool traiter_urc(const char *texte)
{
    if (commence(texte, "+CMQTTRXSTART:")) {
        rx_sujet[0] = '\0';
        rx_message.texte[0] = '\0';
        rx_longueur = 0;
        return true;
    }
    if (commence(texte, "+CMQTTRXTOPIC:")) {
        int n = at_champ_entier(texte, 1);
        if (n > 0) {
            lire_brut(rx_sujet, (size_t)n, sizeof rx_sujet);
        }
        return true;
    }
    if (commence(texte, "+CMQTTRXPAYLOAD:")) {
        int n = at_champ_entier(texte, 1);
        if (n > 0) {
            char *suite = rx_message.texte + rx_longueur;
            size_t reste = sizeof rx_message.texte - rx_longueur;
            lire_brut(suite, (size_t)n, reste);
            rx_longueur = strlen(rx_message.texte);
        }
        return true;
    }
    if (commence(texte, "+CMQTTRXEND:")) {
        size_t l = strlen(rx_sujet);
        if (l >= 4U && strcmp(rx_sujet + l - 4U, "/cmd") == 0 && rx_longueur > 0U && rx_longueur <= FG_MESSAGE_MAX) {
            xQueueSend(commandes, &rx_message, 0);
        }
        return true;
    }
    if (commence(texte, "+CMQTTCONNLOST:") || commence(texte, "+CMQTTNONET")) {
        mqtt_connecte = false;
        return true;
    }
    if (commence(texte, "+CMQTTSTART:")) {
        code_start = at_champ_entier(texte, 0);
        return true;
    }
    if (commence(texte, "+CMQTTCONNECT:")) {
        code_connexion = at_champ_entier(texte, 1);
        return true;
    }
    if (commence(texte, "+CMQTTSUB:")) {
        code_abonnement = at_champ_entier(texte, 1);
        return true;
    }
    if (commence(texte, "+CMQTTPUB:")) {
        code_publication = at_champ_entier(texte, 1);
        return true;
    }
    if (commence(texte, "+HTTPACTION:")) {
        code_http = at_champ_entier(texte, 1);
        int n = at_champ_entier(texte, 2);
        longueur_http = n > 0 ? (uint32_t)n : 0U;
        return true;
    }
    if (commence(texte, "+CGNSSPWR: READY")) {
        gnss_pret = true;
        return true;
    }
    /* Annonces sans suite pour le bracelet. */
    static const char *const ignorees[] = {"RDY", "*ATREADY", "PB DONE", "SMS DONE", "+CMTI:", "+CGEV:", "+CTZV:", "*PSUTTZ",
                                            "DST:", "+CPIN: READY", "+CMQTTSTOP:", "+CMQTTDISC:", "+CMQTTREL", "+CGNSSPWR:"};
    for (size_t i = 0; i < sizeof ignorees / sizeof ignorees[0]; i++) {
        if (commence(texte, ignorees[i])) {
            return true;
        }
    }
    return false;
}

/* Ligne suivante, sans les fins de ligne ; faux au bout du délai. Les lignes vides sont sautées. */
static bool lire_ligne(char *destination, size_t capacite, uint32_t delai_ms)
{
    TickType_t fin = xTaskGetTickCount() + pdMS_TO_TICKS(delai_ms);
    for (;;) {
        uint8_t octet;
        if (!octet_disponible(&octet)) {
            if ((int32_t)(xTaskGetTickCount() - fin) >= 0) {
                return false;
            }
            vTaskDelay(1);
            continue;
        }
        if (octet == '\r') {
            continue;
        }
        if (octet == '\n') {
            if (ligne_longueur == 0U) {
                continue;
            }
            ligne[ligne_longueur] = '\0';
            ligne_longueur = 0;
            strncpy(destination, ligne, capacite - 1U);
            destination[capacite - 1U] = '\0';
            return true;
        }
        if (ligne_longueur + 1U < sizeof ligne) {
            ligne[ligne_longueur++] = (char)octet;
        }
    }
}

/* Traite tout ce qui est déjà arrivé (URC), sans attendre. */
static void pomper(void)
{
    char texte[sizeof ligne];
    prendre();
    while (lire_ligne(texte, sizeof texte, 0)) {
        traiter_urc(texte);
    }
    rendre();
}

static void envoyer(const char *texte, size_t taille)
{
    HAL_UART_Transmit(&carte_uart, (const uint8_t *)texte, (uint16_t)taille, 5000);
}

typedef enum { AT_OK, AT_ERREUR, AT_DELAI } at_issue_t;

/*
 * Envoie `commande` (sans le retour chariot) et attend OK ou ERROR. Une ligne qui commence par `prefixe` est
 * recopiée dans `reponse`.
 */
static at_issue_t commande(const char *texte, const char *prefixe, char *reponse, size_t capacite, uint32_t delai_ms)
{
    prendre();
    char lu[sizeof ligne];
    while (lire_ligne(lu, sizeof lu, 0)) {
        traiter_urc(lu);
    }
    envoyer(texte, strlen(texte));
    envoyer("\r", 1);
    at_issue_t issue = AT_DELAI;
    while (lire_ligne(lu, sizeof lu, delai_ms)) {
        if (strcmp(lu, "OK") == 0) {
            issue = AT_OK;
            break;
        }
        if (strcmp(lu, "ERROR") == 0 || commence(lu, "+CME ERROR") || commence(lu, "+CMS ERROR")) {
            issue = AT_ERREUR;
            break;
        }
        if (prefixe != NULL && reponse != NULL && commence(lu, prefixe)) {
            strncpy(reponse, lu, capacite - 1U);
            reponse[capacite - 1U] = '\0';
            continue;
        }
        traiter_urc(lu);
    }
    rendre();
    return issue;
}

static bool ok(const char *texte)
{
    return commande(texte, NULL, NULL, 0, DELAI_COMMANDE_MS) == AT_OK;
}

/* Attend l'invite « > » qui précède des données. */
static bool attendre_invite(uint32_t delai_ms)
{
    TickType_t fin = xTaskGetTickCount() + pdMS_TO_TICKS(delai_ms);
    while ((int32_t)(xTaskGetTickCount() - fin) < 0) {
        uint8_t octet;
        if (!lire_octet(&octet, 50)) {
            continue;
        }
        if (octet == '>') {
            ligne_longueur = 0;
            return true;
        }
        if (octet == '\n') {
            if (ligne_longueur > 0U) {
                ligne[ligne_longueur] = '\0';
                ligne_longueur = 0;
                if (strcmp(ligne, "ERROR") == 0 || commence(ligne, "+CME ERROR")) {
                    return false;
                }
                traiter_urc(ligne);
            }
        } else if (octet != '\r' && ligne_longueur + 1U < sizeof ligne) {
            ligne[ligne_longueur++] = (char)octet;
        }
    }
    return false;
}

/* « AT+XXX=…,<taille> », invite, données brutes, puis OK. */
static bool commande_avec_donnees(const char *texte, const char *donnees, size_t taille)
{
    prendre();
    envoyer(texte, strlen(texte));
    envoyer("\r", 1);
    bool reussi = attendre_invite(DELAI_COMMANDE_MS);
    if (reussi) {
        envoyer(donnees, taille);
        char lu[sizeof ligne];
        reussi = false;
        while (lire_ligne(lu, sizeof lu, DELAI_COMMANDE_MS)) {
            if (strcmp(lu, "OK") == 0) {
                reussi = true;
                break;
            }
            if (strcmp(lu, "ERROR") == 0 || commence(lu, "+CME ERROR")) {
                break;
            }
            traiter_urc(lu);
        }
    }
    rendre();
    return reussi;
}

/* Attend qu'une URC remplisse `code`, en traitant tout ce qui arrive. */
static int attendre_code(volatile int *code, uint32_t delai_ms)
{
    TickType_t fin = xTaskGetTickCount() + pdMS_TO_TICKS(delai_ms);
    while (*code == SANS_RESULTAT && (int32_t)(xTaskGetTickCount() - fin) < 0) {
        pomper();
        vTaskDelay(pdMS_TO_TICKS(20));
    }
    return *code;
}

/* ------------------------------------------------------------------ heure */
static void recaler(uint32_t unix)
{
    taskENTER_CRITICAL();
    heure_reference = unix;
    tick_reference = xTaskGetTickCount();
    taskEXIT_CRITICAL();
}

uint32_t modem_heure(void)
{
    taskENTER_CRITICAL();
    uint32_t reference = heure_reference;
    TickType_t depuis = xTaskGetTickCount() - tick_reference;
    taskEXIT_CRITICAL();
    return reference == 0U ? 0U : reference + (uint32_t)(depuis / configTICK_RATE_HZ);
}

static void relever_heure(void)
{
    char reponse[64] = "";
    uint32_t heure_unix;
    if (commande("AT+CCLK?", "+CCLK:", reponse, sizeof reponse, DELAI_COMMANDE_MS) == AT_OK && at_heure_cclk(reponse, &heure_unix)) {
        recaler(heure_unix);
    }
}

/* ------------------------------------------------------------------ radio */
static void relever_radio(void)
{
    char reponse[96] = "";
    bool est_inscrit = false;
    if (commande("AT+CEREG?", "+CEREG:", reponse, sizeof reponse, DELAI_COMMANDE_MS) == AT_OK) {
        int etat = at_champ_entier(reponse, 1);
        est_inscrit = etat == 1 || etat == 5;
    }
    if (!est_inscrit && commande("AT+CREG?", "+CREG:", reponse, sizeof reponse, DELAI_COMMANDE_MS) == AT_OK) {
        int etat = at_champ_entier(reponse, 1);
        est_inscrit = etat == 1 || etat == 5;
    }
    inscrit = est_inscrit;

    if (commande("AT+CSQ", "+CSQ:", reponse, sizeof reponse, DELAI_COMMANDE_MS) == AT_OK) {
        int brut = at_champ_entier(reponse, 0);
        rssi_dbm = brut >= 0 && brut <= 31 ? -113 + 2 * brut : 0;
    }
    if (commande("AT+CPSI?", "+CPSI:", reponse, sizeof reponse, DELAI_COMMANDE_MS) == AT_OK) {
        const char *mode = reponse + strlen("+CPSI:");
        while (*mode == ' ') {
            mode++;
        }
        reseau = commence(mode, "LTE") ? FG_NET_4G : commence(mode, "GSM") ? FG_NET_2G : commence(mode, "WCDMA") ? FG_NET_3G
                                                                                                         : FG_NET_AUCUN;
        if (!est_inscrit) {
            reseau = FG_NET_AUCUN;
        }
    }
    if (est_inscrit && commande("AT+COPS?", "+COPS:", reponse, sizeof reponse, DELAI_COMMANDE_MS) == AT_OK) {
        const char *debut = strchr(reponse, '"');
        const char *fin = debut != NULL ? strchr(debut + 1, '"') : NULL;
        if (debut != NULL && fin != NULL && (size_t)(fin - debut - 1) < sizeof operateur) {
            prendre();
            memcpy(operateur, debut + 1, (size_t)(fin - debut - 1));
            operateur[fin - debut - 1] = '\0';
            rendre();
        }
    }
}

fg_reseau_t modem_reseau(void)
{
    return reseau;
}

int modem_rssi_dbm(void)
{
    return rssi_dbm;
}

const char *modem_operateur(void)
{
    return operateur;
}

/* ------------------------------------------------------------------ marche et arrêt */
static bool module_en_marche(void)
{
    return HAL_GPIO_ReadPin(CARTE_STATUS_PORT, CARTE_STATUS_BROCHE) == GPIO_PIN_SET;
}

static void eteindre(void)
{
    mqtt_connecte = false;
    inscrit = false;
    gnss_pret = false;
    reseau = FG_NET_AUCUN;
    if (allume && module_en_marche()) {
        commande("AT+CPOF", NULL, NULL, 0, 10000);
        for (int i = 0; i < 100 && module_en_marche(); i++) {
            vTaskDelay(pdMS_TO_TICKS(100));
        }
    }
    HAL_GPIO_WritePin(CARTE_MODEM_EN_PORT, CARTE_MODEM_EN_BROCHE, GPIO_PIN_RESET);
    allume = false;
    vTaskDelay(pdMS_TO_TICKS(2000)); /* réservoir de 660 µF déchargé avant une nouvelle mise sous tension */
}

static bool allumer(void)
{
    HAL_GPIO_WritePin(CARTE_MODEM_EN_PORT, CARTE_MODEM_EN_BROCHE, GPIO_PIN_SET);
    vTaskDelay(pdMS_TO_TICKS(200)); /* montée de l'interrupteur (13 ms) et du réservoir */
    if (!module_en_marche()) {
        /* PWRKEY tiré à la masse pendant 500 ms (≥ 50 ms exigés). */
        HAL_GPIO_WritePin(CARTE_PWRKEY_PORT, CARTE_PWRKEY_BROCHE, GPIO_PIN_SET);
        vTaskDelay(pdMS_TO_TICKS(500));
        HAL_GPIO_WritePin(CARTE_PWRKEY_PORT, CARTE_PWRKEY_BROCHE, GPIO_PIN_RESET);
        for (int i = 0; i < 150 && !module_en_marche(); i++) {
            vTaskDelay(pdMS_TO_TICKS(100));
        }
    }
    if (!module_en_marche()) {
        return false;
    }
    allume = true;
    /* L'UART du module répond quelques secondes après STATUS. */
    for (int essai = 0; essai < 40; essai++) {
        if (commande("AT", NULL, NULL, 0, 500) == AT_OK) {
            return true;
        }
        vTaskDelay(pdMS_TO_TICKS(500));
    }
    return false;
}

static bool configurer(void)
{
    char texte[96];
    ok("ATE0");
    ok("AT+CMEE=2");
    ok("AT+IFC=0,0");
    /* La SIM peut demander quelques secondes après la mise en marche. */
    bool sim_prete = false;
    for (int essai = 0; essai < 20 && !sim_prete; essai++) {
        char reponse[48] = "";
        sim_prete = commande("AT+CPIN?", "+CPIN:", reponse, sizeof reponse, DELAI_COMMANDE_MS) == AT_OK
                    && strstr(reponse, "READY") != NULL;
        if (!sim_prete) {
            vTaskDelay(pdMS_TO_TICKS(1000));
        }
    }
    if (!sim_prete) {
        return false;
    }
    ok("AT+CNMP=2");   /* choix automatique : 4G, sinon 2G */
    ok("AT+CTZU=1");   /* heure du réseau */
    snprintf(texte, sizeof texte, "AT+CGDCONT=1,\"IP\",\"%s\"", config->apn);
    ok(texte);
    ok("AT+CMGF=1");
    ok("AT+CSCS=\"GSM\"");
    ok("AT+COPS=3,0"); /* nom long de l'opérateur */
    /* Antenne GNSS active alimentée par VDD_AUX (té de polarisation, SIMCom figure 34), puis récepteur. */
    ok("AT+CVAUXV=3000");
    ok("AT+CVAUXS=1");
    ok("AT+CGNSSPWR=1");
    return true;
}

/* ------------------------------------------------------------------ TLS et MQTT */
static bool deposer_certificat(const char *nom, const char *pem, uint16_t taille)
{
    char texte[64];
    snprintf(texte, sizeof texte, "AT+CCERTDELE=\"%s\"", nom);
    commande(texte, NULL, NULL, 0, DELAI_COMMANDE_MS); /* absent au premier démarrage : erreur sans conséquence */
    snprintf(texte, sizeof texte, "AT+CCERTDOWN=\"%s\",%u", nom, (unsigned)taille);
    return commande_avec_donnees(texte, pem, taille);
}

static bool mot_de_passe(void)
{
    return (config->options & FG_OPTION_MOT_DE_PASSE) != 0U;
}

static bool preparer_tls(void)
{
    static bool deposes;
    if (!deposes) {
        const char *pem = config->pem;
        deposes = deposer_certificat("fg-ca.pem", pem, config->taille_autorite);
        if (deposes && !mot_de_passe()) {
            deposes = deposer_certificat("fg-client.pem", pem + config->taille_autorite, config->taille_certificat)
                      && deposer_certificat("fg-client.key", pem + config->taille_autorite + config->taille_certificat,
                                            config->taille_cle);
        }
        if (!deposes) {
            return false;
        }
    }
    if (mot_de_passe()) {
        /* Contexte 0 : broker en ligne, TLS 1.2, seul le broker présente un certificat (authmode 1) ; le nom
         * envoyé par SNI lui permet de présenter le bon. */
        return ok("AT+CSSLCFG=\"sslversion\",0,4") && ok("AT+CSSLCFG=\"authmode\",0,1")
               && ok("AT+CSSLCFG=\"cacert\",0,\"fg-ca.pem\"") && ok("AT+CSSLCFG=\"ignorelocaltime\",0,1")
               && ok("AT+CSSLCFG=\"enableSNI\",0,1");
    }
    /* Contexte 0 : broker de l'équipe, TLS 1.2, authentification mutuelle. */
    return ok("AT+CSSLCFG=\"sslversion\",0,4") && ok("AT+CSSLCFG=\"authmode\",0,2")
           && ok("AT+CSSLCFG=\"cacert\",0,\"fg-ca.pem\"") && ok("AT+CSSLCFG=\"clientcert\",0,\"fg-client.pem\"")
           && ok("AT+CSSLCFG=\"clientkey\",0,\"fg-client.key\"") && ok("AT+CSSLCFG=\"ignorelocaltime\",0,1")
           && ok("AT+CSSLCFG=\"enableSNI\",0,1");
}

static void liberer_mqtt(void)
{
    mqtt_connecte = false;
    commande("AT+CMQTTDISC=0,60", NULL, NULL, 0, DELAI_COMMANDE_MS);
    commande("AT+CMQTTREL=0", NULL, NULL, 0, DELAI_COMMANDE_MS);
    commande("AT+CMQTTSTOP", NULL, NULL, 0, DELAI_COMMANDE_MS);
    vTaskDelay(pdMS_TO_TICKS(500));
    pomper();
}

static bool connecter_mqtt(void)
{
    char texte[224];
    char sujet[48];
    if (!preparer_tls()) {
        return false;
    }
    liberer_mqtt();
    code_start = SANS_RESULTAT;
    if (!ok("AT+CMQTTSTART") || attendre_code(&code_start, 10000) != 0) {
        return false;
    }
    snprintf(texte, sizeof texte, "AT+CMQTTACCQ=0,\"%s\",1", config->identifiant);
    if (!ok(texte) || !ok("AT+CMQTTSSLCFG=0,0")) {
        return false;
    }
    /* Dernière volonté : « hors ligne », QoS 1. */
    char volonte[64];
    int longueur = fg_msg_etat(volonte, sizeof volonte, false, FG_VERSION);
    snprintf(sujet, sizeof sujet, "fg/%s/status", config->identifiant);
    snprintf(texte, sizeof texte, "AT+CMQTTWILLTOPIC=0,%u", (unsigned)strlen(sujet));
    if (longueur <= 0 || !commande_avec_donnees(texte, sujet, strlen(sujet))) {
        return false;
    }
    snprintf(texte, sizeof texte, "AT+CMQTTWILLMSG=0,%d,1", longueur);
    if (!commande_avec_donnees(texte, volonte, (size_t)longueur)) {
        return false;
    }
    /* Session persistante (clean_session = 0), maintien de 60 s. */
    code_connexion = SANS_RESULTAT;
    if (mot_de_passe()) {
        /* Identifiant MQTT = numéro du bracelet : l'ACL du broker ne lui ouvre que fg/<numéro>/…. */
        snprintf(texte, sizeof texte, "AT+CMQTTCONNECT=0,\"tcp://%s:%u\",60,0,\"%s\",\"%s\"", config->hote,
                 (unsigned)config->port, config->identifiant, config->mqtt_mot_de_passe);
    } else {
        snprintf(texte, sizeof texte, "AT+CMQTTCONNECT=0,\"tcp://%s:%u\",60,0", config->hote, (unsigned)config->port);
    }
    if (!ok(texte) || attendre_code(&code_connexion, DELAI_CONNEXION_MS) != 0) {
        return false;
    }
    snprintf(sujet, sizeof sujet, "fg/%s/cmd", config->identifiant);
    snprintf(texte, sizeof texte, "AT+CMQTTSUBTOPIC=0,%u,1", (unsigned)strlen(sujet));
    code_abonnement = SANS_RESULTAT;
    if (!commande_avec_donnees(texte, sujet, strlen(sujet)) || !ok("AT+CMQTTSUB=0")
        || attendre_code(&code_abonnement, DELAI_PUBLICATION_MS) != 0) {
        return false;
    }
    mqtt_connecte = true;
    annonce_a_faire = true;
    return true;
}

bool modem_mqtt_connecte(void)
{
    return mqtt_connecte;
}

bool modem_vient_de_se_connecter(void)
{
    if (annonce_a_faire && mqtt_connecte) {
        annonce_a_faire = false;
        return true;
    }
    return false;
}

bool modem_publier(const char *flux, const char *message, bool retenu)
{
    if (!mqtt_connecte) {
        return false;
    }
    char texte[64];
    char sujet[48];
    snprintf(sujet, sizeof sujet, "fg/%s/%s", config->identifiant, flux);
    prendre();
    bool reussi = false;
    snprintf(texte, sizeof texte, "AT+CMQTTTOPIC=0,%u", (unsigned)strlen(sujet));
    if (commande_avec_donnees(texte, sujet, strlen(sujet))) {
        snprintf(texte, sizeof texte, "AT+CMQTTPAYLOAD=0,%u", (unsigned)strlen(message));
        if (commande_avec_donnees(texte, message, strlen(message))) {
            code_publication = SANS_RESULTAT;
            snprintf(texte, sizeof texte, "AT+CMQTTPUB=0,1,60,%d", retenu ? 1 : 0);
            reussi = ok(texte) && attendre_code(&code_publication, DELAI_PUBLICATION_MS) == 0;
        }
    }
    rendre();
    if (!reussi) {
        /* Une publication refusée trahit en général une session perdue : la tâche du modem la rétablit. */
        mqtt_connecte = false;
    }
    return reussi;
}

/* ------------------------------------------------------------------ SMS */
bool modem_envoyer_sms(const char *numero, const char *texte_sms)
{
    if (!inscrit || numero[0] == '\0') {
        return false;
    }
    char texte[48];
    snprintf(texte, sizeof texte, "AT+CMGS=\"%s\"", numero);
    prendre();
    bool reussi = false;
    envoyer(texte, strlen(texte));
    envoyer("\r", 1);
    if (attendre_invite(DELAI_COMMANDE_MS)) {
        envoyer(texte_sms, strlen(texte_sms));
        envoyer("\x1A", 1);
        char lu[sizeof ligne];
        while (lire_ligne(lu, sizeof lu, DELAI_SMS_MS)) {
            if (commence(lu, "+CMGS:")) {
                reussi = true;
                continue;
            }
            if (strcmp(lu, "OK") == 0 || strcmp(lu, "ERROR") == 0 || commence(lu, "+CMS ERROR")) {
                break;
            }
            traiter_urc(lu);
        }
    } else {
        envoyer("\x1B", 1); /* abandon de la saisie */
    }
    rendre();
    return reussi;
}

/* ------------------------------------------------------------------ GNSS */
void modem_position(fg_position_t *position)
{
    memset(position, 0, sizeof *position);
    if (!allume || !gnss_pret) {
        return;
    }
    char reponse[200] = "";
    if (commande("AT+CGNSSINFO", "+CGNSSINFO:", reponse, sizeof reponse, DELAI_COMMANDE_MS) != AT_OK) {
        return;
    }
    uint32_t heure_point;
    bool trouvee = at_position_gnss(reponse, modem_heure(), position, &heure_point);
    /* L'heure du point recale l'horloge si le réseau ne l'a pas encore donnée. */
    if (heure_point != 0U && modem_heure() == 0U) {
        recaler(heure_point);
    }
    if (!trouvee) {
        memset(position, 0, sizeof *position);
    }
}

/* ------------------------------------------------------------------ téléchargement HTTPS */
bool modem_telecharger(const char *url, bool (*recevoir)(const uint8_t *donnees, size_t taille), void (*pendant)(void))
{
    if (!inscrit) {
        return false;
    }
    static char texte[FG_OTA_URL_MAX + 40];
    static uint8_t bloc[BLOC_HTTP];
    prendre();
    bool reussi = false;
    commande("AT+HTTPTERM", NULL, NULL, 0, DELAI_COMMANDE_MS);
    /* Contexte TLS 1 : l'intégrité de l'image tient au manifeste signé et à son SHA-256, pas au canal. */
    snprintf(texte, sizeof texte, "AT+HTTPPARA=\"URL\",\"%s\"", url);
    code_http = SANS_RESULTAT;
    if (ok("AT+HTTPINIT") && ok("AT+CSSLCFG=\"sslversion\",1,4") && ok("AT+CSSLCFG=\"authmode\",1,0") && ok(texte)
        && ok("AT+HTTPPARA=\"SSLCFG\",1") && ok("AT+HTTPACTION=0") && attendre_code(&code_http, DELAI_HTTP_MS) == 200
        && longueur_http > 0U) {
        uint32_t total = longueur_http;
        uint32_t lu = 0;
        reussi = true;
        while (reussi && lu < total) {
            uint32_t demande = total - lu < BLOC_HTTP ? total - lu : BLOC_HTTP;
            snprintf(texte, sizeof texte, "AT+HTTPREAD=%lu,%lu", (unsigned long)lu, (unsigned long)demande);
            envoyer(texte, strlen(texte));
            envoyer("\r", 1);
            /* « +HTTPREAD: <n> », n octets bruts, puis « +HTTPREAD: 0 » ; OK arrive avant ou après. */
            uint32_t recu = 0;
            bool fin = false;
            char ligne_lue[sizeof ligne];
            while (!fin && lire_ligne(ligne_lue, sizeof ligne_lue, 30000)) {
                if (commence(ligne_lue, "+HTTPREAD:")) {
                    int n = at_champ_entier(ligne_lue, 0);
                    if (n == 0) {
                        fin = recu > 0U;
                        continue;
                    }
                    if (n < 0 || (uint32_t)n > sizeof bloc - recu) {
                        break;
                    }
                    for (int i = 0; i < n; i++) {
                        if (!lire_octet(&bloc[recu + (uint32_t)i], 5000)) {
                            n = -1;
                            break;
                        }
                    }
                    if (n < 0) {
                        break;
                    }
                    recu += (uint32_t)n;
                } else if (strcmp(ligne_lue, "ERROR") == 0 || commence(ligne_lue, "+CME ERROR")) {
                    break;
                } else if (strcmp(ligne_lue, "OK") != 0) {
                    traiter_urc(ligne_lue);
                }
            }
            if (!fin || recu != demande || !recevoir(bloc, recu)) {
                reussi = false;
                break;
            }
            lu += recu;
            HAL_IWDG_Refresh(&carte_chien);
            if (pendant != NULL) {
                pendant();
            }
        }
    }
    commande("AT+HTTPTERM", NULL, NULL, 0, DELAI_COMMANDE_MS);
    rendre();
    return reussi;
}

/* ------------------------------------------------------------------ tâche */
bool modem_commande_recue(modem_commande_t *commande_recue)
{
    return xQueueReceive(commandes, commande_recue, 0) == pdTRUE;
}

void modem_init(const fg_config_t *configuration)
{
    config = configuration;
    verrou = xSemaphoreCreateRecursiveMutex();
    commandes = xQueueCreate(3, sizeof(modem_commande_t));
    if (verrou == NULL || commandes == NULL) {
        carte_erreur_fatale();
    }
}

static bool attendre_inscription(void)
{
    for (uint32_t s = 0; s < DELAI_INSCRIPTION_S; s += 3) {
        relever_radio();
        if (inscrit) {
            return true;
        }
        vTaskDelay(pdMS_TO_TICKS(3000));
    }
    return false;
}

void modem_tache(void *argument)
{
    (void)argument;
    uint32_t echecs = 0;
    TickType_t derniere_releve = 0;
    TickType_t dernier_recalage = 0;
    bool heure_lue = false;
    for (;;) {
        if (!allume) {
            if (!allumer() || !configurer() || !attendre_inscription()) {
                eteindre();
                vTaskDelay(pdMS_TO_TICKS(echecs < 5 ? 10000 : 60000));
                echecs++;
                continue;
            }
            heure_lue = false;
        }
        TickType_t maintenant = xTaskGetTickCount();
        if (!heure_lue || maintenant - dernier_recalage >= pdMS_TO_TICKS(RECALAGE_HEURE_S * 1000U)) {
            relever_heure();
            heure_lue = modem_heure() != 0U;
            dernier_recalage = maintenant;
        }
        if (maintenant - derniere_releve >= pdMS_TO_TICKS(RELEVE_RADIO_S * 1000U)) {
            relever_radio();
            derniere_releve = maintenant;
        }
        if (inscrit && !mqtt_connecte) {
            if (connecter_mqtt()) {
                echecs = 0;
            } else {
                echecs++;
                /* Cinq échecs de suite : le module est redémarré. */
                if (echecs >= 5) {
                    eteindre();
                    echecs = 0;
                    continue;
                }
                vTaskDelay(pdMS_TO_TICKS(5000U * echecs));
            }
        }
        if (!module_en_marche()) {
            allume = false;
            eteindre();
            continue;
        }
        pomper();
        vTaskDelay(pdMS_TO_TICKS(200));
    }
}
