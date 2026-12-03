/*
 * Banque de mise à jour (fg_port_ota_*) : flash interne à double banque du STM32U585 (2 × 1 Mio, pages de 8 Kio).
 * Le programme tourne toujours à 0x08000000 ; la banque inactive est vue à 0x08100000. L'image y est écrite par
 * mots de 128 bits, la page de configuration y est recopiée, puis l'octet d'option SWAP_BANK est inversé : au
 * redémarrage, la banque inactive devient la banque active.
 */
#include "mise_a_jour.h"

#include <string.h>

#include "../fg_port.h"
#include "carte.h"
#include "config.h"

#define BANQUE_INACTIVE   0x08100000UL
#define PAGE              8192U
#define IMAGE_MAX         (1024U * 1024U - PAGE)  /* la dernière page de chaque banque porte la configuration */

static bool ouverte;
static uint32_t ecrit;
static uint8_t paquet[16];
static uint32_t paquet_rempli;

static uint32_t banque_physique_inactive(void)
{
    return READ_BIT(FLASH->OPTR, FLASH_OPTR_SWAP_BANK) ? FLASH_BANK_1 : FLASH_BANK_2;
}

static bool effacer(uint32_t premiere_page, uint32_t nombre)
{
    FLASH_EraseInitTypeDef effacement = {.TypeErase = FLASH_TYPEERASE_PAGES, .Banks = banque_physique_inactive(),
                                         .Page = premiere_page, .NbPages = nombre};
    uint32_t erreur = 0;
    return HAL_FLASHEx_Erase(&effacement, &erreur) == HAL_OK;
}

static bool programmer(uint32_t adresse, const uint8_t mot[16])
{
    uint32_t aligne[4];
    memcpy(aligne, mot, sizeof aligne);
    return HAL_FLASH_Program(FLASH_TYPEPROGRAM_QUADWORD, adresse, (uint32_t)aligne) == HAL_OK;
}

bool fg_port_ota_ouvrir(uint32_t taille)
{
    if (taille == 0U || taille > IMAGE_MAX) {
        return false;
    }
    if (HAL_FLASH_Unlock() != HAL_OK) {
        return false;
    }
    uint32_t pages = (taille + PAGE - 1U) / PAGE;
    if (!effacer(0, pages) || !effacer(127, 1)) {
        HAL_FLASH_Lock();
        return false;
    }
    ouverte = true;
    ecrit = 0;
    paquet_rempli = 0;
    return true;
}

bool fg_port_ota_ecrire(const uint8_t *donnees, size_t taille)
{
    if (!ouverte) {
        return false;
    }
    for (size_t i = 0; i < taille; i++) {
        paquet[paquet_rempli++] = donnees[i];
        if (paquet_rempli == sizeof paquet) {
            if (ecrit + sizeof paquet > IMAGE_MAX || !programmer(BANQUE_INACTIVE + ecrit, paquet)) {
                return false;
            }
            ecrit += sizeof paquet;
            paquet_rempli = 0;
            HAL_IWDG_Refresh(&carte_chien);
        }
    }
    return true;
}

bool fg_port_ota_valider(void)
{
    if (!ouverte) {
        return false;
    }
    if (paquet_rempli > 0U) {
        memset(paquet + paquet_rempli, 0xFF, sizeof paquet - paquet_rempli);
        if (!programmer(BANQUE_INACTIVE + ecrit, paquet)) {
            return false;
        }
        ecrit += sizeof paquet;
        paquet_rempli = 0;
    }
    /* Configuration du bracelet recopiée à la même place dans la nouvelle banque. */
    const uint8_t *source = (const uint8_t *)FG_CONFIG_ADRESSE;
    for (uint32_t decalage = 0; decalage < FG_CONFIG_TAILLE; decalage += 16U) {
        if (!programmer(FG_CONFIG_ADRESSE_AUTRE + decalage, source + decalage)) {
            return false;
        }
    }
    bool conforme = fg_config_valide((const uint8_t *)FG_CONFIG_ADRESSE_AUTRE);
    HAL_FLASH_Lock();
    ouverte = false;
    return conforme;
}

void fg_port_ota_abandonner(void)
{
    if (ouverte) {
        HAL_FLASH_Lock();
    }
    ouverte = false;
}

void mise_a_jour_basculer(void)
{
    HAL_FLASH_Unlock();
    HAL_FLASH_OB_Unlock();
    FLASH_OBProgramInitTypeDef options = {0};
    options.OptionType = OPTIONBYTE_USER;
    options.USERType = OB_USER_SWAP_BANK;
    options.USERConfig = READ_BIT(FLASH->OPTR, FLASH_OPTR_SWAP_BANK) ? OB_SWAP_BANK_DISABLE : OB_SWAP_BANK_ENABLE;
    if (HAL_FLASHEx_OBProgram(&options) == HAL_OK) {
        HAL_FLASH_OB_Launch(); /* recharge les octets d'option : la carte redémarre sur la nouvelle banque */
    }
    HAL_FLASH_OB_Lock();
    HAL_FLASH_Lock();
}
