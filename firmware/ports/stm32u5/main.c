/*
 * Logiciel du bracelet FasoGuardian sur la carte V1 (STM32U585, FreeRTOS). Trois tâches :
 *   - bracelet : seule à appeler le noyau ; lit le bouton toutes les 50 ms, les capteurs et l'horloge chaque seconde,
 *     remet les commandes reçues, conduit les mises à jour ;
 *   - modem : mise en marche, inscription, connexion MQTT, relève radio ;
 *   - signaux : LED, buzzer, vibreur.
 * Sans configuration valide en flash (bracelet non provisionné), la LED clignote en rouge et rien n'émet.
 */
#include "FreeRTOS.h"
#include "task.h"

#include "../../noyau/fg_bracelet.h"
#include "capteurs.h"
#include "carte.h"
#include "config.h"
#include "crypto.h"
#include "mise_a_jour.h"
#include "modem.h"
#include "signaux.h"

#define PERIODE_BOUTON_MS 50U

static fg_bracelet_t bracelet;
static const fg_config_t *config;

static bool alea(uint8_t *destination, size_t taille)
{
    for (size_t i = 0; i < taille; i += 4U) {
        uint32_t mot;
        if (HAL_RNG_GenerateRandomNumber(&carte_rng, &mot) != HAL_OK) {
            return false;
        }
        for (size_t j = 0; j < 4U && i + j < taille; j++) {
            destination[i + j] = (uint8_t)(mot >> (8U * j));
        }
    }
    return true;
}

static uint32_t millisecondes(void)
{
    return (uint32_t)(xTaskGetTickCount() * (1000U / configTICK_RATE_HZ));
}

static void lire_bouton(void)
{
    fg_bracelet_bouton(&bracelet, capteurs_bouton(), millisecondes(), fg_port_heure());
}

static bool recevoir_bloc(const uint8_t *donnees, size_t taille)
{
    return fg_ota_recevoir(&bracelet.ota, donnees, taille) == FG_OTA_OK;
}

static void mettre_a_jour(void)
{
    bool complet = modem_telecharger(bracelet.ota.url, recevoir_bloc, lire_bouton);
    /* Téléchargement interrompu : le noyau constate la taille incomplète et abandonne la banque. */
    (void)complet;
    if (fg_bracelet_image_recue(&bracelet) == FG_OTA_OK) {
        mise_a_jour_basculer();
    }
}

static void tache_bracelet(void *argument)
{
    (void)argument;
    bool capteurs_retrait = (config->options & FG_OPTION_CAPTEURS_RETRAIT) != 0U;
    capteurs_init();
    fg_bracelet_init(&bracelet, config->identifiant, FG_VERSION);
    TickType_t prochaine_seconde = xTaskGetTickCount();
    for (;;) {
        HAL_IWDG_Refresh(&carte_chien);
        lire_bouton();
        if (modem_vient_de_se_connecter()) {
            fg_bracelet_connecte(&bracelet);
        }
        static modem_commande_t recue;
        while (modem_commande_recue(&recue)) {
            fg_bracelet_commande(&bracelet, recue.texte, fg_port_heure());
        }
        if ((int32_t)(xTaskGetTickCount() - prochaine_seconde) >= 0) {
            prochaine_seconde += pdMS_TO_TICKS(1000);
            uint32_t maintenant = fg_port_heure();
            capteurs_relever();
            /* Sans boucle ni électrode câblées (démonstration sur table), le bracelet se tient pour porté. */
            bool boucle = capteurs_retrait ? capteurs_boucle_fermee() : true;
            bool peau = capteurs_retrait ? capteurs_contact_peau() : true;
            fg_bracelet_capteurs(&bracelet, boucle, peau, capteurs_immobile(), maintenant);
            if (capteurs_chute()) {
                fg_bracelet_chute(&bracelet, maintenant);
            }
            /* Tant que l'heure n'est pas connue, la plateforme refuserait tout message : rien n'est cadencé. */
            if (maintenant != 0U) {
                fg_bracelet_tic(&bracelet, maintenant);
            }
        }
        if (bracelet.telechargement_demande) {
            mettre_a_jour();
        }
        vTaskDelay(pdMS_TO_TICKS(PERIODE_BOUTON_MS));
    }
}

static void tache_sans_configuration(void *argument)
{
    (void)argument;
    for (;;) {
        HAL_IWDG_Refresh(&carte_chien);
        CARTE_LED_PORT->BSRR = CARTE_LED_R;
        vTaskDelay(pdMS_TO_TICKS(200));
        CARTE_LED_PORT->BSRR = (uint32_t)CARTE_LED_R << 16;
        vTaskDelay(pdMS_TO_TICKS(800));
    }
}

int main(void)
{
    carte_init();
    config = fg_config();
    if (config == NULL) {
        xTaskCreate(tache_sans_configuration, "attente", 256, NULL, 1, NULL);
    } else {
        fg_crypto_init(alea);
        modem_init(config);
        signaux_init();
        if (xTaskCreate(tache_bracelet, "bracelet", 2048, NULL, 3, NULL) != pdPASS
            || xTaskCreate(modem_tache, "modem", 2048, NULL, 2, NULL) != pdPASS
            || xTaskCreate(signaux_tache, "signaux", 384, NULL, 1, NULL) != pdPASS) {
            carte_erreur_fatale();
        }
    }
    vTaskStartScheduler();
    carte_erreur_fatale();
    return 0;
}

/* ------------------------------------------------------------------ crochets de FreeRTOS */
void vApplicationStackOverflowHook(TaskHandle_t tache, char *nom)
{
    (void)tache;
    (void)nom;
    carte_erreur_fatale();
}

void vApplicationMallocFailedHook(void)
{
    carte_erreur_fatale();
}
