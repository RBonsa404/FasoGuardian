/* Réalisation de ports/fg_port.h sur la carte V1 : le noyau ne voit que ces fonctions. */
#include "../fg_port.h"

#include "capteurs.h"
#include "config.h"
#include "crypto.h"
#include "modem.h"
#include "signaux.h"

uint32_t fg_port_heure(void)
{
    return modem_heure();
}

bool fg_port_verifier(fg_cle_t cle, const uint8_t *message, size_t taille, const uint8_t signature[FG_SIGNATURE_TAILLE])
{
    const fg_config_t *config = fg_config();
    if (config == NULL) {
        return false;
    }
    return fg_crypto_verifier(cle == FG_CLE_PLATEFORME ? config->cle_plateforme : config->cle_publication, message, taille,
                              signature);
}

bool fg_port_signer(const uint8_t *message, size_t taille, uint8_t signature[FG_SIGNATURE_TAILLE])
{
    const fg_config_t *config = fg_config();
    return config != NULL && fg_crypto_signer(config->cle_privee, message, taille, signature);
}

bool fg_port_donnees_disponibles(void)
{
    return modem_mqtt_connecte();
}

bool fg_port_publier(const char *flux, const char *message, bool retenu)
{
    return modem_publier(flux, message, retenu);
}

bool fg_port_envoyer_sms(const char *texte)
{
    const fg_config_t *config = fg_config();
    return config != NULL && modem_envoyer_sms(config->sms_passerelle, texte);
}

fg_reseau_t fg_port_reseau(void)
{
    return modem_reseau();
}

int fg_port_rssi_dbm(void)
{
    return modem_rssi_dbm();
}

const char *fg_port_operateur(void)
{
    return modem_operateur();
}

void fg_port_mesurer_position(fg_position_t *position)
{
    modem_position(position);
}

int fg_port_batterie(void)
{
    return capteurs_batterie();
}

bool fg_port_en_charge(void)
{
    return capteurs_en_charge();
}

bool fg_port_mouvement(void)
{
    return capteurs_mouvement();
}

void fg_port_signaler(fg_signal_t signal)
{
    signaux_jouer(signal);
}
