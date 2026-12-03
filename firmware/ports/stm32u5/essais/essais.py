#!/usr/bin/env python3
"""Essais du port STM32U585 sur machine hôte (voir essais_port.c).

Prépare des clés et des certificats P-256 d'essai, la page de configuration (outils/provisionner.py), une commande
signée comme le fait la plateforme ; compile et lance essais_port ; vérifie avec « cryptography » les signatures
produites par micro-ecc (signature brute et SMS de repli). Lancé dans l'image firmware/outils/Dockerfile.arm :
    docker run --rm -v "$PWD/firmware:/src" -w /src fasoguardian-firmware-arm python3 ports/stm32u5/essais/essais.py
"""
from __future__ import annotations

import base64
import datetime
import json
import subprocess
import sys
import tempfile
from pathlib import Path

from cryptography import x509
from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature, encode_dss_signature
from cryptography.x509.oid import NameOID

ICI = Path(__file__).resolve().parent
PORT = ICI.parent
FIRMWARE = PORT.parent.parent


def b64url(octets: bytes) -> str:
    return base64.urlsafe_b64encode(octets).decode('ascii').rstrip('=')


def signer_brut(cle: ec.EllipticCurvePrivateKey, message: bytes) -> bytes:
    r, s = decode_dss_signature(cle.sign(message, ec.ECDSA(hashes.SHA256())))
    return r.to_bytes(32, 'big') + s.to_bytes(32, 'big')


def verifier_brut(publique: ec.EllipticCurvePublicKey, message: bytes, signature: bytes) -> bool:
    der = encode_dss_signature(int.from_bytes(signature[:32], 'big'), int.from_bytes(signature[32:], 'big'))
    try:
        publique.verify(der, message, ec.ECDSA(hashes.SHA256()))
        return True
    except InvalidSignature:
        return False


def pem_prive(cle: ec.EllipticCurvePrivateKey) -> bytes:
    return cle.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption())


def pem_public(cle: ec.EllipticCurvePrivateKey) -> bytes:
    return cle.public_key().public_bytes(serialization.Encoding.PEM, serialization.PublicFormat.SubjectPublicKeyInfo)


def certificat(sujet: str, cle: ec.EllipticCurvePrivateKey, emetteur: str, cle_emetteur: ec.EllipticCurvePrivateKey) -> bytes:
    maintenant = datetime.datetime(2026, 1, 1, tzinfo=datetime.timezone.utc)
    cert = (x509.CertificateBuilder()
            .subject_name(x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, sujet)]))
            .issuer_name(x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, emetteur)]))
            .public_key(cle.public_key()).serial_number(x509.random_serial_number())
            .not_valid_before(maintenant).not_valid_after(maintenant + datetime.timedelta(days=3650))
            .sign(cle_emetteur, hashes.SHA256()))
    return cert.public_bytes(serialization.Encoding.PEM)


def main() -> int:
    sys.path.insert(0, str(FIRMWARE / 'outils'))
    import provisionner  # noqa: E402

    with tempfile.TemporaryDirectory() as dossier:
        d = Path(dossier)
        autorite = ec.generate_private_key(ec.SECP256R1())
        bracelet = ec.generate_private_key(ec.SECP256R1())
        plateforme = ec.generate_private_key(ec.SECP256R1())
        publication = ec.generate_private_key(ec.SECP256R1())
        (d / 'ca.crt').write_bytes(certificat('AC essai', autorite, 'AC essai', autorite))
        (d / 'bracelet.crt').write_bytes(certificat('FG-ESSAI', bracelet, 'AC essai', autorite))
        (d / 'bracelet.key').write_bytes(pem_prive(bracelet))
        (d / 'plateforme.pem').write_bytes(pem_public(plateforme))
        (d / 'publication.pem').write_bytes(pem_public(publication))
        code = provisionner.main([
            '--identifiant', 'FG-ESSAI', '--autorite', str(d / 'ca.crt'), '--certificat', str(d / 'bracelet.crt'),
            '--cle', str(d / 'bracelet.key'), '--cle-plateforme', str(d / 'plateforme.pem'),
            '--cle-publication', str(d / 'publication.pem'), '--hote', 'broker.essai.bf', '--port', '8883',
            '--apn', 'internet', '--sms', '+22670000000', '--capteurs-retrait', '--sortie', str(d / 'config.bin')])
        if code != 0:
            return code
        # Même bracelet pour un broker à mot de passe (EMQX Serverless) : pas de certificat client.
        code = provisionner.main([
            '--identifiant', 'FG-ESSAI', '--autorite', str(d / 'ca.crt'), '--cle', str(d / 'bracelet.key'),
            '--mot-de-passe', 'Mdp-essai_2026', '--cle-plateforme', str(d / 'plateforme.pem'),
            '--cle-publication', str(d / 'publication.pem'), '--hote', 'xxxx.emqxsl.com', '--port', '8883',
            '--sortie', str(d / 'config-mdp.bin')])
        if code != 0:
            return code
        # Refus : guillemet dans le mot de passe, mot de passe et certificat à la fois, ni l'un ni l'autre.
        for interdit in (['--mot-de-passe', 'a"b'], ['--mot-de-passe', 'x', '--certificat', str(d / 'bracelet.crt')], []):
            try:
                provisionner.main(['--identifiant', 'FG-ESSAI', '--autorite', str(d / 'ca.crt'), '--cle', str(d / 'bracelet.key'),
                                   '--cle-plateforme', str(d / 'plateforme.pem'), '--cle-publication', str(d / 'publication.pem'),
                                   '--hote', 'h', '--sortie', str(d / 'refus.bin')] + interdit)
                print(f'ÉCHEC : provisionnement accepté avec {interdit}')
                return 1
            except SystemExit:
                pass

        # Commande signée comme le fait la plateforme (docs/protocole-bracelet.md, ADR 0012).
        corps = json.dumps({'id': '3f0c2b9e-4f55-4c0e-9d3a-0e8a1b2c3d4e', 'dev': 'FG-ESSAI', 'cmd': 'alert',
                            'n': 1791540000123, 'exp': 2000000000, 'p': {'on': 1}}, separators=(',', ':')).encode()
        (d / 'commande.txt').write_text(b64url(corps) + '.' + b64url(signer_brut(plateforme, corps)))

        executable = d / 'essais_port'
        sources = [ICI / 'essais_port.c', PORT / 'config.c', PORT / 'crypto.c', PORT / 'analyse_at.c',
                   PORT / 'tiers' / 'micro-ecc' / 'uECC.c'] + [FIRMWARE / 'noyau' / n for n in
                                                               ('fg_codage.c', 'fg_messages.c', 'fg_commandes.c')]
        subprocess.run(['gcc', '-std=gnu11', '-O1', '-g', '-Wall', '-Wextra', '-Werror', '-DFG_HOTE',
                        '-DuECC_SUPPORTS_secp160r1=0', '-DuECC_SUPPORTS_secp192r1=0', '-DuECC_SUPPORTS_secp224r1=0',
                        '-DuECC_SUPPORTS_secp256k1=0', '-DuECC_PLATFORM=uECC_arch_other',
                        f'-I{PORT / "tiers" / "micro-ecc"}', '-o', str(executable)] + [str(s) for s in sources]
                       + ['-Wno-unused-parameter'], check=True)
        resultat = subprocess.run([str(executable), str(d / 'config.bin'), str(d / 'commande.txt'),
                                   str(d / 'signature.bin'), str(d / 'sms.txt'), str(d / 'config-mdp.bin')])
        echecs = 0 if resultat.returncode == 0 else 1

        # Signatures de micro-ecc vérifiées par une autre bibliothèque, avec la clé publique du bracelet.
        if not verifier_brut(bracelet.public_key(), b'FG1|FG-ESSAI|ALR|SOS|', (d / 'signature.bin').read_bytes()):
            print('ÉCHEC : signature brute de micro-ecc refusée par cryptography')
            echecs += 1
        sms = (d / 'sms.txt').read_text()
        signe, _, signature = sms.rpartition('|')
        manquant = '=' * (-len(signature) % 4)
        if not sms.startswith('FG1|FG-ESSAI|ALR|SOS|12.37140,-1.51970|G|76|1791540000|') or not verifier_brut(
                bracelet.public_key(), (signe + '|').encode(), base64.urlsafe_b64decode(signature + manquant)):
            print(f'ÉCHEC : SMS de repli mal formé ou mal signé : {sms}')
            echecs += 1
        print(f'SMS de repli ({len(sms)} caractères) : {sms}')
        if echecs:
            return 1
    print('essais du port STM32U585 : tout est conforme')
    return 0


if __name__ == '__main__':
    sys.exit(main())
