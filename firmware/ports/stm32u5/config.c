#include "config.h"

#include <stddef.h>
#include <string.h>

_Static_assert(sizeof(fg_config_t) + 4U <= FG_CONFIG_TAILLE, "la configuration dépasse sa page");

uint32_t fg_crc32(const uint8_t *donnees, uint32_t taille)
{
    uint32_t crc = 0xFFFFFFFFUL;
    for (uint32_t i = 0; i < taille; i++) {
        crc ^= donnees[i];
        for (int bit = 0; bit < 8; bit++) {
            crc = (crc >> 1) ^ (0xEDB88320UL & (0U - (crc & 1U)));
        }
    }
    return ~crc;
}

static bool chaine_terminee(const char *texte, size_t capacite)
{
    return memchr(texte, '\0', capacite) != NULL;
}

bool fg_config_valide(const uint8_t *page)
{
    fg_config_t config;
    memcpy(&config, page, sizeof config);
    uint32_t attendu;
    memcpy(&attendu, page + FG_CONFIG_TAILLE - 4U, sizeof attendu);
    return config.magique == FG_CONFIG_MAGIQUE && config.version == FG_CONFIG_VERSION
           && fg_crc32(page, FG_CONFIG_TAILLE - 4U) == attendu
           && chaine_terminee(config.identifiant, sizeof config.identifiant) && config.identifiant[0] != '\0'
           && chaine_terminee(config.apn, sizeof config.apn) && chaine_terminee(config.hote, sizeof config.hote)
           && config.hote[0] != '\0' && config.port != 0
           && chaine_terminee(config.sms_passerelle, sizeof config.sms_passerelle)
           && (uint32_t)config.taille_autorite + config.taille_certificat + config.taille_cle <= FG_CONFIG_PEM_MAX
           && ((config.options & FG_OPTION_MOT_DE_PASSE) == 0U
               || (chaine_terminee(config.mqtt_mot_de_passe, sizeof config.mqtt_mot_de_passe)
                   && config.mqtt_mot_de_passe[0] != '\0' && strchr(config.mqtt_mot_de_passe, '"') == NULL));
}

#ifndef FG_HOTE
const fg_config_t *fg_config(void)
{
    static int8_t etat = -1;
    if (etat < 0) {
        etat = fg_config_valide((const uint8_t *)FG_CONFIG_ADRESSE) ? 1 : 0;
    }
    return etat ? (const fg_config_t *)FG_CONFIG_ADRESSE : NULL;
}
#endif
