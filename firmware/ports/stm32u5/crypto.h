/*
 * Signatures ECDSA P-256 / SHA-256 au format brut R‖S (docs/protocole-bracelet.md), calculées par le
 * microcontrôleur avec micro-ecc. Au prototype, la clé privée du bracelet est en flash interne : c'est la même que
 * celle de son certificat TLS, chargée dans le module pour la liaison MQTT (ADR 0043).
 */
#ifndef FG_CRYPTO_H
#define FG_CRYPTO_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

/* Source d'aléa du nonce de signature : remplit `destination`, renvoie faux en cas d'échec. */
typedef bool (*fg_alea_fn)(uint8_t *destination, size_t taille);

void fg_crypto_init(fg_alea_fn alea);

/* `cle_publique` : X‖Y (64 octets). */
bool fg_crypto_verifier(const uint8_t cle_publique[64], const uint8_t *message, size_t taille, const uint8_t signature[64]);

/* `cle_privee` : 32 octets. */
bool fg_crypto_signer(const uint8_t cle_privee[32], const uint8_t *message, size_t taille, uint8_t signature[64]);

#endif
