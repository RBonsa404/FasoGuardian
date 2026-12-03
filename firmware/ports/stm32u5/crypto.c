#include "crypto.h"

#include "../../noyau/fg_codage.h"
#include "uECC.h"

static fg_alea_fn source;

static int alea_uecc(uint8_t *destination, unsigned taille)
{
    return source != NULL && source(destination, taille) ? 1 : 0;
}

void fg_crypto_init(fg_alea_fn alea)
{
    source = alea;
    uECC_set_rng(alea_uecc);
}

static void empreinte(const uint8_t *message, size_t taille, uint8_t resultat[FG_SHA256_TAILLE])
{
    fg_sha256_t calcul;
    fg_sha256_debut(&calcul);
    fg_sha256_ajouter(&calcul, message, taille);
    fg_sha256_fin(&calcul, resultat);
}

bool fg_crypto_verifier(const uint8_t cle_publique[64], const uint8_t *message, size_t taille, const uint8_t signature[64])
{
    uint8_t h[FG_SHA256_TAILLE];
    empreinte(message, taille, h);
    return uECC_verify(cle_publique, h, sizeof h, signature, uECC_secp256r1()) == 1;
}

bool fg_crypto_signer(const uint8_t cle_privee[32], const uint8_t *message, size_t taille, uint8_t signature[64])
{
    uint8_t h[FG_SHA256_TAILLE];
    empreinte(message, taille, h);
    return uECC_sign(cle_privee, h, sizeof h, signature, uECC_secp256r1()) == 1;
}
