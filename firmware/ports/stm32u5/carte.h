/*
 * Carte V1 du bracelet (materiel/carte-v1, ADR 0042) : brochage du STM32U585CIT (LQFP48), relevé sur le schéma
 * (conception/carte.py) et sur le symbole KiCad du microcontrôleur. Toute la logique matérielle du port s'appuie
 * sur ces définitions.
 */
#ifndef FG_CARTE_H
#define FG_CARTE_H

#include "stm32u5xx_hal.h"

/* Modem A7670E : alimentation, mise en marche, état. PWRKEY et RESET passent par un 2N7002 : niveau haut côté
 * microcontrôleur = broche du module tirée à la masse. */
#define CARTE_MODEM_EN_PORT     GPIOH
#define CARTE_MODEM_EN_BROCHE   GPIO_PIN_0   /* broche 5 : interrupteur TPS22965 */
#define CARTE_PWRKEY_PORT       GPIOC
#define CARTE_PWRKEY_BROCHE     GPIO_PIN_13  /* broche 2 */
#define CARTE_RESET_PORT        GPIOH
#define CARTE_RESET_BROCHE      GPIO_PIN_1   /* broche 6 */
#define CARTE_STATUS_PORT       GPIOB
#define CARTE_STATUS_BROCHE     GPIO_PIN_2   /* broche 20 : STATUS du module, haut = module en marche */
#define CARTE_NETLIGHT_PORT     GPIOB
#define CARTE_NETLIGHT_BROCHE   GPIO_PIN_15  /* broche 28 */
#define CARTE_DTR_PORT          GPIOB
#define CARTE_DTR_BROCHE        GPIO_PIN_4   /* broche 40 : bas = module éveillé */
#define CARTE_RI_PORT           GPIOB
#define CARTE_RI_BROCHE         GPIO_PIN_5   /* broche 41 */

/* USART1 vers le module, à travers les translateurs SN74AXC4T774. */
#define CARTE_UART_PORT         GPIOA
#define CARTE_UART_TX           GPIO_PIN_9   /* broche 30 */
#define CARTE_UART_RX           GPIO_PIN_10  /* broche 31 */
#define CARTE_UART_CTS          GPIO_PIN_11  /* broche 32 : non utilisé (pas de contrôle de flux) */
#define CARTE_UART_RTS          GPIO_PIN_12  /* broche 33 : tenu bas, le module peut toujours émettre */

/* I²C1 : accéléromètre LIS2DW12 (0x19 >> 1 = 0x18), chargeur BQ25180 (0x6A), jauge MAX17048 (0x36),
 * élément sécurisé ATECC608B (0x60, non employé au prototype : voir ADR 0043). */
#define CARTE_I2C_PORT          GPIOB
#define CARTE_I2C_SCL           GPIO_PIN_6   /* broche 42 */
#define CARTE_I2C_SDA           GPIO_PIN_7   /* broche 43 */
#define ADRESSE_ACCELEROMETRE   0x18U
#define ADRESSE_CHARGEUR        0x6AU
#define ADRESSE_JAUGE           0x36U

/* Entrées des capteurs. */
#define CARTE_SOS_PORT          GPIOA
#define CARTE_SOS_BROCHE        GPIO_PIN_8   /* broche 29 : bouton vers la masse, rappel interne */
#define CARTE_BOUCLE_PORT       GPIOA
#define CARTE_BOUCLE_BROCHE     GPIO_PIN_0   /* broche 10 : boucle de la sangle, rappel externe 1 MΩ, bas = fermée */
#define CARTE_CHG_INT_PORT      GPIOA
#define CARTE_CHG_INT_BROCHE    GPIO_PIN_1   /* broche 11 */
#define CARTE_JAUGE_PORT        GPIOA
#define CARTE_JAUGE_BROCHE      GPIO_PIN_2   /* broche 12 */
#define CARTE_ACC_INT_PORT      GPIOA
#define CARTE_ACC_INT_BROCHE    GPIO_PIN_15  /* broche 38 */
/* Électrode de peau sur le TSC, groupe 1 : PB12 condensateur d'échantillonnage, PB13 électrode. */
#define CARTE_TSC_PORT          GPIOB
#define CARTE_TSC_CS            GPIO_PIN_12  /* broche 25 */
#define CARTE_TSC_EL            GPIO_PIN_13  /* broche 26 */

/* Signaux au porteur. Chaque sortie commande la grille d'un MOSFET : niveau haut = allumé. */
#define CARTE_LED_PORT          GPIOB
#define CARTE_LED_R             GPIO_PIN_0   /* broche 18 */
#define CARTE_LED_G             GPIO_PIN_1   /* broche 19 */
#define CARTE_LED_B             GPIO_PIN_10  /* broche 21 */
#define CARTE_BUZZER_PORT       GPIOB
#define CARTE_BUZZER_BROCHE     GPIO_PIN_14  /* broche 27 : TIM15_CH1 (AF14), piézo passif */
#define CARTE_VIBREUR_PORT      GPIOB
#define CARTE_VIBREUR_BROCHE    GPIO_PIN_9   /* broche 46 */

/* Mémoire W25Q64 : alimentation coupée par défaut (PMOS, bas = alimentée), non employée au prototype. */
#define CARTE_FLASH_PWR_PORT    GPIOB
#define CARTE_FLASH_PWR_BROCHE  GPIO_PIN_8   /* broche 45 */
#define CARTE_FLASH_CS_PORT     GPIOA
#define CARTE_FLASH_CS_BROCHE   GPIO_PIN_4   /* broche 14 */
/* Thermistance de carte : pont alimenté par PB3, non employé au prototype. */
#define CARTE_NTC_EN_PORT       GPIOB
#define CARTE_NTC_EN_BROCHE     GPIO_PIN_3   /* broche 39 */

extern UART_HandleTypeDef carte_uart;
extern I2C_HandleTypeDef carte_i2c;
extern TSC_HandleTypeDef carte_tsc;
extern RNG_HandleTypeDef carte_rng;
extern IWDG_HandleTypeDef carte_chien;

/* Horloges, broches et périphériques. Appelée une fois, avant le lancement des tâches. */
void carte_init(void);

/* Arrêt sur erreur fatale : LED rouge fixe, puis le chien de garde redémarre la carte. */
void carte_erreur_fatale(void);

#endif
