"""Boîtier V1 du bracelet FasoGuardian, imprimé en filament (FDM), fermé par clips, porté au poignet.

Dessiné autour du modèle 3D réel de la carte (`../carte-v1/fabrication/carte-fasoguardian-v1.step`), décalé pour
l'épaisseur réellement fabriquée (1,6 mm au lieu de 1,2 mm). Le script construit le fond et le couvercle, place les
pièces achetées à leur volume maximal, vérifie qu'aucun volume n'en touche un autre, puis écrit les fichiers
d'impression (STL), l'assemblage (STEP) et des vues de contrôle (SVG).

Repère : origine au coin haut-gauche de la carte vue de dessus (coin de coordonnées KiCad minimales), X vers la droite,
Y vers le haut (Y = −y KiCad), Z = 0 sur la face intérieure du fond. Le bord « bas » de la carte (Y = −36) porte le
bouton SOS.

À lancer avec l'environnement CadQuery :
    C:\\Users\\rachi\\.venvs\\cao\\Scripts\\python.exe materiel/boitier-v1/boitier.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import cadquery as cq
from OCP.IFSelect import IFSelect_RetDone
from OCP.STEPCAFControl import STEPCAFControl_Reader
from OCP.TCollection import TCollection_ExtendedString
from OCP.TDataStd import TDataStd_Name
from OCP.TDF import TDF_LabelSequence
from OCP.TDocStd import TDocStd_Document
from OCP.XCAFDoc import XCAFDoc_DocumentTool

ICI = Path(__file__).resolve().parent
STEP_CARTE = ICI.parent / 'carte-v1' / 'fabrication' / 'carte-fasoguardian-v1.step'
SORTIE = ICI / 'sortie'

# ---------------------------------------------------------------- carte réelle
CARTE_L, CARTE_H = 41.0, 36.0          # contour (axes des traits du Gerber)
EP_CARTE = 1.6                         # épaisseur fabriquée (fiche JLCPCB) ; le STEP est dessiné à 1,2 mm
EP_CARTE_STEP = 1.2
ORIGINE_STEP = (100.0, -100.0)         # coin haut-gauche de la carte dans le STEP

# ---------------------------------------------------------------- impression FDM
JEU = 0.35                             # jeu carte ↔ paroi, par côté
PAROI = 2.0
FOND = 2.0
COUVERCLE = 1.6
JEU_COUVERCLE = 0.2                    # jeu de la lèvre du couvercle dans le fond

# ---------------------------------------------------------------- empilement (du fond vers le couvercle)
BATTERIE = (30.0, 35.0, 6.0)           # Li-Po 603035 : 30 (X) × 35 (Y) × 6,0 (Z)
GONFLEMENT = 0.5                       # marge de gonflement en fin de vie
GARDE_DESSOUS = 2.0                    # pièces de la face inférieure (1,6 mm au plus) + mousse
Z_CARTE = BATTERIE[2] + GONFLEMENT + GARDE_DESSOUS     # dessous de la carte
Z_DESSUS = Z_CARTE + EP_CARTE                          # dessus de la carte
H_MODULE = 2.4
GNSS = (25.6, 25.6, 5.5)               # logement de l'antenne GNSS active (25 × 25 mm au plus, 5,5 mm au plus)
Z_PLAFOND = Z_DESSUS + H_MODULE + 0.3 + GNSS[2]        # face intérieure du couvercle

# Cavité intérieure (carte + jeu)
X0, X1 = -JEU, CARTE_L + JEU
Y0, Y1 = -CARTE_H - JEU, JEU

# ---------------------------------------------------------------- pièces placées (repère ci-dessus)
CENTRE_MODULE = (27.35, -18.05)
SW1_X, SW1_AVANT = 36.55, -36.10       # bouton SOS : axe et face avant de l'actionneur (STEP)
SW1_Z = Z_DESSUS + 0.67                # axe de l'actionneur (pièce de 1,34 mm)
LED = (25.05, -33.55)                  # D10, LED RVB, face supérieure
LED_HAUT = Z_DESSUS + 0.92
TUBE_LUMIERE = 3.0                     # jonc acrylique transparent Ø 3 mm
NERVURE_BATTERIE_X = 29.85             # la batterie s'appuie sur la paroi gauche ; nervure à droite
VIBREUR = (36.0, -21.6, 10.0, 2.7)     # moteur pastille Ø 10 × 2,7 mm collé sur le fond, sous M+ / M−
PIEZO = (7.2, -22.0, 12.0, 0.6)        # disque piézo Ø 12 mm collé sous le couvercle (zone libre à gauche)
CHARGE = (36.0, 3.4, 8.2, 4.2, 5.0)    # connecteur magnétique 2 broches : X, Z, largeur, hauteur, profondeur
ELECTRODE = (15.0, -18.0, 16.2, 0.6)   # disque inox Ø 16 × 0,5 mm, encastré sous le fond
ANTENNE_LTE = (0.5, 40.5, Z_DESSUS + 0.5, Z_PLAFOND - 0.3, 0.4)   # FPC collée sur la paroi Y = 0 : X, Z, creux
SANGLE = 16.0                          # largeur de la sangle (barrettes à ressort de 16 mm)
ENCOCHE_FILS_X = 31.5                  # passage des fils du piézo, paroi Y = −36

# Bord bas : ni appui sous la languette du bouton SOS, ni devant l'encoche des fils du piézo.
EXCLUS_BAS = ((SW1_X - 4.0, SW1_X + 4.0), (ENCOCHE_FILS_X - 2.0, ENCOCHE_FILS_X + 2.0))

# Pastilles qui reçoivent un fil soudé : aucun appui dessus.
PASTILLES_CABLEES = {
    'TP1': (16.44, 32.84, 2.5), 'TP2': (20.55, 32.84, 2.5), 'TP8': (2.44, 31.45, 2.5), 'TP9': (6.55, 31.45, 2.5),
    'TP17': (10.14, 30.95, 1.5), 'TP30': (34.45, 32.34, 1.5), 'TP31': (37.55, 32.34, 1.5),
    'TP32': (39.05, 20.45, 1.5), 'TP33': (39.05, 23.05, 1.5), 'TP34': (15.94, 26.44, 1.5),
    'TP35': (18.74, 27.55, 1.5), 'TP36': (11.44, 22.05, 1.5),
}


# ================================================================= carte
def lire_carte() -> tuple[list[tuple[str, cq.Shape]], cq.Shape]:
    """Pièces de la carte, placées dans le repère du boîtier (face supérieure relevée de 0,4 mm)."""
    doc = TDocStd_Document(TCollection_ExtendedString('carte'))
    lecteur = STEPCAFControl_Reader()
    lecteur.SetNameMode(True)
    if lecteur.ReadFile(str(STEP_CARTE)) != IFSelect_RetDone:
        raise SystemExit(f'lecture impossible : {STEP_CARTE}')
    lecteur.Transfer(doc)
    outil = XCAFDoc_DocumentTool.ShapeTool_s(doc.Main())
    libres = TDF_LabelSequence()
    outil.GetFreeShapes(libres)
    composants = TDF_LabelSequence()
    outil.GetComponents_s(libres.Value(1), composants)
    pieces = []
    for i in range(1, composants.Length() + 1):
        etiquette = composants.Value(i)
        nom = TDataStd_Name()
        ref = nom.Get().ToExtString() if etiquette.FindAttribute(TDataStd_Name.GetID_s(), nom) else '?'
        forme = cq.Shape.cast(outil.GetShape_s(etiquette))
        boite = forme.BoundingBox()
        if boite.xlen > 40 and boite.ylen > 35:
            continue                                    # le circuit nu est remplacé par une plaque de 1,6 mm
        dessus = boite.zmax > EP_CARTE_STEP / 2      # le porte-SIM et les condensateurs s'enfoncent dans la carte
        dz = Z_CARTE + (EP_CARTE - EP_CARTE_STEP if dessus else 0.0)
        pieces.append((ref, forme.translate(cq.Vector(-ORIGINE_STEP[0], -ORIGINE_STEP[1], dz))))
    plaque = (cq.Workplane('XY').box(CARTE_L, CARTE_H, EP_CARTE, centered=False)
              .translate((0, -CARTE_H, Z_CARTE)).val())
    return pieces, plaque


def zones_libres(pieces, dessus: bool, profondeur: float, longueur: float) -> list[tuple[str, float, float]]:
    """Positions le long des bords où une bande de `profondeur` mm ne touche aucune pièce de la face choisie.

    Retourne (bord, centre, longueur) avec bord ∈ {'gauche', 'droite', 'haut', 'bas'}."""
    boites = []
    for ref, forme in pieces:
        b = forme.BoundingBox()
        if (b.zmax > Z_CARTE + EP_CARTE / 2) == dessus:
            boites.append((b.xmin - 0.2, b.ymin - 0.2, b.xmax + 0.2, b.ymax + 0.2))
    if not dessus:
        boites += [(x0, -CARTE_H - 1, x1, -CARTE_H + 2) for x0, x1 in EXCLUS_BAS]
        for x, y, cote in PASTILLES_CABLEES.values():
            demi = cote / 2 + 1.2
            boites.append((x - demi, -y - demi, x + demi, -y + demi))
    bandes = {
        'gauche': lambda a, b: (0, a, profondeur, b), 'droite': lambda a, b: (CARTE_L - profondeur, a, CARTE_L, b),
        'haut': lambda a, b: (a, -profondeur, b, 0), 'bas': lambda a, b: (a, -CARTE_H, b, -CARTE_H + profondeur),
    }
    trouvees = []
    for bord, bande in bandes.items():
        etendue = CARTE_H if bord in ('gauche', 'droite') else CARTE_L
        debut = None
        pas = 0.1
        positions = [i * pas for i in range(int(etendue / pas) + 1)]
        for p in positions + [None]:
            libre = False
            if p is not None:
                a, b = (-p - pas, -p) if bord in ('gauche', 'droite') else (p, p + pas)
                r = bande(a, b)
                libre = 1.0 < p < etendue - 1.0 and not any(
                    r[0] < q[2] and q[0] < r[2] and r[1] < q[3] and q[1] < r[3] for q in boites)
            if libre and debut is None:
                debut = p
            elif not libre and debut is not None:
                fin = p if p is not None else etendue
                if fin - debut >= longueur:
                    trouvees.append((bord, (debut + fin) / 2, fin - debut))
                debut = None
    return trouvees


# ================================================================= fond
def boite(x0, y0, z0, x1, y1, z1) -> cq.Workplane:
    return cq.Workplane('XY').box(x1 - x0, y1 - y0, z1 - z0, centered=False).translate((x0, y0, z0))


def cylindre(x, y, z0, z1, d) -> cq.Workplane:
    return cq.Workplane('XY').circle(d / 2).extrude(z1 - z0).translate((x, y, z0))


def fond(appuis) -> cq.Workplane:
    ext = boite(X0 - PAROI, Y0 - PAROI, -FOND, X1 + PAROI, Y1 + PAROI, Z_PLAFOND)
    ext = ext.edges('|Z').fillet(3.0)
    corps = ext.cut(boite(X0, Y0, 0, X1, Y1, Z_PLAFOND + 1))

    # Appuis de la carte : consoles à 45° sous le bord, aux endroits libres de la face inférieure.
    for bord, centre, longueur in appuis:
        lg = min(longueur, 6.0) - 0.4
        saillie = JEU + 0.8
        if bord in ('gauche', 'droite'):
            x_paroi = X0 if bord == 'gauche' else X1
            sens = 1 if bord == 'gauche' else -1
            profil = (cq.Workplane('XZ').polyline([(0, Z_CARTE), (sens * saillie, Z_CARTE),
                                                    (0, Z_CARTE - saillie * 1.2)]).close()
                      .extrude(lg / 2, both=True))
            corps = corps.union(profil.translate((x_paroi, -centre, 0)))
        else:
            y_paroi = Y1 if bord == 'haut' else Y0
            sens = -1 if bord == 'haut' else 1
            profil = (cq.Workplane('YZ').polyline([(0, Z_CARTE), (sens * saillie, Z_CARTE),
                                                    (0, Z_CARTE - saillie * 1.2)]).close()
                      .extrude(lg / 2, both=True))
            corps = corps.union(profil.translate((centre, y_paroi, 0)))

    # Nervure qui tient la batterie contre la paroi gauche et laisse la bande du vibreur libre.
    corps = corps.union(boite(NERVURE_BATTERIE_X, Y0 + 3, 0, NERVURE_BATTERIE_X + 0.8, Y1 - 3, 3.0))
    # Butées du vibreur (anneau ouvert).
    vx, vy, vd, vh = VIBREUR
    anneau = cylindre(vx, vy, 0, 1.2, vd + 2.0).cut(cylindre(vx, vy, 0, 2, vd + 0.4))
    anneau = anneau.cut(boite(vx - 1.5, vy, 0, vx + 1.5, vy + vd, 2))           # passage des fils
    corps = corps.union(anneau)

    # Bouton SOS : languette souple dans la paroi Y = −36, ergot sur l'actionneur.
    z_bas, z_haut, demi = SW1_Z - 3.5, SW1_Z + 3.5, 2.6
    y_ext = Y0 - PAROI
    fente = 0.6
    for x0, x1 in ((SW1_X - demi - fente, SW1_X - demi), (SW1_X + demi, SW1_X + demi + fente)):
        corps = corps.cut(boite(x0, y_ext - 0.1, z_bas, x1, Y0 + 0.1, z_haut))
    corps = corps.cut(boite(SW1_X - demi - fente, y_ext - 0.1, z_bas - fente, SW1_X + demi + fente, Y0 + 0.1, z_bas))
    corps = corps.cut(boite(SW1_X - demi, y_ext - 0.1, z_bas, SW1_X + demi, y_ext + 0.8, z_haut))   # languette amincie
    corps = corps.cut(cylindre(SW1_X, y_ext + 0.8, SW1_Z, SW1_Z + 0.01, 0.1))
    ergot = boite(SW1_X - 0.9, Y0, SW1_Z - 0.6, SW1_X + 0.9, SW1_AVANT - 0.05, SW1_Z + 0.6)
    corps = corps.union(ergot)

    # Connecteur magnétique de charge, paroi Y = −36, dans la bande du vibreur.
    cx, cz, cl, ch, _ = CHARGE
    corps = corps.cut(boite(cx - cl / 2, Y0 - PAROI - 0.1, cz - ch / 2, cx + cl / 2, Y0 + 0.1, cz + ch / 2))

    # Électrode de peau : creux sous le fond, trou du fil et rainure vers la bande du vibreur.
    ex, ey, ed, ep = ELECTRODE
    corps = corps.cut(cylindre(ex, ey, -FOND - 0.1, -FOND + ep, ed))
    trou_x = ex + ed / 2 - 1.5
    corps = corps.cut(cylindre(trou_x, ey, -FOND, 0.1, 1.2))
    corps = corps.cut(boite(trou_x, ey - 0.6, -0.6, NERVURE_BATTERIE_X + 1.5, ey + 0.6, 0.1))
    corps = corps.cut(boite(NERVURE_BATTERIE_X - 0.1, ey - 0.6, -0.6, NERVURE_BATTERIE_X + 0.9, ey + 0.6, 3.1))

    # Antenne LTE souple : creux de 0,4 mm sur la paroi Y = 0.
    ax0, ax1, az0, az1, creux = ANTENNE_LTE
    corps = corps.cut(boite(ax0, Y1 - 0.01, az0, ax1, Y1 + creux, az1))

    # Passage des fils du piézo, paroi Y = −36.
    corps = corps.cut(boite(ENCOCHE_FILS_X - 1.0, Y0 - 1.0, BATTERIE[2], ENCOCHE_FILS_X + 1.0, Y0 + 0.01, Z_PLAFOND + 1))

    # Attaches de la sangle sur les petits côtés (X), barrettes à ressort Ø 1,5 mm (trous Ø 1,1 mm).
    for cote in (-1, 1):
        x_paroi = X0 - PAROI if cote < 0 else X1 + PAROI
        for dy in (-1, 1):
            y_corne = -CARTE_H / 2 + dy * (SANGLE / 2 + 0.3 + 1.2)
            corne = boite(0, -1.2, -FOND, 6.0, 1.2, 4.5)
            corne = corne.edges('|Y').fillet(1.0)
            corne = corne.translate((x_paroi if cote > 0 else x_paroi - 6.0, y_corne, 0))
            corps = corps.union(corne)
        barre = (cq.Workplane('XZ').circle(0.55).extrude(SANGLE / 2 + 3, both=True)
                 .translate((x_paroi + cote * 3.5, -CARTE_H / 2, 1.5)))
        corps = corps.cut(barre)
        # Fil de la boucle anti-arrachement : un trou par côté, au-dessus de la batterie.
        fil = (cq.Workplane('YZ').circle(0.6).extrude(PAROI + 0.2)
               .translate((x_paroi - (PAROI + 0.1 if cote > 0 else -0.1) if cote > 0 else x_paroi - 0.1,
                           -CARTE_H / 2, Z_CARTE - 1.0)))
        corps = corps.cut(fil)

    # Rainures des clips (parois X), encoche d'ouverture (paroi Y = 0).
    for x_paroi, sens in ((X0, -1), (X1, 1)):
        for yc in (-9.0, -27.0):
            rainure = boite(min(x_paroi, x_paroi + sens * 0.6), yc - 4.0, Z_PLAFOND - 1.9,
                            max(x_paroi, x_paroi + sens * 0.6), yc + 4.0, Z_PLAFOND - 1.1)
            corps = corps.cut(rainure)
    corps = corps.cut(boite(CARTE_L / 2 - 3, Y1 - 0.1, Z_PLAFOND - 1.0, CARTE_L / 2 + 3, Y1 + PAROI + 0.1,
                            Z_PLAFOND + 0.1))
    return corps


# ================================================================= couvercle
def couvercle(appuis_dessus) -> cq.Workplane:
    plaque = boite(X0 - PAROI, Y0 - PAROI, Z_PLAFOND, X1 + PAROI, Y1 + PAROI, Z_PLAFOND + COUVERCLE)
    plaque = plaque.edges('|Z').fillet(3.0).faces('>Z').edges().fillet(0.8)

    # Lèvres à clips sur les parois X.
    for x_paroi, sens in ((X0, 1), (X1, -1)):
        x_ext = x_paroi + sens * JEU_COUVERCLE
        x_int = x_ext + sens * 1.0
        for yc in (-9.0, -27.0):
            levre = boite(min(x_ext, x_int), yc - 5.0, Z_PLAFOND - 2.6, max(x_ext, x_int), yc + 5.0, Z_PLAFOND)
            bosse = boite(min(x_ext, x_ext - sens * 0.4), yc - 3.5, Z_PLAFOND - 1.8,
                          max(x_ext, x_ext - sens * 0.4), yc + 3.5, Z_PLAFOND - 1.2)
            plaque = plaque.union(levre).union(bosse)

    # Appuis sur le dessus de la carte, le long des bords libres.
    for bord, centre, longueur in appuis_dessus:
        lg = min(longueur, 4.0) - 0.4
        if bord in ('gauche', 'droite'):
            x0 = 0.0 if bord == 'gauche' else CARTE_L - 1.0
            plot = boite(x0, -centre - lg / 2, Z_DESSUS + 0.1, x0 + 1.0, -centre + lg / 2, Z_PLAFOND)
        else:
            y0 = -1.0 if bord == 'haut' else -CARTE_H
            plot = boite(centre - lg / 2, y0, Z_DESSUS + 0.1, centre + lg / 2, y0 + 1.0, Z_PLAFOND)
        plaque = plaque.union(plot)

    # Logement de l'antenne GNSS : quatre équerres de 1,2 mm.
    gx, gy = CENTRE_MODULE
    demi = GNSS[0] / 2
    for sx in (-1, 1):
        for sy in (-1, 1):
            coin_x, coin_y = gx + sx * demi, gy + sy * demi
            for (a, b) in (((coin_x, coin_x + sx * 0.8), (coin_y - sy * 5, coin_y + sy * 0.8)),
                           ((coin_x - sx * 5, coin_x + sx * 0.8), (coin_y, coin_y + sy * 0.8))):
                plaque = plaque.union(boite(min(a), min(b), Z_PLAFOND - 1.2, max(a), max(b), Z_PLAFOND))

    # Tube de lumière au-dessus de la LED.
    lx, ly = LED
    tube = cylindre(lx, ly, LED_HAUT + 0.4, Z_PLAFOND, TUBE_LUMIERE + 1.4)
    plaque = plaque.union(tube).cut(cylindre(lx, ly, LED_HAUT, Z_PLAFOND + COUVERCLE + 1, TUBE_LUMIERE + 0.15))

    # Piézo : anneau de centrage et ouïes.
    px, py, pd, _ = PIEZO
    anneau = cylindre(px, py, Z_PLAFOND - 1.0, Z_PLAFOND, pd + 1.6).cut(cylindre(px, py, Z_PLAFOND - 2, Z_PLAFOND + 1,
                                                                                    pd + 0.4))
    anneau = anneau.cut(boite(px - 1.0, py - pd, Z_PLAFOND - 2, px + 1.0, py, Z_PLAFOND + 1))    # passage des fils
    plaque = plaque.union(anneau)
    for dx, dy in ((0, 0), (2.4, 0), (-2.4, 0), (0, 2.4), (0, -2.4), (1.7, 1.7), (-1.7, 1.7), (1.7, -1.7),
                   (-1.7, -1.7)):
        plaque = plaque.cut(cylindre(px + dx, py + dy, Z_PLAFOND - 0.1, Z_PLAFOND + COUVERCLE + 0.1, 1.0))
    return plaque


# ================================================================= pièces achetées (volumes maximaux)
def achats() -> dict[str, cq.Workplane]:
    bx, by, bz = BATTERIE
    vx, vy, vd, vh = VIBREUR
    px, py, pd, ph = PIEZO
    gx, gy = CENTRE_MODULE
    cx, cz, cl, ch, cp = CHARGE
    return {
        'batterie': boite(X0 + 0.05, -CARTE_H / 2 - by / 2, 0, X0 + 0.05 + bx, -CARTE_H / 2 + by / 2, bz),
        'vibreur': cylindre(vx, vy, 0, vh, vd),
        'piezo': cylindre(px, py, Z_PLAFOND - ph, Z_PLAFOND, pd),
        'antenne GNSS': boite(gx - 12.5, gy - 12.5, Z_PLAFOND - GNSS[2], gx + 12.5, gy + 12.5, Z_PLAFOND),
        'connecteur de charge': boite(cx - cl / 2 + 0.1, Y0 - PAROI + 0.2, cz - ch / 2 + 0.1, cx + cl / 2 - 0.1,
                                      Y0 - PAROI + cp, cz + ch / 2 - 0.1),
        'antenne LTE': boite(ANTENNE_LTE[0] + 0.5, Y1 + 0.05, ANTENNE_LTE[2] + 0.2, ANTENNE_LTE[1] - 0.5,
                             Y1 + ANTENNE_LTE[4], ANTENNE_LTE[3] - 0.2),
        'jonc de lumière': cylindre(LED[0], LED[1], LED_HAUT + 0.1, Z_PLAFOND + COUVERCLE, TUBE_LUMIERE),
        'électrode': cylindre(ELECTRODE[0], ELECTRODE[1], -FOND, -FOND + 0.5, 16.0),
    }


# ================================================================= contrôles
def volume_commun(a: cq.Shape, b: cq.Shape) -> float:
    ba, bb = a.BoundingBox(), b.BoundingBox()
    if ba.xmax < bb.xmin or bb.xmax < ba.xmin or ba.ymax < bb.ymin or bb.ymax < ba.ymin or \
            ba.zmax < bb.zmin or bb.zmax < ba.zmin:
        return 0.0
    return a.intersect(b).Volume()


def controler(volumes: dict[str, cq.Shape]) -> list[str]:
    noms = list(volumes)
    defauts = []
    for i, a in enumerate(noms):
        for b in noms[i + 1:]:
            v = volume_commun(volumes[a], volumes[b])
            if v > 1e-3:
                defauts.append(f'{a} ∩ {b} : {v:.3f} mm³')
    return defauts


def main() -> None:
    SORTIE.mkdir(exist_ok=True)
    pieces, plaque = lire_carte()
    appuis = zones_libres(pieces, dessus=False, profondeur=0.8, longueur=2.5)
    appuis_dessus = zones_libres(pieces, dessus=True, profondeur=1.0, longueur=2.0)
    le_fond, le_couvercle = fond(appuis), couvercle(appuis_dessus)
    pieces_achetees = achats()

    carte = cq.Compound.makeCompound([plaque] + [f for _, f in pieces])
    volumes = {'fond': le_fond.val(), 'couvercle': le_couvercle.val(), 'carte': carte}
    volumes.update({nom: v.val() for nom, v in pieces_achetees.items()})
    # Contacts voulus : le jonc traverse le couvercle, l'électrode et le connecteur sont dans leurs logements.
    defauts = [d for d in controler(volumes) if not d.startswith('couvercle ∩ jonc')]

    cotes = {
        'exterieur_mm': [round(X1 - X0 + 2 * PAROI, 2), round(Y1 - Y0 + 2 * PAROI, 2),
                         round(Z_PLAFOND + FOND + COUVERCLE, 2)],
        'interieur_mm': [round(X1 - X0, 2), round(Y1 - Y0, 2), round(Z_PLAFOND, 2)],
        'dessous_carte_z': Z_CARTE, 'dessus_carte_z': Z_DESSUS,
        'appuis_dessous': [(b, round(c, 1), round(l, 1)) for b, c, l in appuis],
        'appuis_dessus': [(b, round(c, 1), round(l, 1)) for b, c, l in appuis_dessus],
        'interferences': defauts,
    }
    (SORTIE / 'controle.json').write_text(json.dumps(cotes, ensure_ascii=False, indent=2), encoding='utf-8')
    print(json.dumps(cotes, ensure_ascii=False, indent=2))

    cq.exporters.export(le_fond, str(SORTIE / 'fond.stl'), tolerance=0.02, angularTolerance=0.1)
    cq.exporters.export(le_couvercle.rotate((0, 0, 0), (1, 0, 0), 180), str(SORTIE / 'couvercle.stl'),
                        tolerance=0.02, angularTolerance=0.1)
    ensemble = cq.Assembly(name='boitier-fasoguardian-v1')
    ensemble.add(le_fond, name='fond', color=cq.Color(0.15, 0.35, 0.25))
    ensemble.add(le_couvercle, name='couvercle', color=cq.Color(0.2, 0.45, 0.3, 0.6))
    ensemble.add(cq.Workplane().add(carte), name='carte', color=cq.Color(0.1, 0.5, 0.2))
    for nom, v in pieces_achetees.items():
        ensemble.add(v, name=nom.replace(' ', '-'), color=cq.Color(0.7, 0.6, 0.3))
    ensemble.save(str(SORTIE / 'assemblage.step'))
    for nom, forme in (('fond', le_fond), ('couvercle', le_couvercle)):
        cq.exporters.export(forme, str(SORTIE / f'{nom}.step'))
    if defauts:
        print('INTERFÉRENCES :', *defauts, sep='\n  ')
        sys.exit(1)
    print('aucune interférence ; fichiers écrits dans', SORTIE)


if __name__ == '__main__':
    main()
