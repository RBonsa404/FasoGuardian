#!/usr/bin/env python3
"""Prépare la page de configuration d'un bracelet (ports/stm32u5/config.h) à écrire en flash à l'atelier.

La page porte l'identifiant gravé, la clé privée du bracelet et son certificat (ceux que le broker reconnaît),
l'autorité du broker, les clés publiques de la plateforme (commandes) et de publication (images), l'adresse du
broker, l'APN de l'opérateur et le numéro de la passerelle SMS. Elle s'écrit avec STM32CubeProgrammer :

    STM32_Programmer_CLI -c port=SWD mode=UR -w config-FG-2291.bin 0x080FE000 -v

Le script affiche aussi la clé publique du bracelet (SubjectPublicKeyInfo en base64) à enregistrer au parc
(console > Parc de bracelets > Enregistrer un bracelet, champ « Clé publique du bracelet ») : la plateforme en
a besoin pour vérifier les SMS de repli ; pour un bracelet à mot de passe, elle sert aussi d'identité au parc.

Exemple, avec les certificats de développement (infra/generer-certificats-dev.sh FG-2291) :
    python firmware/outils/provisionner.py --identifiant FG-2291 \\
      --autorite infra/certs/ca.crt --certificat infra/certs/bracelet-FG-2291.crt --cle infra/certs/bracelet-FG-2291.key \\
      --cle-plateforme frontend/e2e/.etat/commandes-publique.pem --cle-publication frontend/e2e/.etat/ota-publique.pem \\
      --hote broker.exemple.bf --port 8883 --apn internet --sms +22670000000 --sortie config-FG-2291.bin

Broker en ligne à mot de passe (EMQX Serverless, ADR 0044) : --mot-de-passe remplace --certificat. L'identifiant
MQTT est le numéro du bracelet ; --autorite est l'autorité du certificat du broker (téléchargeable depuis la
console EMQX). La clé du bracelet reste demandée : elle signe les SMS de repli.
    python firmware/outils/provisionner.py --identifiant FG-2291 --autorite emqxsl-ca.crt \\
      --cle bracelet-FG-2291.key --mot-de-passe "$MOT_DE_PASSE" --cle-plateforme ... --cle-publication ... \\
      --hote xxxx.emqxsl.com --port 8883 --apn internet --sortie config-FG-2291.bin
"""
from __future__ import annotations

import argparse
import base64
import struct
import sys
import zlib
from pathlib import Path

from cryptography import x509
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import ec

TAILLE_PAGE = 8192
MAGIQUE = 0x46434746
VERSION = 1
PEM_MAX = 7168
OPTION_CAPTEURS_RETRAIT = 0x01
OPTION_MOT_DE_PASSE = 0x02
# Même disposition que fg_config_t (packed, petit-boutiste).
FORMAT = '<IHH17s33s65sH21s32s64s64sHHH%ds65s' % PEM_MAX


def chaine(texte: str, capacite: int, nom: str) -> bytes:
    octets = texte.encode('ascii')
    if len(octets) >= capacite:
        raise SystemExit(f'{nom} trop long : {len(octets)} caractères, {capacite - 1} au plus')
    return octets


def cle_publique_xy(cle: ec.EllipticCurvePublicKey, nom: str) -> bytes:
    if not isinstance(cle.curve, ec.SECP256R1):
        raise SystemExit(f'{nom} : courbe P-256 attendue')
    nombres = cle.public_numbers()
    return nombres.x.to_bytes(32, 'big') + nombres.y.to_bytes(32, 'big')


def lire_publique(chemin: Path) -> bytes:
    contenu = chemin.read_bytes()
    try:
        cle = serialization.load_pem_public_key(contenu)
    except ValueError:
        cle = x509.load_pem_x509_certificate(contenu).public_key()
    return cle_publique_xy(cle, str(chemin))


def construire(args: argparse.Namespace) -> tuple[bytes, str]:
    autorite = args.autorite.read_bytes()
    x509.load_pem_x509_certificate(autorite)  # refuse d'emblée un fichier qui n'est pas un certificat PEM
    cle_pem = args.cle.read_bytes()
    privee = serialization.load_pem_private_key(cle_pem, password=None)
    if not isinstance(privee, ec.EllipticCurvePrivateKey) or not isinstance(privee.curve, ec.SECP256R1):
        raise SystemExit('clé du bracelet : P-256 attendue')
    options = OPTION_CAPTEURS_RETRAIT if args.capteurs_retrait else 0
    mot_de_passe = b''
    if args.mot_de_passe is not None:
        if args.certificat is not None:
            raise SystemExit('--mot-de-passe et --certificat s\'excluent : un broker à mot de passe ne lit pas le certificat')
        mot_de_passe = chaine(args.mot_de_passe, 65, 'mot de passe MQTT')
        if not mot_de_passe or b'"' in mot_de_passe or any(o < 0x20 or o > 0x7E for o in mot_de_passe):
            raise SystemExit('mot de passe MQTT : caractères ASCII imprimables, sans guillemet « " »')
        options |= OPTION_MOT_DE_PASSE
        # Seule l'autorité du broker va au modem ; la clé reste en flash (cle_privee) pour signer les SMS de repli.
        certificat_pem = b''
        cle_deposee = b''
    else:
        if args.certificat is None:
            raise SystemExit('--certificat attendu (ou --mot-de-passe pour un broker à mot de passe)')
        certificat_pem = args.certificat.read_bytes()
        cle_deposee = cle_pem
        certificat = x509.load_pem_x509_certificate(certificat_pem)
        if cle_publique_xy(certificat.public_key(), 'certificat') != cle_publique_xy(privee.public_key(), 'clé'):
            raise SystemExit('la clé ne correspond pas au certificat du bracelet')
        nom_commun = certificat.subject.get_attributes_for_oid(x509.oid.NameOID.COMMON_NAME)
        if not nom_commun or nom_commun[0].value != args.identifiant:
            raise SystemExit(f'le nom commun du certificat doit être l\'identifiant {args.identifiant}')
    pem = autorite + certificat_pem + cle_deposee
    if len(pem) > PEM_MAX:
        raise SystemExit(f'certificats trop volumineux : {len(pem)} octets, {PEM_MAX} au plus')
    if not 0 < args.port < 65536:
        raise SystemExit('port invalide')
    corps = struct.pack(
        FORMAT, MAGIQUE, VERSION, options,
        chaine(args.identifiant, 17, 'identifiant'), chaine(args.apn, 33, 'APN'), chaine(args.hote, 65, 'hôte'), args.port,
        chaine(args.sms, 21, 'numéro SMS'), privee.private_numbers().private_value.to_bytes(32, 'big'),
        lire_publique(args.cle_plateforme), lire_publique(args.cle_publication), len(autorite), len(certificat_pem),
        len(cle_deposee), pem, mot_de_passe)
    page = corps + b'\xff' * (TAILLE_PAGE - 4 - len(corps))
    page += struct.pack('<I', zlib.crc32(page) & 0xFFFFFFFF)
    spki = privee.public_key().public_bytes(serialization.Encoding.DER, serialization.PublicFormat.SubjectPublicKeyInfo)
    return page, base64.b64encode(spki).decode('ascii')


def main(argv: list[str] | None = None) -> int:
    lecteur = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    lecteur.add_argument('--identifiant', required=True, help='numéro gravé, nom commun du certificat (FG-2291)')
    lecteur.add_argument('--autorite', type=Path, required=True, help='autorité du broker (PEM)')
    lecteur.add_argument('--certificat', type=Path, help='certificat du bracelet (PEM), broker à certificats')
    lecteur.add_argument('--mot-de-passe', help='mot de passe MQTT du bracelet, broker à mot de passe (EMQX)')
    lecteur.add_argument('--cle', type=Path, required=True, help='clé privée du bracelet, PKCS#8 (PEM)')
    lecteur.add_argument('--cle-plateforme', type=Path, required=True, help='clé publique des commandes (PEM)')
    lecteur.add_argument('--cle-publication', type=Path, required=True, help='clé publique des images (PEM)')
    lecteur.add_argument('--hote', required=True, help='nom ou adresse du broker MQTT, joignable depuis Internet')
    lecteur.add_argument('--port', type=int, default=8883)
    lecteur.add_argument('--apn', default='internet', help="point d'accès de l'opérateur de la SIM")
    lecteur.add_argument('--sms', default='', help='numéro de la passerelle SMS (+226…) ; vide : pas de repli SMS')
    lecteur.add_argument('--capteurs-retrait', action='store_true',
                         help='boucle et électrode câblées ; sans cette option, le bracelet se tient pour porté')
    lecteur.add_argument('--sortie', type=Path, required=True)
    args = lecteur.parse_args(argv)
    page, spki = construire(args)
    args.sortie.write_bytes(page)
    print(f'page écrite : {args.sortie} ({len(page)} octets)')
    print(f'clé publique à enregistrer au parc (console > Parc de bracelets > Enregistrer un bracelet) : {spki}')
    print(f'écriture : STM32_Programmer_CLI -c port=SWD mode=UR -w {args.sortie} 0x080FE000 -v')
    return 0


if __name__ == '__main__':
    sys.exit(main())
