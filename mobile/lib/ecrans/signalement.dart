import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../api/client.dart';
import '../api/modeles.dart';
import '../etat.dart';
import '../libelles.dart';
import '../theme.dart';
import '../widgets/communs.dart';

String _de(String prenom) => RegExp(r'^[aeiouyhâàéèêëîïôöûüAEIOUYH]', caseSensitive: false).hasMatch(prenom) ? "d'$prenom" : 'de $prenom';

/// Depuis l'accueil ou les alertes : confirme, ouvre un signalement pour l'enfant, puis prépare le dossier.
Future<void> demarrerSignalement(BuildContext context, Enfant enfant) async {
  final c = context.c;
  final confirme = await showDialog<bool>(
    context: context,
    builder: (dialogue) => AlertDialog(
      backgroundColor: c.surface,
      title: Text('Signaler une disparition', style: Textes.h2.copyWith(color: c.texte)),
      content: Text(
        'Vous allez préparer le dossier ${_de(enfant.prenom)} pour les forces de sécurité : sa fiche, sa dernière position et son trajet des deux dernières heures.',
        style: Textes.corps.copyWith(color: c.texte2),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogue, false), child: const Text('Annuler')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: c.alerte, foregroundColor: c.surAlerte),
          onPressed: () => Navigator.pop(dialogue, true),
          child: Text('Signaler pour ${enfant.prenom}'),
        ),
      ],
    ),
  );
  if (confirme != true || !context.mounted) return;
  final etat = Portee.lire(context);
  try {
    final alerte = await etat.services.signaler(enfant.id);
    unawaited(etat.actualiser());
    if (context.mounted) {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EcranSignalement(alerteId: alerte.id)));
    }
  } on ErreurApi catch (e) {
    if (context.mounted) afficherMessage(context, e.message);
  }
}

/// Dossier de signalement : aperçu de ce qui sera remis, confirmation par code SMS, puis le dossier PDF
/// et le suivi (accusé de réception des forces de sécurité).
class EcranSignalement extends StatefulWidget {
  const EcranSignalement({super.key, required this.alerteId});

  final String alerteId;

  @override
  State<EcranSignalement> createState() => _EcranSignalementState();
}

class _EcranSignalementState extends State<EcranSignalement> {
  Alerte? _alerte;
  Signalement? _signalement;
  ApercuSignalement? _apercu;
  String? _erreur;
  bool _telechargement = false;
  Timer? _minuteur;

  @override
  void initState() {
    super.initState();
    unawaited(_charger());
    // L'accusé de réception des forces de sécurité arrive sans que le parent ait à recharger.
    _minuteur = Timer.periodic(EtatApplication.rafraichissement, (_) => unawaited(_charger()));
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    super.dispose();
  }

  Future<void> _charger() async {
    final services = Portee.lire(context).services;
    try {
      final alerte = await services.alerte(widget.alerteId);
      final signalement = await services.signalement(widget.alerteId);
      final apercu = signalement == null && alerte.statut == 'ACQUITTEE' ? await services.apercuSignalement(widget.alerteId) : null;
      if (!mounted) return;
      setState(() {
        _alerte = alerte;
        _signalement = signalement;
        _apercu = apercu ?? _apercu;
        _erreur = null;
      });
    } on ErreurApi catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    }
  }

  Future<void> _confirmer() async {
    final etat = Portee.lire(context);
    final signalement = await confirmerParSms<Signalement>(
      context,
      action: 'ESCALADER_FORCES_SECURITE',
      envoyerCode: etat.services.demanderCode,
      verifier: (code) => etat.services.escalader(widget.alerteId, code),
    );
    if (signalement != null && mounted) {
      setState(() => _signalement = signalement);
      unawaited(etat.actualiser());
      unawaited(_charger());
    }
  }

  Future<void> _prendreEnCharge() async {
    try {
      await Portee.lire(context).services.acquitter(widget.alerteId);
      await _charger();
    } on ErreurApi catch (e) {
      if (mounted) afficherMessage(context, e.message);
    }
  }

  /// Le PDF est enregistré dans l'application, puis proposé au partage : l'ouvrir, l'imprimer, l'envoyer.
  Future<void> _telecharger(Signalement s) async {
    setState(() => _telechargement = true);
    try {
      final octets = await Portee.lire(context).services.dossierSignalement(widget.alerteId);
      final dossier = await getApplicationDocumentsDirectory();
      final fichier = File('${dossier.path}/${s.reference}.pdf');
      await fichier.writeAsBytes(octets, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(fichier.path, mimeType: 'application/pdf')],
          title: 'Dossier ${s.reference}',
        ),
      );
    } on ErreurApi catch (e) {
      if (mounted) afficherMessage(context, e.message);
    }
    if (mounted) setState(() => _telechargement = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = _signalement;
    final a = _apercu;
    final alerte = _alerte;
    return Scaffold(
      appBar: AppBar(title: const Text('Signaler une disparition')),
      body: RefreshIndicator(
        onRefresh: _charger,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            if (s != null)
              ..._dossier(context, s, alerte)
            else if (a != null)
              ..._apercuDossier(context, a)
            else if (_erreur != null)
              Banniere(_erreur!, ton: TonBanniere.erreur)
            else if (alerte?.statut == 'OUVERTE') ...[
              const Banniere('Prenez d\'abord l\'alerte en charge : seule une alerte prise en charge peut être signalée aux autorités.'),
              const SizedBox(height: 16),
              Bouton('J\'ai pris en charge', variante: VarianteBouton.alerte, onPressed: _prendreEnCharge),
            ] else if (alerte != null)
              const Banniere('Cette alerte est close et n\'a pas donné lieu à un dossier de signalement.')
            else
              Padding(
                padding: const EdgeInsets.only(top: 80),
                child: Center(child: CircularProgressIndicator(color: c.accent)),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _apercuDossier(BuildContext context, ApercuSignalement a) {
    final c = context.c;
    final p = a.dernierePosition;
    return [
      Text(
        a.conventionActive
            ? 'Transmettre le dossier ${_de(a.prenom)} aux forces de sécurité'
            : 'Préparer le dossier ${_de(a.prenom)} pour les autorités',
        style: Textes.titreEcran.copyWith(color: c.texte),
      ),
      const SizedBox(height: 10),
      Text(
        a.conventionActive
            ? 'Le point de contact des forces de sécurité recevra ces informations. Un faux signalement est puni par la loi.'
            : 'Aucun commissariat n\'est encore relié à FasoGuardian : vous remettrez vous-même ce dossier PDF aux autorités. Un faux signalement est puni par la loi.',
        style: Textes.corps.copyWith(color: c.texte2),
      ),
      const SizedBox(height: 20),
      Bloc(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Initiale(a.prenom.isEmpty ? '?' : a.prenom[0].toUpperCase(), taille: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${a.prenom} ${a.nom}', style: Textes.h3.copyWith(color: c.texte)),
                      if (a.quartier != null || a.ecole != null)
                        Text([a.quartier, a.ecole].whereType<String>().join(' · '), style: Textes.label.copyWith(color: c.texte2)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(),
            _Ligne('Infos médicales', a.informationsMedicales.isEmpty ? 'Aucune marquée critique' : a.informationsMedicales.join(' · ')),
            _Ligne(
              'Trajet récent',
              '2 h · ${switch (a.positionsDuTrajet) {
                0 => 'aucune position',
                1 => '1 position',
                final n => '$n positions',
              }}',
            ),
            _Ligne('Dernière position', p == null ? 'Aucune depuis deux heures' : '${heure(p.mesureeLe)} · ± ${p.precisionM.round()} m'),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_outline_rounded, size: 16, color: c.texte3),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              a.conventionActive
                  ? 'Confirmation par code SMS. Le dossier reste consultable par les forces de sécurité pendant 30 jours.'
                  : 'Confirmation par code SMS. Le dossier reste téléchargeable pendant 30 jours.',
              style: Textes.label.copyWith(color: c.texte3),
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
      Bouton('Confirmer par code SMS', onPressed: _confirmer),
    ];
  }

  List<Widget> _dossier(BuildContext context, Signalement s, Alerte? alerte) {
    final c = context.c;
    final etapes = <(String, String?, DateTime, bool)>[
      for (final action in alerte?.actions ?? const <ActionAlerte>[])
        if (action.type == 'OUVERTURE' || action.type == 'ACQUITTEMENT' || action.type == 'ESCALADE')
          (libelleAction(action), null, action.effectueeLe, false),
      if (s.accuseLe != null)
        ('Accusé de réception des forces de sécurité', 'Les forces de sécurité ont reçu le dossier.', s.accuseLe!, true),
    ];
    return [
      Align(
        alignment: Alignment.centerLeft,
        child: s.accuseLe != null
            ? Pastille('Accusé de réception reçu', couleur: c.succes)
            : Pastille(s.canal == 'REMISE_PAR_LE_PARENT' ? 'Dossier prêt' : 'Dossier transmis', couleur: c.accent),
      ),
      const SizedBox(height: 12),
      Text('Dossier ${s.reference}', style: Textes.titreEcran.copyWith(color: c.texte)),
      const SizedBox(height: 10),
      Text(
        s.canal == 'REMISE_PAR_LE_PARENT'
            ? 'Remettez ce dossier au commissariat ou à la brigade de gendarmerie la plus proche. Il réunit ce qu\'il faut pour reconnaître votre enfant et retracer son trajet récent.'
            : 'Le dossier a été transmis au point de contact des forces de sécurité.',
        style: Textes.corps.copyWith(color: c.texte2),
      ),
      const SizedBox(height: 16),
      Bloc(
        child: Column(
          children: [
            _Ligne('Établi le', '${dateCourte(s.creeLe)} ${s.creeLe.year} à ${heure(s.creeLe)}'),
            if (s.disponibleJusquAu != null)
              _Ligne('Téléchargeable jusqu\'au', '${dateCourte(s.disponibleJusquAu!)} ${s.disponibleJusquAu!.year}'),
          ],
        ),
      ),
      if (etapes.isNotEmpty) ...[
        const SizedBox(height: 20),
        Text('Suivi de l\'alerte', style: Textes.h3.copyWith(color: c.texte)),
        const SizedBox(height: 10),
        for (final (rang, (titre, detail, le, accuse)) in etapes.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: accuse ? c.succes : c.accent, shape: BoxShape.circle),
                  child: Text('${rang + 1}', style: Textes.labelFort.copyWith(color: c.fond)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titre, style: Textes.corpsFort.copyWith(color: c.texte)),
                      if (detail != null) Text(detail, style: Textes.label.copyWith(color: c.texte2)),
                    ],
                  ),
                ),
                Text(heure(le), style: Textes.label.copyWith(color: c.texte3)),
              ],
            ),
          ),
      ],
      const SizedBox(height: 12),
      if (s.dossierDisponible)
        Bouton('Télécharger le PDF', icone: Icons.picture_as_pdf_outlined, chargement: _telechargement, onPressed: () => _telecharger(s))
      else
        const Banniere('Le dossier a été effacé au bout de 30 jours. Sa référence reste dans le journal de l\'alerte.'),
      const SizedBox(height: 12),
      Text(
        'La génération du dossier et chaque téléchargement sont inscrits au journal. Levez l\'alerte dès que votre enfant est retrouvé.',
        style: Textes.label.copyWith(color: c.texte3),
      ),
    ];
  }
}

class _Ligne extends StatelessWidget {
  const _Ligne(this.libelle, this.valeur);

  final String libelle, valeur;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(libelle, style: Textes.label.copyWith(color: c.texte2)),
          ),
          Expanded(
            child: Text(valeur, style: Textes.corpsFort.copyWith(color: c.texte)),
          ),
        ],
      ),
    );
  }
}
