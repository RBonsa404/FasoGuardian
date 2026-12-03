# Logiciel embarqué du bracelet

Logiciel du bracelet FasoGuardian (C, STM32 HAL/LL, FreeRTOS) pour le STM32U585 (le STM32U575 de FG-DOC-08 avec des
accélérateurs cryptographiques, même brochage : ADR 0042, point 11), conforme à FG-DOC-08 et à
`docs/protocole-bracelet.md`. Architecture et périmètre : ADR 0030.

| Dossier | Contenu |
|---|---|
| `noyau/` | Règles du bracelet, sans matériel : rythme des positions, SOS, retrait, batterie, tampon hors ligne, repli SMS signé, vérification des commandes et des images de mise à jour |
| `ports/fg_port.h` | Frontière avec le matériel |
| `ports/stm32u5/` | Port de la carte V1 : FreeRTOS, pilote AT du A7670E (MQTT/TLS, SMS, GNSS), capteurs, signaux, mise à jour (ADR 0043) ; mise en service : `ports/stm32u5/MISE-EN-SERVICE.md` |
| `tests/` | Essais du noyau sur machine hôte et port d'essai |
| `outils/` | Images Docker (essais hôte, compilation ARM) ; `provisionner.py` prépare la configuration d'un bracelet |

## Essais

```sh
make essais
```

Sans compilateur C sur le poste :

```sh
docker build -t fasoguardian-firmware-hote firmware/outils
docker run --rm -v "$PWD/firmware:/src" -w /src fasoguardian-firmware-hote make essais
```

En attendant le prototype, le simulateur (`simulator/`) tient lieu de bracelet pour les essais de la
plateforme ; il émet les mêmes messages que le noyau.

## Logiciel de la carte V1

```sh
docker build -t fasoguardian-firmware-arm -f firmware/outils/Dockerfile.arm firmware/outils
docker run --rm -v "$PWD/firmware:/src" -w /src/ports/stm32u5 fasoguardian-firmware-arm make
docker run --rm -v "$PWD/firmware:/src" -w /src fasoguardian-firmware-arm python3 ports/stm32u5/essais/essais.py
```

Le premier `make` récupère les bibliothèques de ST, FreeRTOS et micro-ecc (`ports/stm32u5/dependances.sh`). Il
produit `ports/stm32u5/build/fasoguardian.hex`.
