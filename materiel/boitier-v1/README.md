# Boîtier V1 du bracelet FasoGuardian

Boîtier imprimé en filament (FDM), fermé par clips, porté au poignet sur une sangle de 16 mm. Il est dessiné autour du
modèle 3D réel de la carte V1 (`../carte-v1/fabrication/carte-fasoguardian-v1.step`), corrigé pour l'épaisseur
réellement fabriquée par JLCPCB : **1,6 mm** au lieu des 1,2 mm commandés.

| | |
|---|---|
| Dimensions extérieures | 45,7 × 40,7 × 21,9 mm (sans les attaches de sangle) |
| Dimensions intérieures | 41,7 × 36,7 × 18,3 mm |
| Pièces imprimées | `sortie/fond.stl`, `sortie/couvercle.stl` (déjà orienté pour l'impression) |
| Contrôle | `sortie/controle.json` : aucune interférence entre le boîtier, la carte et les pièces achetées |

## Empilement, du fond vers le couvercle

| Couche | Hauteur |
|---|---|
| Fond imprimé (creux de l'électrode dessous) | 2,0 mm |
| Batterie 603035 et gonflement de fin de vie | 6,5 mm |
| Pièces de la face inférieure (1,6 mm au plus) et ruban isolant | 2,0 mm |
| Carte | 1,6 mm |
| Module radio (le plus haut de la face supérieure) | 2,4 mm |
| Jeu et antenne GNSS active collée sous le couvercle | 5,8 mm |
| Couvercle | 1,6 mm |

## Jeux mesurés sur le modèle

- Bouton SOS : ergot de la languette à 0,05 mm de l'actionneur.
- Composants les plus proches : 0,3 mm du fond, 0,4 mm du couvercle.
- Antenne GNSS : 0,3 mm au-dessus du module.
- Batterie : 0,9 mm sous les composants de la face inférieure.

## Pièces à acheter (le boîtier est dessiné à ces dimensions maximales)

| Pièce | Spécification | Emplacement |
|---|---|---|
| Batterie | Li-Po 603035 (6,0 × 30 × 35 mm), voir le guide de la carte | Sur le fond, contre la paroi gauche |
| Antenne GNSS active | 25 × 25 mm au plus, 5,5 mm d'épaisseur au plus avec son amplificateur, câble U.FL de 60 mm au moins | Collée sous le couvercle, entre les quatre équerres |
| Antenne LTE souple (FPC) | 40 × 7 mm au plus, adhésive, câble U.FL de 50 à 100 mm | Collée dans le creux de la paroi arrière (côté J3) |
| Vibreur | Moteur pastille Ø 10 × 2,7 mm, 3 V | Collé sur le fond, dans son anneau, à droite de la batterie |
| Buzzer | Disque piézo passif Ø 12 mm, en laiton | Collé sous le couvercle, dans son anneau, sous les ouïes |
| Connecteur de charge | Connecteur magnétique 2 broches, partie femelle à encastrer, 8,2 × 4,2 mm au plus, 5 mm de profondeur au plus | Paroi avant, sous le bouton SOS |
| Conduit de lumière | Jonc acrylique transparent Ø 3 mm, coupé à 9 mm | Dans le tube au-dessus de la LED |
| Électrode de peau | Disque inox Ø 16 mm, 0,5 mm d'épaisseur | Collé dans le creux sous le fond |
| Sangle | Silicone, 16 mm, avec 2 barrettes à ressort de 16 mm (Ø 1,5 mm) | Attaches des petits côtés |
| Isolant | Ruban Kapton ou mousse de 0,25 mm | Sur la batterie, sous la carte |

**Avant d'imprimer, mesurer au pied à coulisse les pièces achetées.** Si une pièce dépasse sa cote, la corriger en
tête de `boitier.py` (`BATTERIE`, `GNSS`, `VIBREUR`, `PIEZO`, `CHARGE`, `ELECTRODE`, `ANTENNE_LTE`, `SANGLE`) et
régénérer. Le script refuse d'écrire un boîtier dont un volume en touche un autre.

## Impression

- PETG de préférence (tient la chaleur du soleil ; le PLA ramollit vers 55 °C, atteints dans une voiture ou au soleil).
- Buse de 0,4 mm, couches de 0,16 mm, 4 périmètres, remplissage 30 %.
- Fond : posé sur sa face inférieure, sans supports. Le creux de l'électrode est un pont de 16 mm : vérifier la
  première couche au-dessus.
- Couvercle : le fichier est déjà retourné (face extérieure sur le plateau), sans supports.
- Après impression : repasser les trous des barrettes à Ø 1,1 mm (foret ou aiguille chauffée) et ébavurer la fente
  autour de la languette du bouton SOS pour qu'elle bouge librement.

## Montage

1. Souder sur la carte les fils de la batterie, du connecteur de charge, du vibreur, du piézo, de l'électrode et de la
   boucle de la sangle (pastilles de la face inférieure, section 11 du guide de la carte).
2. Coller l'électrode sous le fond, passer son fil par le trou et la rainure jusqu'à la bande du vibreur.
3. Encastrer le connecteur de charge (colle époxy), coller le vibreur dans son anneau.
4. Poser la batterie contre la paroi gauche, la couvrir de ruban isolant.
5. Coller l'antenne LTE dans le creux de la paroi arrière, la clipser sur J3.
6. Insérer la nano-SIM, poser la carte sur ses consoles, le bouton SOS face à la languette.
7. Coller l'antenne GNSS et le piézo sous le couvercle, glisser le jonc de lumière dans son tube, clipser J4,
   passer les fils du piézo par l'encoche de la paroi avant.
8. Fermer : les deux lèvres du couvercle s'enclenchent dans les parois gauche et droite. Pour ouvrir, faire levier
   avec un tournevis plat dans l'encoche de la paroi arrière.

## Régénérer

```
C:\Users\rachi\.venvs\cao\Scripts\python.exe boitier.py
C:\Users\rachi\.venvs\cao\Scripts\python.exe vues.py
```

Environnement : Python 3.12 et CadQuery 2.8 (`uv venv -p 3.12 C:\Users\rachi\.venvs\cao` puis
`uv pip install -p C:\Users\rachi\.venvs\cao\Scripts\python.exe cadquery`).
