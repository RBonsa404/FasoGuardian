import 'dart:async';

import 'package:flutter/services.dart';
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
import 'alerte.dart';
import 'coque.dart';
import 'signalement.dart';

/// Accueil : où est l'enfant, l'état de son bracelet, ses alertes et les quatre gestes utiles.
class Accueil extends StatefulWidget {
  const Accueil({super.key});

  @override
  State<Accueil> createState() => _AccueilState();
}

class _AccueilState extends State<Accueil> {
  var _carte = MapController();
  String? _enfantDeLaCarte;
  List<Zone> _zones = const [];
  String? _enfantDesZones;
  bool _localisation = false;
  DateTime? _positionCentree;

  /// Nouvelle position : la carte glisse vers l'enfant (même carte, pas de rechargement des tuiles).
  void _suivre(Position? position) {
    if (position == null || position.mesureeLe == _positionCentree) return;
    _positionCentree = position.mesureeLe;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        _carte.move(LatLng(position.latitude, position.longitude), _carte.camera.zoom < 13 ? 15.5 : _carte.camera.zoom);
      } on Object {
        // Carte pas encore prête : elle s'ouvrira directement sur la position.
      }
    });
  }

  Future<void> _chargerZones(String enfantId) async {
    _enfantDesZones = enfantId;
    try {
      final zones = await Portee.lire(context).services.zones(enfantId);
      if (mounted) setState(() => _zones = zones);
    } on ErreurApi {
      // Sans zones, l'accueil montre seulement la position.
    }
  }

  Future<void> _localiser(Enfant enfant) async {
    setState(() => _localisation = true);
    final etat = Portee.lire(context);
    try {
      await etat.services.localiser(enfant.id);
      if (mounted) afficherMessage(context, 'Demande envoyée au bracelet. La position arrive dans un instant.');
      await Future<void>.delayed(const Duration(seconds: 8));
      await etat.actualiser();
    } on ErreurApi catch (e) {
      if (mounted) afficherMessage(context, e.message);
    }
    if (mounted) setState(() => _localisation = false);
  }

  @override
  Widget build(BuildContext context) {
    final etat = Portee.de(context);
    final enfant = etat.enfant;
    if (etat.chargement) return const Center(child: CircularProgressIndicator());
    if (enfant == null) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: etat.erreur != null ? Banniere(etat.erreur!.message, ton: TonBanniere.erreur) : const _SansEnfant(),
        ),
      );
    }
    if (_enfantDesZones != enfant.id) unawaited(_chargerZones(enfant.id));
    final position = etat.situation?.position;
    if (_enfantDeLaCarte != enfant.id) {
      // Autre enfant : une carte neuve, ouverte directement sur lui.
      _enfantDeLaCarte = enfant.id;
      _carte = MapController();
      _positionCentree = null;
    }
    _suivre(position);
    final alertes = parGravite(etat.alertesDeLEnfant);

    return RefreshIndicator(
      onRefresh: etat.actualiser,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.42,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: FlutterMap(
                      key: ValueKey(enfant.id),
                      mapController: _carte,
                      options: MapOptions(
                        initialCenter: position == null ? ouagadougou : LatLng(position.latitude, position.longitude),
                        initialZoom: position == null ? 12 : 15.5,
                        interactionOptions: const InteractionOptions(flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag),
                      ),
                      children: [
                        const FondDeCarte(),
                        CircleLayer(circles: cerclesZones(context, _zones)),
                        PolygonLayer(polygons: polygonesZones(context, _zones)),
                        if (position != null) CircleLayer(circles: [cercleIncertitude(context, position)]),
                        if (position != null)
                          MarkerLayer(
                            markers: [
                              repereEnfant(
                                context,
                                LatLng(position.latitude, position.longitude),
                                enfant.initiale,
                                attenue: DateTime.now().difference(position.mesureeLe).inMinutes > 30,
                              ),
                            ],
                          ),
                        const Attribution(),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    top: MediaQuery.paddingOf(context).top + 12,
                    child: _BarreHaut(enfant: enfant),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            sliver: SliverList.list(
              children: [
                _CarteEtat(enfant: enfant, situation: etat.situation, zones: _zones),
                if (alertes.isNotEmpty) ...[const SizedBox(height: 12), _BandeauAlertes(alertes: alertes, prenom: enfant.prenom)],
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Action(
                      icone: Icons.my_location_rounded,
                      libelle: 'Localiser\nmaintenant',
                      chargement: _localisation,
                      onTap: () => _localiser(enfant),
                    ),
                    _Action(icone: Icons.radar_rounded, libelle: 'Suivre\nen direct', onTap: () => Coque.de(context).allerA(1)),
                    _Action(icone: Icons.call_outlined, libelle: 'Appeler\nun proche', onTap: () => afficherContacts(context, enfant)),
                    _Action(icone: Icons.flag_outlined, libelle: 'Signaler', onTap: () => demarrerSignalement(context, enfant)),
                  ],
                ),
                if (etat.erreur != null) ...[const SizedBox(height: 16), Banniere(etat.erreur!.message, ton: TonBanniere.erreur)],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BarreHaut extends StatelessWidget {
  const _BarreHaut({required this.enfant});

  final Enfant enfant;

  @override
  Widget build(BuildContext context) {
    final etat = Portee.de(context);
    final c = context.c;
    final plusieurs = etat.enfants.length > 1;
    return Row(
      children: [
        Material(
          color: c.surface.withValues(alpha: 0.94),
          shape: const StadiumBorder(),
          elevation: 4,
          shadowColor: Colors.black54,
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: plusieurs ? () => _choisirEnfant(context) : null,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Initiale(enfant.initiale, taille: 36),
                  const SizedBox(width: 10),
                  Text(enfant.prenom, style: Textes.h3.copyWith(color: c.texte)),
                  if (plusieurs) ...[const SizedBox(width: 4), Icon(Icons.expand_more_rounded, color: c.texte2)],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _choisirEnfant(BuildContext context) {
    final etat = Portee.lire(context);
    showModalBottomSheet<void>(
      context: context,
      builder: (feuille) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final e in etat.enfants)
              ListTile(
                leading: Initiale(e.initiale, taille: 36),
                title: Text(e.prenom, style: Textes.corpsFort),
                subtitle: Text('${e.age} ans', style: Textes.label),
                trailing: e.id == etat.enfant?.id ? Icon(Icons.check_rounded, color: context.c.accent) : null,
                onTap: () {
                  etat.choisirEnfant(e);
                  Navigator.pop(feuille);
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Où en est l'enfant : zone, fraîcheur et précision de la position, batterie, réseau.
class _CarteEtat extends StatelessWidget {
  const _CarteEtat({required this.enfant, required this.situation, required this.zones});

  final Enfant enfant;
  final Situation? situation;
  final List<Zone> zones;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final position = situation?.position;
    final etatBracelet = situation?.etat;
    final dedans = zones.where((z) => z.enfantDedans == true).firstOrNull;
    final sortie = zones.where((z) => z.sortieEnCours).firstOrNull;
    final (titre, sousTitre, couleurSous) = switch ((situation, position)) {
      (null, _) => ('Aucun bracelet associé', 'Associez un bracelet depuis l\'espace parent web.', c.texte2),
      (_, null) => ('En attente du bracelet', 'Le bracelet n\'a encore envoyé aucune position.', c.texte2),
      _ when sortie != null => ('Hors de « ${sortie.nom} »', 'Sortie de Safe Zone en cours', c.danger),
      _ when dedans != null => ('Dans « ${dedans.nom} »', 'Dans la Safe Zone', c.succes),
      _ => ('Dernière position', enfant.quartier != null ? 'Quartier ${enfant.quartier}' : 'Hors des Safe Zones surveillées', c.texte2),
    };
    return Bloc(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(titre, style: Textes.h2.copyWith(color: c.texte)),
              ),
              if (position != null)
                Pastille(
                  position.precisionM <= 30 ? 'Précise ± ${position.precisionM.round()} m' : 'Approx. ± ${position.precisionM.round()} m',
                  couleur: position.precisionM <= 30 ? c.succes : c.attention,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (sortie != null) ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: c.danger, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(sousTitre, style: Textes.corps.copyWith(color: couleurSous)),
              ),
            ],
          ),
          if (situation != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                _Mesure(
                  libelle: 'Position',
                  valeur: position == null ? '—' : ilYA(position.mesureeLe),
                  detail: position == null ? null : heure(position.mesureeLe),
                ),
                const SizedBox(width: 8),
                _Mesure(
                  libelle: 'Batterie',
                  valeur: etatBracelet?.batterie == null ? '—' : '${etatBracelet!.batterie} %',
                  alerte: (etatBracelet?.batterie ?? 100) <= 15,
                ),
                const SizedBox(width: 8),
                _Mesure(libelle: 'Réseau', valeur: etatBracelet?.reseau ?? '—', detail: etatBracelet?.operateur),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Mesure extends StatelessWidget {
  const _Mesure({required this.libelle, required this.valeur, this.detail, this.alerte = false});

  final String libelle, valeur;
  final String? detail;
  final bool alerte;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(Rayons.md)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(libelle, style: Textes.legende.copyWith(color: c.texte2)),
            const SizedBox(height: 4),
            Text(
              valeur,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Textes.corpsFort.copyWith(color: alerte ? c.alerte : c.texte, fontSize: 16),
            ),
            if (detail != null)
              Text(
                detail!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Textes.legende.copyWith(color: c.texte3),
              ),
          ],
        ),
      ),
    );
  }
}

/// Bandeau ambre : il ouvre l'alerte la plus grave (ou la liste s'il y en a plusieurs).
class _BandeauAlertes extends StatelessWidget {
  const _BandeauAlertes({required this.alertes, required this.prenom});

  final List<Alerte> alertes;
  final String prenom;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final premiere = alertes.first;
    return Material(
      color: c.alerte,
      borderRadius: BorderRadius.circular(Rayons.xl),
      child: InkWell(
        borderRadius: BorderRadius.circular(Rayons.xl),
        onTap: () => alertes.length == 1
            ? Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EcranAlerte(alerteId: premiere.id)))
            : Coque.de(context).allerA(2),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(
            children: [
              Ondes(
                couleur: c.surAlerte,
                taille: 24,
                actives: alertes.any((a) => a.critique),
                child: Icon(iconeAlerte(premiere.type), color: c.surAlerte),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  alertes.length == 1 ? titreComplet(premiere, prenom) : '${alertes.length} alertes en cours',
                  style: Textes.corpsFort.copyWith(color: c.surAlerte),
                ),
              ),
              Text('Voir', style: Textes.corpsFort.copyWith(color: c.surAlerte)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icone, required this.libelle, required this.onTap, this.chargement = false});

  final IconData icone;
  final String libelle;
  final VoidCallback onTap;
  final bool chargement;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(Rayons.lg),
        onTap: chargement
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap();
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(Rayons.lg),
                  border: Border.all(color: c.trait),
                ),
                child: chargement
                    ? SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: c.accent))
                    : Icon(icone, color: c.texte, size: 26),
              ),
              const SizedBox(height: 8),
              Text(
                libelle,
                textAlign: TextAlign.center,
                style: Textes.label.copyWith(color: c.texte2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SansEnfant extends StatelessWidget {
  const _SansEnfant();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.child_care_rounded, size: 56, color: c.texte3),
        const SizedBox(height: 16),
        Text(
          'Aucun enfant pour l\'instant',
          style: Textes.h2.copyWith(color: c.texte),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          'La fiche de votre enfant est créée quand votre identité est vérifiée. Suivez l\'avancement depuis l\'espace parent web.',
          style: Textes.corps.copyWith(color: c.texte2),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
