import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../api/client.dart';
import '../theme.dart';

enum VarianteBouton { primaire, alerte, secondaire, discret }

/// Bouton du design system : 52 px de haut (cible tactile confortable), indicateur de chargement intégré.
class Bouton extends StatelessWidget {
  const Bouton(
    this.libelle, {
    super.key,
    required this.onPressed,
    this.variante = VarianteBouton.primaire,
    this.chargement = false,
    this.icone,
  });

  final String libelle;
  final VoidCallback? onPressed;
  final VarianteBouton variante;
  final bool chargement;
  final IconData? icone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (fond, texte, bord) = switch (variante) {
      VarianteBouton.primaire => (c.primaire, Colors.white, Colors.transparent),
      VarianteBouton.alerte => (c.alerte, c.surAlerte, Colors.transparent),
      VarianteBouton.secondaire => (c.surface, c.texte, c.traitFort),
      VarianteBouton.discret => (Colors.transparent, c.accent, Colors.transparent),
    };
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: FilledButton(
        onPressed: chargement ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: fond,
          foregroundColor: texte,
          disabledBackgroundColor: fond.withValues(alpha: variante == VarianteBouton.discret ? 0 : 0.6),
          disabledForegroundColor: texte.withValues(alpha: 0.7),
          side: BorderSide(color: bord),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Rayons.md)),
          textStyle: Textes.corpsFort,
        ),
        child: chargement
            ? SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: texte))
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icone != null) ...[Icon(icone, size: 20), const SizedBox(width: 8)],
                  Flexible(child: Text(libelle, overflow: TextOverflow.ellipsis)),
                ],
              ),
      ),
    );
  }
}

/// Bloc de contenu : surface, bord fin, coins arrondis.
class Bloc extends StatelessWidget {
  const Bloc({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.couleur, this.bord});

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? couleur, bord;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: couleur ?? c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Rayons.lg),
        side: BorderSide(color: bord ?? c.trait),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

enum TonBanniere { erreur, info, attention, succes }

class Banniere extends StatelessWidget {
  const Banniere(this.texte, {super.key, this.ton = TonBanniere.info});

  final String texte;
  final TonBanniere ton;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (couleur, icone) = switch (ton) {
      TonBanniere.erreur => (c.danger, Icons.error_outline_rounded),
      TonBanniere.info => (c.accent, Icons.info_outline_rounded),
      TonBanniere.attention => (c.attention, Icons.schedule_rounded),
      TonBanniere.succes => (c.succes, Icons.check_circle_outline_rounded),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: couleur.withValues(alpha: c.sombre ? 0.12 : 0.08),
        borderRadius: BorderRadius.circular(Rayons.md),
        border: Border.all(color: couleur.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, color: couleur, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(texte, style: Textes.label.copyWith(color: c.texte)),
          ),
        ],
      ),
    );
  }
}

/// Petite étiquette arrondie (« Précise ± 8 m », « En attente »).
class Pastille extends StatelessWidget {
  const Pastille(this.texte, {super.key, required this.couleur, this.fond});

  final String texte;
  final Color couleur;
  final Color? fond;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: fond ?? couleur.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(999)),
    child: Text(texte, style: Textes.labelFort.copyWith(color: couleur)),
  );
}

/// Pastille ronde à l'initiale de l'enfant, cerclée d'accent (comme le repère de la carte).
class Initiale extends StatelessWidget {
  const Initiale(this.lettre, {super.key, this.taille = 40});

  final String lettre;
  final double taille;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      width: taille,
      height: taille,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.surface2,
        shape: BoxShape.circle,
        border: Border.all(color: c.accent, width: taille / 14),
      ),
      child: Text(
        lettre,
        style: Textes.h3.copyWith(color: c.texte, fontSize: taille * 0.42),
      ),
    );
  }
}

/// Titre de section en petites capitales accent.
class Surtitre extends StatelessWidget {
  const Surtitre(this.texte, {super.key});

  final String texte;

  @override
  Widget build(BuildContext context) => Text(texte.toUpperCase(), style: Textes.surtitre.copyWith(color: context.c.accent));
}

void afficherMessage(BuildContext context, String texte) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texte)));
}

/// Demande le code SMS qui confirme une action sensible, puis le fait saisir ; renvoie le code, ou null si
/// le parent renonce. [verifier] envoie l'action au serveur avec le code et lève une [ErreurApi] s'il est refusé.
Future<T?> confirmerParSms<T>(
  BuildContext context, {
  required String action,
  required Future<void> Function(String action) envoyerCode,
  required Future<T> Function(String code) verifier,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _FeuilleCodeSms<T>(action: action, envoyerCode: envoyerCode, verifier: verifier),
  );
}

class _FeuilleCodeSms<T> extends StatefulWidget {
  const _FeuilleCodeSms({required this.action, required this.envoyerCode, required this.verifier});

  final String action;
  final Future<void> Function(String action) envoyerCode;
  final Future<T> Function(String code) verifier;

  @override
  State<_FeuilleCodeSms<T>> createState() => _FeuilleCodeSmsState<T>();
}

class _FeuilleCodeSmsState<T> extends State<_FeuilleCodeSms<T>> {
  final _code = TextEditingController();
  String? _erreur;
  bool _enCours = false;
  int _attente = 0;
  Timer? _minuteur;

  @override
  void initState() {
    super.initState();
    unawaited(_envoyer());
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    setState(() => _attente = 60);
    _minuteur?.cancel();
    _minuteur = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _attente = (_attente - 1).clamp(0, 60));
      if (_attente == 0) t.cancel();
    });
    try {
      await widget.envoyerCode(widget.action);
    } on ErreurApi catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    }
  }

  Future<void> _valider() async {
    if (_code.text.length != 6) {
      setState(() => _erreur = 'Saisissez les 6 chiffres reçus par SMS.');
      return;
    }
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      final resultat = await widget.verifier(_code.text);
      if (mounted) Navigator.of(context).pop(resultat);
    } on ErreurApi catch (e) {
      if (mounted) {
        setState(() {
          _enCours = false;
          _erreur = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Confirmez avec le code SMS', style: Textes.h2.copyWith(color: c.texte)),
          const SizedBox(height: 8),
          Text('Un code à 6 chiffres vient d\'être envoyé à votre numéro.', style: Textes.corps.copyWith(color: c.texte2)),
          const SizedBox(height: 20),
          TextField(
            controller: _code,
            autofocus: true,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            textAlign: TextAlign.center,
            style: Textes.donnee.copyWith(color: c.texte, letterSpacing: 12),
            decoration: const InputDecoration(labelText: 'Code à 6 chiffres'),
            onSubmitted: (_) => _valider(),
          ),
          if (_erreur != null) ...[const SizedBox(height: 12), Banniere(_erreur!, ton: TonBanniere.erreur)],
          const SizedBox(height: 16),
          Bouton('Confirmer', onPressed: _valider, chargement: _enCours),
          const SizedBox(height: 4),
          Bouton(
            _attente > 0 ? 'Renvoyer le code dans $_attente s' : 'Renvoyer le code',
            onPressed: _attente > 0 ? null : _envoyer,
            variante: VarianteBouton.discret,
          ),
        ],
      ),
    );
  }
}

/// Ondes qui partent d'un élément (icône d'alerte critique) : deux anneaux qui s'agrandissent en s'effaçant.
class Ondes extends StatefulWidget {
  const Ondes({super.key, required this.couleur, required this.taille, required this.child, this.actives = true});

  final Color couleur;
  final double taille;
  final Widget child;
  final bool actives;

  @override
  State<Ondes> createState() => _OndesState();
}

class _OndesState extends State<Ondes> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void initState() {
    super.initState();
    if (widget.actives) _anim.repeat();
  }

  @override
  void didUpdateWidget(Ondes ancien) {
    super.didUpdateWidget(ancien);
    if (widget.actives && !_anim.isAnimating) {
      _anim.repeat();
    } else if (!widget.actives) {
      _anim.stop();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.actives) return widget.child;
    final t = widget.taille;
    return SizedBox.square(
      dimension: t,
      child: AnimatedBuilder(
        animation: _anim,
        builder: (context, enfant) => Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            for (final decalage in [0.0, 0.5])
              Builder(
                builder: (context) {
                  final p = (_anim.value + decalage) % 1;
                  final d = t * (1 + 0.6 * Curves.easeOut.transform(p));
                  return Positioned(
                    left: (t - d) / 2,
                    top: (t - d) / 2,
                    child: IgnorePointer(
                      child: Container(
                        width: d,
                        height: d,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: widget.couleur.withValues(alpha: 0.7 * (1 - p)), width: 2),
                        ),
                      ),
                    ),
                  );
                },
              ),
            enfant!,
          ],
        ),
        child: widget.child,
      ),
    );
  }
}
