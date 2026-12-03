# Mise en service du bracelet V1 : ce qui reste à faire avec la carte en main

Le logiciel est écrit, compilé et essayé sur ordinateur (ADR 0043). Ce qui suit ne peut se faire qu'avec la carte.

## 1. Matériel indispensable

| Élément | Pourquoi |
|---|---|
| Programmateur ST-LINK (STLINK-V3MINIE, un ST-LINK V2, ou celui d'une carte Nucleo / Discovery) | Charger le logiciel |
| 5 fils fins soudés sur les pastilles J7 (dessous de la carte) | Le câble Tag-Connect ne viendra pas à temps |
| Batterie Li-Po 603035 (3,7 V, 600 mAh) | Le modem tire 2 A en pointe : le 5 V seul ne suffit pas pour la radio |
| Antenne LTE avec prise U.FL, branchée sur J3 | **Ne jamais allumer la radio sans antenne** : l'étage d'émission peut griller |
| Antenne GNSS active avec prise U.FL, sur J4 | Position (sans elle, le bracelet marche mais n'envoie pas de position) |
| Nano-SIM avec forfait données, **code PIN désactivé** | Réseau |

Sans batterie ni antenne, on peut quand même charger le logiciel et voir la LED et le buzzer : la radio ne démarre
simplement pas.

## 2. Brancher le programmateur (J7, dessous de la carte)

| Pastille J7 | Signal | Broche du ST-LINK |
|---|---|---|
| 1 | 3V3 | VCC / VDD (référence de tension) |
| 2 | SWDIO | SWDIO |
| 3 | NRST | NRST / RST |
| 4 | SWCLK | SWCLK |
| 5 | GND | GND |

Alimenter la carte : batterie sur BAT+ / BAT− (et NTC), ou 5 V sur les pastilles +5V / GND.

## 3. Le broker MQTT doit être joignable depuis Internet

Le bracelet se connecte par le réseau mobile : il ne voit pas un ordinateur posé sur le réseau du Fab Lab. Il faut
que le broker Mosquitto de la plateforme soit joignable depuis Internet, sur le port 8883, sous un nom (ou une
adresse IP fixe) :

- soit un petit serveur loué (VPS) où l'on lance la pile `infra/docker-compose.yml` ;
- soit un tunnel TCP depuis l'ordinateur de démonstration vers Internet.

Le certificat du broker doit porter ce nom. Avec les certificats de développement : supprimer
`infra/certs/broker.crt` et `infra/certs/broker.key`, ajouter le nom dans la ligne `emettre broker` de
`infra/generer-certificats-dev.sh`, relancer le script.

## 4. Préparer la configuration du bracelet

```sh
infra/generer-certificats-dev.sh FG-2291
python firmware/outils/provisionner.py --identifiant FG-2291 \
  --autorite infra/certs/ca.crt --certificat infra/certs/bracelet-FG-2291.crt --cle infra/certs/bracelet-FG-2291.key \
  --cle-plateforme frontend/e2e/.etat/commandes-publique.pem --cle-publication frontend/e2e/.etat/ota-publique.pem \
  --hote <nom-du-broker> --port 8883 --apn <APN-de-l-operateur> --sms <numéro-de-la-passerelle> \
  --sortie config-FG-2291.bin
```

Le script affiche la **clé publique** du bracelet : l'enregistrer au parc (console) avec le bracelet FG-2291, puis
appairer le bracelet à un enfant dans l'application Parents.

APN usuels (à confirmer auprès de l'opérateur) : Orange Burkina « internet », Moov Africa Burkina « moov »,
Telecel Faso « internet ».

## 5. Charger le logiciel et la configuration

Avec STM32CubeProgrammer (ligne de commande) :

```
STM32_Programmer_CLI -c port=SWD mode=UR -e all
STM32_Programmer_CLI -c port=SWD mode=UR -w firmware/ports/stm32u5/build/fasoguardian.hex -v
STM32_Programmer_CLI -c port=SWD mode=UR -w config-FG-2291.bin 0x080FE000 -v -rst
```

Ou avec l'interface graphique : *Connect* (mode *Under reset*), *Erase*, puis *Download* du `.hex`, puis du `.bin` à
l'adresse `0x080FE000`.

## 6. Ce que l'on doit voir, dans l'ordre

| Signe | Sens | Sinon |
|---|---|---|
| Au démarrage : rouge, vert, bleu, un bip, une vibration | Microcontrôleur, LED, buzzer, vibreur répondent | Pas de LED : vérifier 3V3 (TP5) |
| LED rouge qui clignote chaque seconde | Pas de configuration valide | Réécrire `config-….bin` à `0x080FE000` |
| Éclat bleu toutes les 5 s | Recherche du réseau ou connexion en cours | Patienter 1 à 3 min ; vérifier SIM, antenne, APN |
| Éclat vert toutes les 5 s | Relié à la plateforme : le bracelet apparaît « en ligne » | — |
| Appui de 3 s sur le bouton SOS : trois bips rouges | Alerte SOS partie (MQTT, ou SMS après 20 s sans données) | Vérifier l'alerte dans l'application Parents |

## 7. Si quelque chose bloque

Le logiciel a été écrit avant d'avoir la carte : les réponses exactes du module dépendent de la version de son
logiciel. Pour voir le dialogue, brancher l'entrée (RX) d'un adaptateur USB-série **3,3 V** (115 200 bauds) sur
TP42 (ce que le microcontrôleur envoie) puis sur TP43 (ce que le module répond), masse commune ; ou piloter le module directement par l'USB (TP11 à TP13, voir le guide de la carte),
et rapporter ce qu'on voit : la retouche se fait dans `modem.c` ou `analyse_at.c`.
