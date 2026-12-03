#include "signaux.h"

#include "FreeRTOS.h"
#include "queue.h"
#include "task.h"

#include "capteurs.h"
#include "carte.h"
#include "modem.h"

static QueueHandle_t file;

typedef enum { LED_ETEINTE = 0, LED_ROUGE = 1, LED_VERTE = 2, LED_BLEUE = 4 } couleur_t;

static void led(uint32_t couleurs)
{
    uint32_t allumer = ((couleurs & LED_ROUGE) ? CARTE_LED_R : 0U) | ((couleurs & LED_VERTE) ? CARTE_LED_G : 0U)
                       | ((couleurs & LED_BLEUE) ? CARTE_LED_B : 0U);
    uint32_t eteindre = (CARTE_LED_R | CARTE_LED_G | CARTE_LED_B) & ~allumer;
    CARTE_LED_PORT->BSRR = allumer | (eteindre << 16);
}

static void vibreur(bool marche)
{
    HAL_GPIO_WritePin(CARTE_VIBREUR_PORT, CARTE_VIBREUR_BROCHE, marche ? GPIO_PIN_SET : GPIO_PIN_RESET);
}

/* Son de `frequence` Hz (0 = silence) : TIM15 en MLI à rapport 1/2 depuis 16 MHz. */
static void buzzer(uint32_t frequence)
{
    if (frequence == 0U) {
        MODIFY_REG(TIM15->CCMR1, TIM_CCMR1_OC1M, 4U << TIM_CCMR1_OC1M_Pos); /* forcée basse */
        CLEAR_BIT(TIM15->CR1, TIM_CR1_CEN);
        return;
    }
    uint32_t periode = SystemCoreClock / frequence;
    TIM15->ARR = periode - 1U;
    TIM15->CCR1 = periode / 2U;
    MODIFY_REG(TIM15->CCMR1, TIM_CCMR1_OC1M, 6U << TIM_CCMR1_OC1M_Pos); /* MLI 1 */
    TIM15->EGR = TIM_EGR_UG;
    SET_BIT(TIM15->CR1, TIM_CR1_CEN);
}

typedef struct {
    uint8_t couleur;
    bool vibre;
    uint16_t frequence;
    uint16_t duree_ms;
} note_t;

static void jouer(const note_t *notes, size_t nombre)
{
    for (size_t i = 0; i < nombre; i++) {
        led(notes[i].couleur);
        vibreur(notes[i].vibre);
        buzzer(notes[i].frequence);
        vTaskDelay(pdMS_TO_TICKS(notes[i].duree_ms));
    }
    led(LED_ETEINTE);
    vibreur(false);
    buzzer(0);
}

/* SOS confirmé : trois bips et trois vibrations, rouge. */
static const note_t SOS[] = {{LED_ROUGE, true, 3000, 200}, {0, false, 0, 120}, {LED_ROUGE, true, 3000, 200},
                             {0, false, 0, 120},           {LED_ROUGE, true, 3000, 200}, {LED_ROUGE, false, 0, 1500}};
/* Retrait autorisé : deux éclats verts et une vibration. */
static const note_t RETRAIT[] = {{LED_VERTE, true, 0, 300}, {0, false, 0, 200}, {LED_VERTE, false, 0, 300}};
/* Fin de la fenêtre de retrait : deux vibrations et un bip. */
static const note_t FIN_RETRAIT[] = {{LED_BLEUE, true, 2500, 300}, {0, false, 0, 200}, {LED_BLEUE, true, 0, 300}};
/* Batterie critique : trois éclats rouges et un bip grave. */
static const note_t BATTERIE[] = {{LED_ROUGE, false, 1500, 200}, {0, false, 0, 200}, {LED_ROUGE, false, 0, 200},
                                  {0, false, 0, 200},            {LED_ROUGE, false, 0, 200}};
/* Démarrage : une vibration brève et un éclat de chaque couleur, preuve que tout répond. */
static const note_t DEMARRAGE[] = {{LED_ROUGE, true, 2700, 150}, {LED_VERTE, false, 0, 150}, {LED_BLEUE, false, 0, 150}};

void signaux_init(void)
{
    file = xQueueCreate(4, sizeof(fg_signal_t));
    if (file == NULL) {
        carte_erreur_fatale();
    }
}

void signaux_jouer(fg_signal_t signal)
{
    xQueueSend(file, &signal, 0);
}

void signaux_tache(void *argument)
{
    (void)argument;
    jouer(DEMARRAGE, sizeof DEMARRAGE / sizeof DEMARRAGE[0]);
    for (;;) {
        fg_signal_t signal;
        if (xQueueReceive(file, &signal, pdMS_TO_TICKS(5000)) == pdTRUE) {
            switch (signal) {
            case FG_SIGNAL_SOS_CONFIRME:
                jouer(SOS, sizeof SOS / sizeof SOS[0]);
                break;
            case FG_SIGNAL_RETRAIT_AUTORISE:
                jouer(RETRAIT, sizeof RETRAIT / sizeof RETRAIT[0]);
                break;
            case FG_SIGNAL_FIN_DE_RETRAIT:
                jouer(FIN_RETRAIT, sizeof FIN_RETRAIT / sizeof FIN_RETRAIT[0]);
                break;
            case FG_SIGNAL_BATTERIE_CRITIQUE:
                jouer(BATTERIE, sizeof BATTERIE / sizeof BATTERIE[0]);
                break;
            }
            continue;
        }
        /* Éclat d'état : 30 ms toutes les 5 s. */
        int niveau = capteurs_batterie();
        uint8_t couleur = niveau >= 0 && niveau < 15 ? LED_ROUGE : modem_mqtt_connecte() ? LED_VERTE : LED_BLEUE;
        const note_t eclat[] = {{couleur, false, 0, 30}};
        jouer(eclat, 1);
    }
}
