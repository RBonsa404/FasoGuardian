import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../api/client.dart';
import '../api/modeles.dart';
import '../etat.dart';
import '../libelles.dart';
import '../theme.dart';
import '../web.dart';
import '../widgets/carte.dart';
import '../widgets/communs.dart';
import 'coque.dart';
import 'signalement.dart';

/// Une alerte : ce qui s'est passé, où, et les décisions à prendre (prendre en charge, appeler, signaler,
/// lever ou classer). En-tête plein ambre tant qu'une alerte critique est en cours.
class EcranAlerte extends StatefulWidget {
  const EcranAlerte({super.key, required this.alerteId});

  final String alerteId;

  @override
  State<EcranAlerte> createState() => _EcranAlerteState();
}

class _EcranAlerteState extends State<EcranAlerte> {
  Alerte? _alerte;
  String? _erreur;
  bool _enTraitement = false;
  Timer? _minuteur;

  @override
  void initState() {
    super.initState();
    unawaited(_charger());
    _minuteur = Timer.periodic(EtatApplication.rafraichissement, (_) => unawaited(_charger()));
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    super.dispose();
  }

  Future<void> _charger() async {
    try {
      final alerte = await Portee.lire(context).services.alerte(widget.alerteId);
      if (mounted) setState(() => _alerte = alerte);
    } on ErreurApi catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    }
  }

  Future<void> _agir(Future<Alerte> Function() action) async {
    setState(() => _enTraitement = true);
    final etat = Portee.lire(context);
    try {
      final alerte = await action();
      if (mounted) setState(() => _alerte = alerte);
      unawaited(etat.actualiser());
    } on ErreurApi catch (e) {
      if (mounted) afficherMessage(context, e.message);
    }
    if (mounted) setState(() => _enTraitement = false);
  }

  Future<void> _cloturer({required bool fausse}) async {
    final motif = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FeuilleMotif(fausse: fausse),
    );
    if (motif == null || !mounted) return;
    final services = Portee.lire(context).services;
    await _agir(() => fausse ? services.classerFausseAlerte(widget.alerteId, motif) : services.lever(widget.alerteId, motif));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final a = _alerte;
    if (a == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: _erreur != null ? Banniere(_erreur!, ton: TonBanniere.erreur) : Center(child: CircularProgressIndicator(color: c.accent)),
        ),
      );
    }
    final etat = Portee.de(context);
    final enfant = etat.enfantParId(a.enfantId);
    final prenom = enfant?.prenom ?? 'Votre enfant';
    final critique = a.enCours && a.critique;
    final services = etat.services;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: critique ? c.alerte : null,
        foregroundColor: critique ? c.surAlerte : null,
        title: Text(critique ? 'Alerte critique' : 'Alerte'),
      ),
      body: RefreshIndicator(
        onRefresh: _charger,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _EnTete(alerte: a, prenom: prenom, critique: critique),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (a.latitude != null && a.longitude != null) ...[
                    Text('Dernière position connue au déclenchement', style: Textes.labelFort.copyWith(color: c.texte2)),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(Rayons.lg),
                      child: SizedBox(
                        height: 200,
                        child: FlutterMap(
                          options: MapOptions(initialCenter: LatLng(a.latitude!, a.longitude!), initialZoom: 15.5),
                          children: [
                            const FondDeCarte(),
                            MarkerLayer(
                              markers: [
                                repereEnfant(context, LatLng(a.latitude!, a.longitude!), prenom[0].toUpperCase(), attenue: !a.enCours),
                              ],
                            ),
                            const Attribution(),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Text(explication(a), style: Textes.corps.copyWith(color: c.texte2)),
                  if (a.enCours) ...[
                    const SizedBox(height: 20),
                    if (a.statut == 'OUVERTE')
                      Bouton(
                        'J\'ai pris en charge',
                        variante: VarianteBouton.alerte,
                        chargement: _enTraitement,
                        onPressed: () => _agir(() => services.acquitter(a.id)),
                      )
                    else
                      Bouton('Lever l\'alerte', chargement: _enTraitement, onPressed: () => _cloturer(fausse: false)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Bouton(
                            'Appeler',
                            icone: Icons.call_outlined,
                            variante: VarianteBouton.secondaire,
                            onPressed: enfant == null ? null : () => afficherContacts(context, enfant),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Bouton(
                            'En direct',
                            icone: Icons.radar_rounded,
                            variante: VarianteBouton.secondaire,
                            onPressed: () {
                              if (enfant != null) etat.choisirEnfant(enfant);
                              Navigator.of(context).popUntil((route) => route.isFirst);
                              Coque.de(context).allerA(1);
                            },
                          ),
                        ),
                      ],
                    ),
                    if (a.statut == 'ACQUITTEE' || a.statut == 'ESCALADEE') ...[
                      const SizedBox(height: 10),
                      Bouton(
                        a.statut == 'ACQUITTEE' ? 'Signaler une disparition' : 'Dossier de signalement',
                        icone: Icons.flag_outlined,
                        variante: VarianteBouton.secondaire,
                        onPressed: () =>
                            Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EcranSignalement(alerteId: a.id))),
                      ),
                    ],
                    if (a.statut != 'ESCALADEE')
                      Bouton('C\'est une fausse alerte', variante: VarianteBouton.discret, onPressed: () => _cloturer(fausse: true)),
                  ],
                  const SizedBox(height: 24),
                  Text('Journal de l\'alerte', style: Textes.h3.copyWith(color: c.texte)),
                  const SizedBox(height: 8),
                  for (final ligne in a.actions)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 52,
                            child: Text(heure(ligne.effectueeLe), style: Textes.label.copyWith(color: c.texte3)),
                          ),
                          Expanded(
                            child: Text(libelleAction(ligne), style: Textes.label.copyWith(color: c.texte)),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 6),
                  Text('Entrées scellées : aucune ne peut être modifiée ni supprimée.', style: Textes.legende.copyWith(color: c.texte3)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EnTete extends StatelessWidget {
  const _EnTete({required this.alerte, required this.prenom, required this.critique});

  final Alerte alerte;
  final String prenom;
  final bool critique;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final texte = critique ? c.surAlerte : c.texte;
    return Container(
      color: critique ? c.alerte : null,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Ondes(
                couleur: c.surAlerte,
                taille: 52,
                actives: critique,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: critique ? c.surAlerte.withValues(alpha: 0.12) : (alerte.enCours ? c.alerteDouce : c.surface2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(iconeAlerte(alerte.type), color: critique ? c.surAlerte : (alerte.enCours ? c.alerte : c.texte2), size: 28),
                ),
              ),
              const Spacer(),
              if (!critique) Pastille(libelleStatut(alerte.statut), couleur: alerte.enCours ? c.alerte : c.texte2),
            ],
          ),
          const SizedBox(height: 14),
          Text(titreComplet(alerte, prenom), style: Textes.titreEcran.copyWith(color: texte)),
          const SizedBox(height: 6),
          Text(
            '${heure(alerte.ouverteLe)} · ${ilYA(alerte.ouverteLe)}${alerte.enCours ? ' · ${libelleStatut(alerte.statut)}' : ''}',
            style: Textes.corps.copyWith(color: critique ? c.surAlerte.withValues(alpha: 0.8) : c.texte2),
          ),
        ],
      ),
    );
  }
}

class _FeuilleMotif extends StatefulWidget {
  const _FeuilleMotif({required this.fausse});

  final bool fausse;

  @override
  State<_FeuilleMotif> createState() => _FeuilleMotifState();
}

class _FeuilleMotifState extends State<_FeuilleMotif> {
  String? _motif;
  final _precision = TextEditingController();
  String? _erreur;

  @override
  void dispose() {
    _precision.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final motifs = widget.fausse ? motifsFausseAlerte : motifsLevee;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.fausse ? 'Classer en fausse alerte' : 'Lever l\'alerte', style: Textes.h2.copyWith(color: c.texte)),
          const SizedBox(height: 14),
          RadioGroup<String>(
            groupValue: _motif,
            onChanged: (m) => setState(() {
              _motif = m;
              _erreur = null;
            }),
            child: Column(
              children: [
                for (final m in motifs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Bloc(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      bord: _motif == m ? c.accent : c.traitFort,
                      couleur: _motif == m ? c.accentDoux : null,
                      onTap: () => setState(() {
                        _motif = m;
                        _erreur = null;
                      }),
                      child: Row(
                        children: [
                          Radio<String>(value: m),
                          Expanded(
                            child: Text(m, style: Textes.corps.copyWith(color: c.texte)),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: _precision,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Précision (facultatif)'),
          ),
          if (_erreur != null) ...[Banniere(_erreur!, ton: TonBanniere.erreur), const SizedBox(height: 12)],
          Text('Le motif est inscrit au journal et ne pourra plus être modifié.', style: Textes.label.copyWith(color: c.texte3)),
          const SizedBox(height: 14),
          Bouton(
            'Confirmer',
            onPressed: () {
              final precision = _precision.text.trim();
              if (_motif == null && precision.isEmpty) {
                setState(() => _erreur = 'Choisissez un motif ou décrivez ce qui s\'est passé.');
                return;
              }
              final motif = [_motif, precision].whereType<String>().where((t) => t.isNotEmpty).join(' · ');
              Navigator.pop(context, motif.length > 200 ? motif.substring(0, 200) : motif);
            },
          ),
        ],
      ),
    );
  }
}

/// Contacts d'urgence de l'enfant, chacun appelable d'un appui.
Future<void> afficherContacts(BuildContext context, Enfant enfant) async {
  final c = context.c;
  final etat = Portee.lire(context);
  await showModalBottomSheet<void>(
    context: context,
    builder: (feuille) => FutureBuilder<List<Contact>>(
      future: etat.services.contacts(enfant.id),
      builder: (context, resultat) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Appeler un proche', style: Textes.h2.copyWith(color: c.texte)),
              const SizedBox(height: 12),
              if (resultat.hasError)
                Banniere(resultat.error.toString(), ton: TonBanniere.erreur)
              else if (!resultat.hasData)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (resultat.data!.isEmpty)
                const Banniere('Aucun contact d\'urgence. Ajoutez-en depuis l\'espace parent web.')
              else
                for (final contact in resultat.data!)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(contact.nom, style: Textes.corpsFort.copyWith(color: c.texte)),
                    subtitle: Text('${contact.lien} · ${contact.telephone}', style: Textes.label.copyWith(color: c.texte2)),
                    trailing: IconButton.filled(
                      style: IconButton.styleFrom(backgroundColor: c.succes, foregroundColor: c.fond),
                      tooltip: 'Appeler ${contact.nom}',
                      icon: const Icon(Icons.call_rounded),
                      onPressed: () => appeler(context, contact.telephone),
                    ),
                  ),
              const SizedBox(height: 8),
              Text(
                'Police secours 17 · Sapeurs-pompiers 18',
                style: Textes.label.copyWith(color: c.texte3),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
