import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../api/modeles.dart';
import '../theme.dart';

const ouagadougou = LatLng(12.3714, -1.5197);

/// Fond de carte : tuiles d'OpenStreetMap, comme l'application web. En thème sombre, le même filtre que
/// l'application web (fond.css) : invert(1) hue-rotate(200deg) brightness(1.5) contrast(.85) saturate(.35).
class FondDeCarte extends StatelessWidget {
  const FondDeCarte({super.key});

  @override
  Widget build(BuildContext context) {
    final tuiles = TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'bf.fasoguardian.parents',
      maxNativeZoom: 19,
    );
    if (!context.c.sombre) return tuiles;
    return ColorFiltered(colorFilter: ColorFilter.matrix(_filtreSombre), child: tuiles);
  }
}

final List<double> _filtreSombre = _composer([_inverser(), _teinte(200), _luminosite(1.5), _contraste(0.85), _saturation(0.35)]);

// Matrices 4×5 des filtres CSS (Filter Effects Module), composées dans l'ordre d'application.
List<double> _inverser() => [-1, 0, 0, 0, 255, 0, -1, 0, 0, 255, 0, 0, -1, 0, 255, 0, 0, 0, 1, 0];
List<double> _luminosite(double b) => [b, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, 1, 0];
List<double> _contraste(double k) {
  final t = 127.5 * (1 - k);
  return [k, 0, 0, 0, t, 0, k, 0, 0, t, 0, 0, k, 0, t, 0, 0, 0, 1, 0];
}

List<double> _saturation(double s) => [
  0.213 + 0.787 * s,
  0.715 - 0.715 * s,
  0.072 - 0.072 * s,
  0,
  0,
  0.213 - 0.213 * s,
  0.715 + 0.285 * s,
  0.072 - 0.072 * s,
  0,
  0,
  0.213 - 0.213 * s,
  0.715 - 0.715 * s,
  0.072 + 0.928 * s,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
];

List<double> _teinte(double degres) {
  final a = degres * math.pi / 180;
  final co = math.cos(a), si = math.sin(a);
  return [
    0.213 + co * 0.787 - si * 0.213,
    0.715 - co * 0.715 - si * 0.715,
    0.072 - co * 0.072 + si * 0.928,
    0,
    0,
    0.213 - co * 0.213 + si * 0.143,
    0.715 + co * 0.285 + si * 0.140,
    0.072 - co * 0.072 - si * 0.283,
    0,
    0,
    0.213 - co * 0.213 - si * 0.787,
    0.715 - co * 0.715 + si * 0.715,
    0.072 + co * 0.928 + si * 0.072,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];
}

/// Applique les matrices dans l'ordre : le résultat vaut ... × m2 × m1.
List<double> _composer(List<List<double>> matrices) {
  var r = [1.0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0].map((v) => v.toDouble()).toList();
  for (final m in matrices) {
    final produit = List<double>.filled(20, 0);
    for (var ligne = 0; ligne < 4; ligne++) {
      for (var col = 0; col < 5; col++) {
        var somme = col == 4 ? m[ligne * 5 + 4] : 0.0;
        for (var k = 0; k < 4; k++) {
          somme += m[ligne * 5 + k] * r[k * 5 + col];
        }
        produit[ligne * 5 + col] = somme;
      }
    }
    r = produit;
  }
  return r;
}

/// Repère de l'enfant : initiale cerclée d'accent entourée d'un halo qui pulse (position récente) ;
/// grisé et immobile si la position est ancienne.
Marker repereEnfant(BuildContext context, LatLng point, String initiale, {bool attenue = false}) => Marker(
  point: point,
  width: 96,
  height: 96,
  child: _RepereVivant(initiale: initiale, attenue: attenue),
);

class _RepereVivant extends StatefulWidget {
  const _RepereVivant({required this.initiale, required this.attenue});

  final String initiale;
  final bool attenue;

  @override
  State<_RepereVivant> createState() => _RepereVivantState();
}

class _RepereVivantState extends State<_RepereVivant> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000))..repeat();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final couleur = widget.attenue ? c.texte3 : c.accent;
    final pastille = Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.surface,
        shape: BoxShape.circle,
        border: Border.all(color: couleur, width: 4),
        boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 16, offset: Offset(0, 6))],
      ),
      child: Text(widget.initiale, style: Textes.h3.copyWith(color: c.texte)),
    );
    if (widget.attenue) return Center(child: pastille);
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, enfant) => Stack(
        alignment: Alignment.center,
        children: [
          for (final decalage in [0.0, 0.5])
            Builder(
              builder: (context) {
                final p = Curves.easeOut.transform((_anim.value + decalage) % 1);
                return Container(
                  width: 52 + 44 * p,
                  height: 52 + 44 * p,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: couleur.withValues(alpha: 0.35 * (1 - p)),
                  ),
                );
              },
            ),
          enfant!,
        ],
      ),
      child: pastille,
    );
  }
}

/// Cercle d'incertitude autour d'une position (rayon = précision de la mesure).
CircleMarker cercleIncertitude(BuildContext context, Position p) => CircleMarker(
  point: LatLng(p.latitude, p.longitude),
  radius: p.precisionM,
  useRadiusInMeter: true,
  color: context.c.accent.withValues(alpha: 0.14),
  borderColor: context.c.accent.withValues(alpha: 0.5),
  borderStrokeWidth: 1.5,
);

/// Formes des Safe Zones : vert si surveillée, gris pointillé sinon.
List<CircleMarker> cerclesZones(BuildContext context, List<Zone> zones) => [
  for (final z in zones.where((z) => z.forme == 'CERCLE' && z.centre != null))
    CircleMarker(
      point: LatLng(z.centre!.$1, z.centre!.$2),
      radius: z.rayonM ?? 100,
      useRadiusInMeter: true,
      color: (z.active ? context.c.succes : context.c.texte3).withValues(alpha: 0.10),
      borderColor: z.active ? context.c.succes : context.c.texte3,
      borderStrokeWidth: 2,
    ),
];

List<Polygon> polygonesZones(BuildContext context, List<Zone> zones) => [
  for (final z in zones.where((z) => z.forme == 'POLYGONE' && z.sommets.length >= 3))
    Polygon(
      points: [for (final s in z.sommets) LatLng(s.$1, s.$2)],
      color: (z.active ? context.c.succes : context.c.texte3).withValues(alpha: 0.10),
      borderColor: z.active ? context.c.succes : context.c.texte3,
      borderStrokeWidth: 2,
    ),
];

/// Mention obligatoire des données d'OpenStreetMap.
class Attribution extends StatelessWidget {
  const Attribution({super.key, this.auDessus = 0});

  /// Hauteur réservée en bas (fiche posée sur la carte) : la mention reste visible au-dessus.
  final double auDessus;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.bottomRight,
    child: Container(
      margin: EdgeInsets.fromLTRB(6, 6, 6, 6 + auDessus),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: context.c.surface.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(6)),
      child: Text('© OpenStreetMap', style: Textes.legende.copyWith(color: context.c.texte3, fontSize: 10)),
    ),
  );
}
