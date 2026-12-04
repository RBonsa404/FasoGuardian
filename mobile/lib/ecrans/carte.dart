import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../api/client.dart';
import '../api/modeles.dart';
import '../etat.dart';
import '../libelles.dart';
import '../theme.dart';
import '../widgets/carte.dart';
import '../widgets/communs.dart';

/// Onglet Carte : la position en direct (avec le suivi rapproché) ou les trajets d'une journée.
class EcranCarte extends StatefulWidget {
  const EcranCarte({super.key});

  @override
  State<EcranCarte> createState() => _EcranCarteState();
}

class _EcranCarteState extends State<EcranCarte> {
  bool _trajets = false;

  @override
  Widget build(BuildContext context) {
    final etat = Portee.de(context);
    final enfant = etat.enfant;
    final c = context.c;
    if (enfant == null) {
      return Center(child: Text('Aucun enfant à afficher.', style: Textes.corps.copyWith(color: c.texte2)));
    }
    return Stack(
      children: [
        Positioned.fill(
          child: _trajets
              ? _Trajets(key: ValueKey('t${enfant.id}'), enfant: enfant)
              : _Direct(key: ValueKey('d${enfant.id}'), enfant: enfant),
        ),
        Positioned(
          top: MediaQuery.paddingOf(context).top + 12,
          left: 16,
          right: 16,
          child: Center(
            child: SegmentedButton<bool>(
              style: SegmentedButton.styleFrom(
                backgroundColor: c.surface.withValues(alpha: 0.95),
                selectedBackgroundColor: c.primaire,
                selectedForegroundColor: Colors.white,
                foregroundColor: c.texte,
                side: BorderSide(color: c.trait),
                textStyle: Textes.labelFort,
              ),
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('En direct'), icon: Icon(Icons.radar_rounded, size: 18)),
                ButtonSegment(value: true, label: Text('Trajets'), icon: Icon(Icons.timeline_rounded, size: 18)),
              ],
              selected: {_trajets},
              onSelectionChanged: (choix) => setState(() => _trajets = choix.first),
            ),
          ),
        ),
      ],
    );
  }
}

/// Position en direct. Le suivi rapproché demande au bracelet une position par minute pendant 30 minutes.
class _Direct extends StatefulWidget {
  const _Direct({super.key, required this.enfant});

  final Enfant enfant;

  @override
  State<_Direct> createState() => _DirectState();
}

class _DirectState extends State<_Direct> {
  final _carte = MapController();
  List<Zone> _zones = const [];
  ModeAlerte? _mode;
  bool _bascule = false;
  Timer? _minuteur;
  DateTime? _derniereCentree;

  @override
  void initState() {
    super.initState();
    unawaited(_charger());
    _minuteur = Timer.periodic(const Duration(seconds: 15), (_) => unawaited(_relire()));
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    super.dispose();
  }

  Future<void> _charger() async {
    final services = Portee.lire(context).services;
    try {
      final (zones, mode) = (await services.zones(widget.enfant.id), await services.modeAlerte(widget.enfant.id));
      if (mounted) {
        setState(() {
          _zones = zones;
          _mode = mode;
        });
      }
    } on ErreurApi {
      // Sans bracelet, ni zones ni suivi rapproché : la carte reste centrée sur Ouagadougou.
    }
  }

  Future<void> _relire() async {
    final etat = Portee.lire(context);
    try {
      etat.majSituation(await etat.services.situation(widget.enfant.id));
    } on ErreurApi {
      // La prochaine relecture réessaiera.
    }
  }

  Future<void> _basculerSuivi() async {
    final services = Portee.lire(context).services;
    setState(() => _bascule = true);
    try {
      final mode = _mode?.actif == true
          ? await services.arreterModeAlerte(widget.enfant.id)
          : await services.activerModeAlerte(widget.enfant.id);
      if (mounted) setState(() => _mode = mode);
    } on ErreurApi catch (e) {
      if (mounted) afficherMessage(context, e.message);
    }
    if (mounted) setState(() => _bascule = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final etat = Portee.de(context);
    final position = etat.situation?.position;
    final point = position == null ? null : LatLng(position.latitude, position.longitude);
    // Recentre la carte quand une nouvelle position arrive.
    if (position != null && _derniereCentree != position.mesureeLe) {
      final premiere = _derniereCentree == null;
      _derniereCentree = position.mesureeLe;
      if (!premiere) WidgetsBinding.instance.addPostFrameCallback((_) => _carte.move(point!, _carte.camera.zoom));
    }
    final mode = _mode;
    return Stack(
      children: [
        FlutterMap(
          mapController: _carte,
          options: MapOptions(initialCenter: point ?? ouagadougou, initialZoom: point == null ? 12 : 16),
          children: [
            const FondDeCarte(),
            CircleLayer(circles: cerclesZones(context, _zones)),
            PolygonLayer(polygons: polygonesZones(context, _zones)),
            if (position != null) CircleLayer(circles: [cercleIncertitude(context, position)]),
            if (point != null) MarkerLayer(markers: [repereEnfant(context, point, widget.enfant.initiale)]),
            const Attribution(auDessus: 190),
          ],
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 16,
          child: Bloc(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.enfant.prenom, style: Textes.h3.copyWith(color: c.texte)),
                          Text(
                            position == null
                                ? 'Aucune position reçue'
                                : 'Position ${ilYA(position.mesureeLe)} · ± ${position.precisionM.round()} m',
                            style: Textes.label.copyWith(color: c.texte2),
                          ),
                        ],
                      ),
                    ),
                    if (point != null)
                      IconButton.filledTonal(
                        tooltip: 'Recentrer sur ${widget.enfant.prenom}',
                        onPressed: () => _carte.move(point, 16),
                        icon: const Icon(Icons.center_focus_strong_rounded),
                      ),
                  ],
                ),
                if (mode != null) ...[
                  const SizedBox(height: 12),
                  if (mode.actif)
                    Banniere(
                      mode.alerteCritique
                          ? 'Suivi rapproché : une position par minute tant que l\'alerte critique est en cours.'
                          : 'Suivi rapproché : une position par minute${mode.jusquAu != null ? ' jusqu\'à ${heure(mode.jusquAu!)}' : ''}.',
                      ton: TonBanniere.succes,
                    ),
                  if (mode.actif) const SizedBox(height: 10),
                  if (!mode.alerteCritique)
                    Bouton(
                      mode.actif ? 'Arrêter le suivi rapproché' : 'Suivi rapproché pendant 30 min',
                      icone: mode.actif ? Icons.stop_circle_outlined : Icons.radar_rounded,
                      variante: mode.actif ? VarianteBouton.secondaire : VarianteBouton.primaire,
                      chargement: _bascule,
                      onPressed: _basculerSuivi,
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Trajets d'une journée : le tracé, le départ et l'arrivée, et un curseur pour rejouer le parcours.
class _Trajets extends StatefulWidget {
  const _Trajets({super.key, required this.enfant});

  final Enfant enfant;

  @override
  State<_Trajets> createState() => _TrajetsState();
}

class _TrajetsState extends State<_Trajets> {
  final _carte = MapController();
  DateTime _jour = DateTime.now();
  List<Position>? _points;
  String? _erreur;
  double _curseur = 1;
  Timer? _lecture;

  @override
  void initState() {
    super.initState();
    unawaited(_charger());
  }

  @override
  void dispose() {
    _lecture?.cancel();
    super.dispose();
  }

  Future<void> _charger() async {
    _lecture?.cancel();
    setState(() {
      _points = null;
      _erreur = null;
      _curseur = 1;
    });
    try {
      final points = await Portee.lire(context).services.trajet(widget.enfant.id, _jour);
      if (!mounted) return;
      setState(() => _points = points);
      if (points.length >= 2) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _carte.fitCamera(
            CameraFit.coordinates(
              coordinates: [for (final p in points) LatLng(p.latitude, p.longitude)],
              // Place pour les puces de date en haut et le lecteur en bas, plus le rayon du repère.
              padding: const EdgeInsets.fromLTRB(56, 200, 56, 230),
            ),
          );
        });
      } else if (points.length == 1) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _carte.move(LatLng(points.first.latitude, points.first.longitude), 16));
      }
    } on ErreurApi catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    }
  }

  void _lire() {
    if (_lecture?.isActive ?? false) {
      _lecture!.cancel();
      setState(() {});
      return;
    }
    if (_curseur >= 1) _curseur = 0;
    _lecture = Timer.periodic(const Duration(milliseconds: 60), (t) {
      if (!mounted) return t.cancel();
      setState(() => _curseur = (_curseur + 0.006).clamp(0, 1));
      if (_curseur >= 1) t.cancel();
    });
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final points = _points ?? const <Position>[];
    final traces = [for (final p in points) LatLng(p.latitude, p.longitude)];
    final rang = points.isEmpty ? 0 : (_curseur * (points.length - 1)).round();
    final parcouru = traces.isEmpty ? <LatLng>[] : traces.sublist(0, rang + 1);
    final jours = [for (var i = 0; i < 7; i++) DateTime.now().subtract(Duration(days: i))];

    return Stack(
      children: [
        FlutterMap(
          mapController: _carte,
          options: const MapOptions(initialCenter: ouagadougou, initialZoom: 13),
          children: [
            const FondDeCarte(),
            if (traces.length >= 2)
              PolylineLayer(
                polylines: [Polyline(points: traces, strokeWidth: 4, color: c.accent.withValues(alpha: 0.35))],
              ),
            if (parcouru.length >= 2)
              PolylineLayer(
                polylines: [Polyline(points: parcouru, strokeWidth: 5, color: c.accent)],
              ),
            if (traces.isNotEmpty)
              MarkerLayer(
                markers: [
                  Marker(
                    point: traces.first,
                    width: 16,
                    height: 16,
                    child: _Point(couleur: c.succes),
                  ),
                  Marker(
                    point: traces.last,
                    width: 16,
                    height: 16,
                    child: _Point(couleur: c.danger),
                  ),
                  repereEnfant(context, traces[rang], widget.enfant.initiale),
                ],
              ),
            const Attribution(auDessus: 190),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          top: MediaQuery.paddingOf(context).top + 64,
          child: SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final j in jours)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(jourLong(j)),
                      selected: j.day == _jour.day && j.month == _jour.month,
                      onSelected: (_) {
                        _jour = j;
                        unawaited(_charger());
                      },
                      showCheckmark: false,
                      labelStyle: Textes.labelFort.copyWith(color: j.day == _jour.day && j.month == _jour.month ? Colors.white : c.texte),
                      backgroundColor: c.surface,
                      selectedColor: c.primaire,
                      side: BorderSide(color: j.day == _jour.day && j.month == _jour.month ? c.primaire : c.trait),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 16,
          child: Bloc(
            padding: const EdgeInsets.all(16),
            child: _points == null && _erreur == null
                ? const SizedBox(height: 60, child: Center(child: CircularProgressIndicator()))
                : _erreur != null
                ? Banniere(_erreur!, ton: TonBanniere.erreur)
                : points.isEmpty
                ? Text('Aucune position enregistrée ce jour-là.', style: Textes.corps.copyWith(color: c.texte2))
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${jourLong(_jour)} · ${points.length} positions', style: Textes.h3.copyWith(color: c.texte)),
                                Text(
                                  'De ${heure(points.first.mesureeLe)} à ${heure(points.last.mesureeLe)}',
                                  style: Textes.label.copyWith(color: c.texte2),
                                ),
                              ],
                            ),
                          ),
                          Text(heure(points[rang].mesureeLe), style: Textes.donnee.copyWith(color: c.accent, fontSize: 20)),
                        ],
                      ),
                      Row(
                        children: [
                          IconButton.filled(
                            tooltip: (_lecture?.isActive ?? false) ? 'Mettre en pause' : 'Rejouer le trajet',
                            onPressed: points.length < 2 ? null : _lire,
                            icon: Icon((_lecture?.isActive ?? false) ? Icons.pause_rounded : Icons.play_arrow_rounded),
                          ),
                          Expanded(
                            child: Slider(
                              value: _curseur,
                              onChanged: points.length < 2 ? null : (v) => setState(() => _curseur = v),
                              activeColor: c.accent,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.couleur});

  final Color couleur;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: couleur,
      shape: BoxShape.circle,
      border: Border.all(color: context.c.surface, width: 3),
    ),
  );
}
