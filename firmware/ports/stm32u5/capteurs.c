/*
 * Registres d'après les fiches : LIS2DW12 (ST, DS11910), MAX17048 (Analog Devices), BQ25180 (TI, SLUSE58).
 */
#include "capteurs.h"

#include "FreeRTOS.h"
#include "task.h"

#include "carte.h"

/* LIS2DW12 */
#define ACC_WHO_AM_I      0x0FU
#define ACC_ID            0x44U
#define ACC_CTRL1         0x20U
#define ACC_CTRL2         0x21U
#define ACC_CTRL3         0x22U
#define ACC_CTRL4_INT1    0x23U
#define ACC_CTRL6         0x25U
#define ACC_WAKE_UP_THS   0x34U
#define ACC_WAKE_UP_DUR   0x35U
#define ACC_FREE_FALL     0x36U
#define ACC_ALL_INT_SRC   0x3BU
#define ACC_CTRL7         0x3FU
#define ACC_FF_IA         0x01U
#define ACC_WU_IA         0x02U

/* MAX17048 */
#define JAUGE_SOC         0x04U

/* BQ25180 */
#define CHG_STAT0         0x00U
#define CHG_ICHG_CTRL     0x04U
#define CHG_VIN_PGOOD     0x01U
/* 300 mA (cahier de la carte, § charge) : code ≥ 31 → 40 mA + (code − 31) × 10 mA, soit 57. */
#define CHG_ICHG_300MA    57U

#define IMMOBILE_MS       60000U

static bool accelerometre_present;
static bool chargeur_present;
static int batterie = -1;
static bool en_charge;
static bool mouvement_vu;
static bool chute_vue;
static TickType_t dernier_mouvement;
static uint32_t base_peau;
static bool peau;
static uint32_t secondes;

static bool ecrire(uint8_t adresse, uint8_t registre, uint8_t valeur)
{
    return HAL_I2C_Mem_Write(&carte_i2c, (uint16_t)(adresse << 1), registre, I2C_MEMADD_SIZE_8BIT, &valeur, 1, 50) == HAL_OK;
}

static bool lire(uint8_t adresse, uint8_t registre, uint8_t *valeurs, uint16_t nombre)
{
    return HAL_I2C_Mem_Read(&carte_i2c, (uint16_t)(adresse << 1), registre, I2C_MEMADD_SIZE_8BIT, valeurs, nombre, 50) == HAL_OK;
}

static bool regler_accelerometre(void)
{
    uint8_t id = 0;
    if (!lire(ADRESSE_ACCELEROMETRE, ACC_WHO_AM_I, &id, 1) || id != ACC_ID) {
        return false;
    }
    /* 50 Hz, basse consommation (mode 2) ; BDU ; interruptions mémorisées ; ±2 g. */
    return ecrire(ADRESSE_ACCELEROMETRE, ACC_CTRL1, 0x41U) && ecrire(ADRESSE_ACCELEROMETRE, ACC_CTRL2, 0x0CU)
           && ecrire(ADRESSE_ACCELEROMETRE, ACC_CTRL3, 0x10U) && ecrire(ADRESSE_ACCELEROMETRE, ACC_CTRL6, 0x00U)
           /* Réveil au-delà de 62,5 mg (2 × FS/64). */
           && ecrire(ADRESSE_ACCELEROMETRE, ACC_WAKE_UP_THS, 0x02U) && ecrire(ADRESSE_ACCELEROMETRE, ACC_WAKE_UP_DUR, 0x00U)
           /* Chute libre : sous 312 mg pendant 6 échantillons (120 ms). */
           && ecrire(ADRESSE_ACCELEROMETRE, ACC_FREE_FALL, (uint8_t)((6U << 3) | 0x03U))
           && ecrire(ADRESSE_ACCELEROMETRE, ACC_CTRL4_INT1, 0x30U) && ecrire(ADRESSE_ACCELEROMETRE, ACC_CTRL7, 0x20U);
}

static bool regler_chargeur(void)
{
    uint8_t etat;
    return lire(ADRESSE_CHARGEUR, CHG_STAT0, &etat, 1) && ecrire(ADRESSE_CHARGEUR, CHG_ICHG_CTRL, CHG_ICHG_300MA);
}

/* Électrode : nombre de transferts de charge du TSC. La peau ajoute de la capacité, le nombre baisse. */
static uint32_t mesurer_electrode(void)
{
    HAL_TSC_IODischarge(&carte_tsc, ENABLE);
    vTaskDelay(pdMS_TO_TICKS(2));
    HAL_TSC_IODischarge(&carte_tsc, DISABLE);
    if (HAL_TSC_Start(&carte_tsc) != HAL_OK || HAL_TSC_PollForAcquisition(&carte_tsc) != HAL_OK
        || HAL_TSC_GroupGetStatus(&carte_tsc, TSC_GROUP1_IDX) != TSC_GROUP_COMPLETED) {
        return 0;
    }
    return HAL_TSC_GroupGetValue(&carte_tsc, TSC_GROUP1_IDX);
}

bool capteurs_init(void)
{
    dernier_mouvement = xTaskGetTickCount();
    accelerometre_present = regler_accelerometre();
    chargeur_present = regler_chargeur();
    base_peau = mesurer_electrode();
    return accelerometre_present && chargeur_present;
}

void capteurs_relever(void)
{
    secondes++;
    uint8_t valeurs[2];
    batterie = lire(ADRESSE_JAUGE, JAUGE_SOC, valeurs, 2) ? (valeurs[0] > 100U ? 100 : (int)valeurs[0]) : -1;

    if (chargeur_present && lire(ADRESSE_CHARGEUR, CHG_STAT0, valeurs, 1)) {
        en_charge = (valeurs[0] & CHG_VIN_PGOOD) != 0U;
        /* Le chien de garde du BQ25180 remet ses registres d'usine (10 mA) : le courant est réécrit chaque minute. */
        if (secondes % 60U == 0U) {
            ecrire(ADRESSE_CHARGEUR, CHG_ICHG_CTRL, CHG_ICHG_300MA);
        }
    } else if (!chargeur_present && secondes % 30U == 0U) {
        chargeur_present = regler_chargeur();
    }

    if (accelerometre_present && lire(ADRESSE_ACCELEROMETRE, ACC_ALL_INT_SRC, valeurs, 1)) {
        if ((valeurs[0] & ACC_WU_IA) != 0U) {
            mouvement_vu = true;
            dernier_mouvement = xTaskGetTickCount();
        }
        if ((valeurs[0] & ACC_FF_IA) != 0U) {
            chute_vue = true;
        }
    } else if (!accelerometre_present && secondes % 30U == 0U) {
        accelerometre_present = regler_accelerometre();
    }

    /* Référence « sans peau » : le plus grand nombre vu, qui redescend lentement (dérive thermique). Contact quand le
     * nombre tombe sous 85 % de la référence ; il faut remonter au-dessus de 92 % pour le perdre. */
    uint32_t mesure = mesurer_electrode();
    if (mesure > 0U) {
        if (mesure > base_peau) {
            base_peau = mesure;
        } else if (secondes % 10U == 0U && base_peau > 0U) {
            base_peau -= base_peau / 500U;
        }
        if (!peau && mesure * 100U < base_peau * 85U) {
            peau = true;
        } else if (peau && mesure * 100U > base_peau * 92U) {
            peau = false;
        }
    }
}

bool capteurs_bouton(void)
{
    return HAL_GPIO_ReadPin(CARTE_SOS_PORT, CARTE_SOS_BROCHE) == GPIO_PIN_RESET;
}

bool capteurs_boucle_fermee(void)
{
    return HAL_GPIO_ReadPin(CARTE_BOUCLE_PORT, CARTE_BOUCLE_BROCHE) == GPIO_PIN_RESET;
}

bool capteurs_contact_peau(void)
{
    return peau;
}

bool capteurs_immobile(void)
{
    return xTaskGetTickCount() - dernier_mouvement >= pdMS_TO_TICKS(IMMOBILE_MS);
}

bool capteurs_mouvement(void)
{
    bool vu = mouvement_vu;
    mouvement_vu = false;
    return vu;
}

bool capteurs_chute(void)
{
    bool vue = chute_vue;
    chute_vue = false;
    return vue;
}

int capteurs_batterie(void)
{
    return batterie;
}

bool capteurs_en_charge(void)
{
    return en_charge;
}
