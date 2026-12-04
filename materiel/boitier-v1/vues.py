"""Vues de contrôle du boîtier (PNG ombrés) : fermé, éclaté avec la carte et les pièces, couvercle vu de dessous.

À lancer après boitier.py, avec le même environnement CadQuery (VTK, rendu hors écran)."""
import cadquery as cq
import vtk

import boitier as B

pieces, plaque = B.lire_carte()
fond = B.fond(B.zones_libres(pieces, False, 0.8, 2.5)).val()
couvercle = B.couvercle(B.zones_libres(pieces, True, 1.0, 2.0)).val()
achats = {n: v.val() for n, v in B.achats().items()}
carte_nue = plaque
composants = cq.Compound.makeCompound([s for _, s in pieces])

VERT, VERT_CLAIR, CARTE, PIECE, OR = (0.16, 0.42, 0.30), (0.40, 0.68, 0.52), (0.10, 0.45, 0.22), (0.25, 0.25, 0.28), \
    (0.85, 0.65, 0.25)


def acteur(forme: cq.Shape, couleur, opacite=1.0, dz=0.0):
    forme = forme.translate(cq.Vector(0, 0, dz))
    donnees = forme.toVtkPolyData(0.02, 0.2)
    m = vtk.vtkPolyDataMapper()
    m.SetInputData(donnees)
    a = vtk.vtkActor()
    a.SetMapper(m)
    a.GetProperty().SetColor(*couleur)
    a.GetProperty().SetOpacity(opacite)
    a.GetProperty().SetSpecular(0.2)
    return a


def rendre(acteurs, nom, azimut=-35, elevation=28, zoom=1.15):
    r = vtk.vtkRenderer()
    r.SetBackground(1, 1, 1)
    for a in acteurs:
        r.AddActor(a)
    f = vtk.vtkRenderWindow()
    f.SetOffScreenRendering(1)
    f.AddRenderer(r)
    f.SetSize(1100, 900)
    cam = r.GetActiveCamera()
    cam.SetFocalPoint(0, 0, 0)
    cam.SetPosition(0, -1, 0)
    cam.SetViewUp(0, 0, 1)
    r.ResetCamera()
    cam.Azimuth(azimut)
    cam.Elevation(elevation)
    cam.OrthogonalizeViewUp()
    r.ResetCamera()
    cam.Zoom(zoom)
    f.Render()
    capture = vtk.vtkWindowToImageFilter()
    capture.SetInput(f)
    capture.Update()
    ecrivain = vtk.vtkPNGWriter()
    ecrivain.SetFileName(str(B.SORTIE / f'{nom}.png'))
    ecrivain.SetInputConnection(capture.GetOutputPort())
    ecrivain.Write()


rendre([acteur(fond, VERT), acteur(couvercle, VERT_CLAIR)], 'vue-ferme')
rendre([acteur(fond, VERT), acteur(carte_nue, CARTE, dz=16), acteur(composants, PIECE, dz=16),
        acteur(achats['batterie'], (0.55, 0.55, 0.6), dz=6), acteur(achats['vibreur'], OR, dz=6),
        acteur(achats['antenne GNSS'], OR, dz=30), acteur(achats['piezo'], OR, dz=36),
        acteur(couvercle, VERT_CLAIR, 0.55, dz=36)], 'vue-eclatee', elevation=22, zoom=1.0)
rendre([acteur(fond, VERT), acteur(carte_nue, CARTE), acteur(composants, PIECE),
        acteur(achats['batterie'], (0.55, 0.55, 0.6))], 'vue-fond-avec-carte', elevation=40)
rendre([acteur(fond, VERT)], 'vue-fond-dessous', azimut=-35, elevation=-35)
rendre([acteur(couvercle, VERT_CLAIR)], 'vue-couvercle-dessous', azimut=-35, elevation=-45)
print('vues écrites')
