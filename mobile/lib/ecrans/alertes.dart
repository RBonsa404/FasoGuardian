import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api/client.dart';
import '../api/modeles.dart';
import '../etat.dart';
import '../libelles.dart';
import '../theme.dart';
import '../widgets/communs.dart';
import 'alerte.dart';
import 'signalement.dart';

/// Centre des alertes : en cours d'abord (les plus graves en tête), puis l'historique récent.
class CentreAlertes extends StatefulWidget {
  const CentreAlertes({super.key});

  @override
  State<CentreAlertes> createState() => _CentreAlertesState();
}

class _CentreAlertesState extends State<CentreAlertes> {
  List<Alerte>? _historique;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    unawaited(_charger());
  }

  Future<void> _charger() async {
    final etat = Portee.lire(context);
    try {
      final toutes = await etat.services.alertes(enCours: false);
      await etat.actualiser();
      if (mounted) {
        setState(() {
          _historique = toutes.where((a) => !a.enCours).take(30).toList();
          _erreur = null;
        });
      }
    } on ErreurApi catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final etat = Portee.de(context);
    final c = context.c;
    final enCours = parGravite(etat.alertesEnCours);
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _charger,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Text('Alertes', style: Textes.titreEcran.copyWith(color: c.texte)),
            const SizedBox(height: 16),
            if (_erreur != null) ...[Banniere(_erreur!, ton: TonBanniere.erreur), const SizedBox(height: 12)],
            const Surtitre('En cours'),
            const SizedBox(height: 8),
            if (enCours.isEmpty)
              Bloc(
                child: Row(
                  children: [
                    Icon(Icons.check_circle_outline_rounded, color: c.succes),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text('Aucune alerte en cours.', style: Textes.corps.copyWith(color: c.texte2)),
                    ),
                  ],
                ),
              )
            else
              for (final a in enCours) _LigneAlerte(alerte: a, prenom: etat.enfantParId(a.enfantId)?.prenom),
            const SizedBox(height: 24),
            const Surtitre('Historique'),
            const SizedBox(height: 8),
            if (_historique == null)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_historique!.isEmpty)
              Text('Aucune alerte passée.', style: Textes.corps.copyWith(color: c.texte3))
            else
              for (final a in _historique!) _LigneAlerte(alerte: a, prenom: etat.enfantParId(a.enfantId)?.prenom),
            const SizedBox(height: 24),
            if (etat.enfant != null)
              Bouton(
                'Signaler une disparition',
                icone: Icons.flag_outlined,
                variante: VarianteBouton.secondaire,
                onPressed: () => _signaler(context),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _signaler(BuildContext context) async {
    final etat = Portee.lire(context);
    Enfant? enfant = etat.enfant;
    if (etat.enfants.length > 1) {
      enfant = await showModalBottomSheet<Enfant>(
        context: context,
        builder: (feuille) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text('Pour quel enfant ?', style: Textes.h3.copyWith(color: context.c.texte)),
              ),
              for (final e in etat.enfants)
                ListTile(leading: Initiale(e.initiale, taille: 36), title: Text(e.prenom), onTap: () => Navigator.pop(feuille, e)),
            ],
          ),
        ),
      );
    }
    if (enfant != null && context.mounted) await demarrerSignalement(context, enfant);
  }
}

class _LigneAlerte extends StatelessWidget {
  const _LigneAlerte({required this.alerte, required this.prenom});

  final Alerte alerte;
  final String? prenom;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final a = alerte;
    final critique = a.enCours && a.critique;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Bloc(
        couleur: critique ? c.alerte : null,
        bord: critique ? c.alerte : null,
        padding: const EdgeInsets.all(14),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EcranAlerte(alerteId: a.id))),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: critique ? c.surAlerte.withValues(alpha: 0.12) : (a.enCours ? c.alerteDouce : c.surface2),
                borderRadius: BorderRadius.circular(Rayons.md),
              ),
              child: Icon(iconeAlerte(a.type), color: critique ? c.surAlerte : (a.enCours ? c.alerte : c.texte2)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titreCourt(a), style: Textes.corpsFort.copyWith(color: critique ? c.surAlerte : c.texte)),
                  Text(
                    [?prenom, libelleStatut(a.statut), '${jourLong(a.ouverteLe)} ${heure(a.ouverteLe)}'].join(' · '),
                    style: Textes.label.copyWith(color: critique ? c.surAlerte.withValues(alpha: 0.8) : c.texte2),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: critique ? c.surAlerte : c.texte3),
          ],
        ),
      ),
    );
  }
}
