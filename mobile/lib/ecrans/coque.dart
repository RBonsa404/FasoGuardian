import 'package:material_ui/material_ui.dart';

import '../etat.dart';
import '../theme.dart';
import 'accueil.dart';
import 'alertes.dart';
import 'carte.dart';
import 'reglages.dart';

/// Les quatre onglets de l'application : Accueil, Carte, Alertes, Réglages.
class Coque extends StatefulWidget {
  const Coque({super.key});

  @override
  State<Coque> createState() => CoqueState();

  static CoqueState de(BuildContext context) => context.findAncestorStateOfType<CoqueState>()!;
}

class CoqueState extends State<Coque> {
  int _onglet = 0;

  void allerA(int onglet) => setState(() => _onglet = onglet);

  @override
  Widget build(BuildContext context) {
    final etat = Portee.de(context);
    final enAttente = etat.alertesEnCours.where((a) => a.statut == 'OUVERTE').length;
    return Scaffold(
      body: IndexedStack(index: _onglet, children: const [Accueil(), EcranCarte(), CentreAlertes(), Reglages()]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _onglet,
        onDestinationSelected: allerA,
        destinations: [
          const NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Accueil'),
          const NavigationDestination(icon: Icon(Icons.place_outlined), selectedIcon: Icon(Icons.place_rounded), label: 'Carte'),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: enAttente > 0,
              label: Text('$enAttente'),
              backgroundColor: context.c.alerte,
              textColor: context.c.surAlerte,
              child: const Icon(Icons.notifications_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: enAttente > 0,
              label: Text('$enAttente'),
              backgroundColor: context.c.alerte,
              textColor: context.c.surAlerte,
              child: const Icon(Icons.notifications_rounded),
            ),
            label: 'Alertes',
          ),
          const NavigationDestination(icon: Icon(Icons.tune_outlined), selectedIcon: Icon(Icons.tune_rounded), label: 'Réglages'),
        ],
      ),
    );
  }
}
