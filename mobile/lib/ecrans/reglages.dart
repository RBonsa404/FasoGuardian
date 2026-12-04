import 'package:material_ui/material_ui.dart';

import '../etat.dart';
import '../preferences.dart';
import '../theme.dart';
import '../web.dart';
import '../widgets/communs.dart';
import 'demarrage.dart';

/// Réglages : l'apparence, l'espace parent web pour tout le reste, la déconnexion.
class Reglages extends StatelessWidget {
  const Reglages({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final preferences = PorteePreferences.de(context);
    final etat = Portee.de(context);
    final enfant = etat.enfant;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Text('Réglages', style: Textes.titreEcran.copyWith(color: c.texte)),
          const SizedBox(height: 20),
          const Surtitre('Apparence'),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: c.primaire,
              selectedForegroundColor: Colors.white,
              foregroundColor: c.texte,
              side: BorderSide(color: c.trait),
              textStyle: Textes.labelFort,
            ),
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('Auto')),
              ButtonSegment(value: ThemeMode.light, label: Text('Clair')),
              ButtonSegment(value: ThemeMode.dark, label: Text('Sombre')),
            ],
            selected: {preferences.theme},
            onSelectionChanged: (choix) => preferences.choisirTheme(choix.first),
          ),
          const SizedBox(height: 24),
          const Surtitre('Espace parent complet'),
          const SizedBox(height: 4),
          Text(
            'Ces réglages s\'ouvrent dans votre navigateur, sur l\'espace parent web, avec le même compte.',
            style: Textes.label.copyWith(color: c.texte3),
          ),
          const SizedBox(height: 8),
          Bloc(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                if (enfant != null) ...[
                  _Lien(Icons.shield_outlined, 'Safe Zones ${_de(enfant.prenom)}', '/enfants/${enfant.id}/zones'),
                  _Lien(Icons.contacts_outlined, 'Contacts d\'urgence', '/enfants/${enfant.id}/contacts'),
                  _Lien(Icons.badge_outlined, 'Fiche de l\'enfant et santé', '/enfants/${enfant.id}'),
                  _Lien(Icons.watch_outlined, 'Bracelet', '/enfants/${enfant.id}/bracelet'),
                ],
                const _Lien(Icons.credit_card_outlined, 'Abonnement', '/abonnement'),
                const _Lien(Icons.person_outline_rounded, 'Mon compte', '/reglages'),
                const _Lien(Icons.help_outline_rounded, 'Aide', '/aide', dernier: true),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Bouton(
            'Revoir le tutoriel',
            icone: Icons.school_outlined,
            variante: VarianteBouton.secondaire,
            onPressed: () {
              Navigator.of(context)
                  .push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (page) => Tutoriel(fin: () => Navigator.of(page).pop())));
            },
          ),
          const SizedBox(height: 10),
          Bouton(
            'Se déconnecter',
            icone: Icons.logout_rounded,
            variante: VarianteBouton.secondaire,
            onPressed: () async {
              final etat = Portee.lire(context);
              etat.arreter();
              await etat.api.deconnecter();
            },
          ),
          const SizedBox(height: 16),
          Text(
            'FasoGuardian · application des parents',
            textAlign: TextAlign.center,
            style: Textes.legende.copyWith(color: c.texte3),
          ),
        ],
      ),
    );
  }

  static String _de(String prenom) => RegExp(r'^[aeiouyhâàéèêëîïôöûü]', caseSensitive: false).hasMatch(prenom) ? "d'$prenom" : 'de $prenom';
}

class _Lien extends StatelessWidget {
  const _Lien(this.icone, this.libelle, this.chemin, {this.dernier = false});

  final IconData icone;
  final String libelle, chemin;
  final bool dernier;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      children: [
        ListTile(
          leading: Icon(icone, color: c.texte2),
          title: Text(libelle, style: Textes.corps.copyWith(color: c.texte)),
          trailing: Icon(Icons.open_in_new_rounded, size: 18, color: c.texte3),
          onTap: () => ouvrirEspaceWeb(context, chemin),
        ),
        if (!dernier) const Divider(indent: 56),
      ],
    );
  }
}
