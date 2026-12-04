import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../api/client.dart';
import '../etat.dart';
import '../theme.dart';
import '../web.dart';
import '../widgets/communs.dart';

/// Connexion d'un parent. L'inscription et la vérification d'identité (photos des pièces) se font sur
/// l'espace parent web, ouvert depuis ici.
class Connexion extends StatefulWidget {
  const Connexion({super.key, required this.onConnecte});

  final Future<void> Function() onConnecte;

  @override
  State<Connexion> createState() => _ConnexionState();
}

class _ConnexionState extends State<Connexion> {
  final _telephone = TextEditingController();
  final _motDePasse = TextEditingController();
  bool _enCours = false;
  bool _masque = true;
  String? _erreur;

  @override
  void dispose() {
    _telephone.dispose();
    _motDePasse.dispose();
    super.dispose();
  }

  Future<void> _connecter() async {
    final telephone = _telephone.text.replaceAll(' ', '');
    if (telephone.length != 8 || _motDePasse.text.isEmpty) {
      setState(() => _erreur = 'Saisissez votre numéro et votre mot de passe.');
      return;
    }
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      await Portee.lire(context).api.connecter(telephone, _motDePasse.text);
      _motDePasse.clear();
      await widget.onConnecte();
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
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 40, 20, 24),
          children: [
            Align(alignment: Alignment.centerLeft, child: SvgPicture.asset('assets/symbole.svg', width: 44, height: 44)),
            const SizedBox(height: 20),
            Text('Bon retour', style: Textes.titreEcran.copyWith(color: c.texte)),
            const SizedBox(height: 6),
            Text('Connectez-vous pour voir où est votre enfant.', style: Textes.corps.copyWith(color: c.texte2)),
            const SizedBox(height: 28),
            AutofillGroup(
              child: Column(
                children: [
                  TextField(
                    controller: _telephone,
                    keyboardType: TextInputType.phone,
                    autofillHints: const [AutofillHints.telephoneNumberNational],
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
                    style: Textes.corps.copyWith(color: c.texte),
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: 'Numéro mobile',
                      prefixIcon: Padding(
                        padding: const EdgeInsets.only(left: 16, right: 8),
                        child: Text('+226', style: Textes.corpsFort.copyWith(color: c.texte2)),
                      ),
                      prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _motDePasse,
                    obscureText: _masque,
                    autofillHints: const [AutofillHints.password],
                    style: Textes.corps.copyWith(color: c.texte),
                    onSubmitted: (_) => _connecter(),
                    decoration: InputDecoration(
                      labelText: 'Mot de passe',
                      suffixIcon: IconButton(
                        tooltip: _masque ? 'Afficher le mot de passe' : 'Masquer le mot de passe',
                        icon: Icon(_masque ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: c.texte2),
                        onPressed: () => setState(() => _masque = !_masque),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => ouvrirEspaceWeb(context, '/mot-de-passe-oublie'),
                child: Text('Mot de passe oublié ?', style: Textes.labelFort.copyWith(color: c.accent)),
              ),
            ),
            if (_erreur != null) ...[const SizedBox(height: 4), Banniere(_erreur!, ton: TonBanniere.erreur)],
            const SizedBox(height: 20),
            Bouton('Se connecter', onPressed: _connecter, chargement: _enCours),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Nouveau ?', style: Textes.label.copyWith(color: c.texte2)),
                TextButton(
                  onPressed: () => ouvrirEspaceWeb(context, '/inscription/numero'),
                  child: Text('Créer un compte', style: Textes.labelFort.copyWith(color: c.accent)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
