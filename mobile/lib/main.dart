import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'api/client.dart';
import 'ecrans/connexion.dart';
import 'ecrans/coque.dart';
import 'ecrans/demarrage.dart';
import 'etat.dart';
import 'preferences.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final preferences = await Preferences.charger();
  runApp(FasoGuardian(api: ClientApi(), preferences: preferences));
}

enum _Etape { demarrage, tutoriel, application }

/// Application mobile des parents FasoGuardian : la position de l'enfant, ses alertes, le signalement aux
/// forces de sécurité. Même serveur que l'application web ; le reste de l'espace parent reste sur le web.
class FasoGuardian extends StatefulWidget {
  const FasoGuardian({super.key, required this.api, required this.preferences});

  final ClientApi api;
  final Preferences preferences;

  @override
  State<FasoGuardian> createState() => _FasoGuardianState();
}

class _FasoGuardianState extends State<FasoGuardian> {
  late final EtatApplication _etat = EtatApplication(widget.api);
  _Etape _etape = _Etape.demarrage;

  @override
  void dispose() {
    _etat.dispose();
    super.dispose();
  }

  Future<void> _retablir() async {
    if (await widget.api.retablir()) await _etat.demarrer();
  }

  void _apresDemarrage() => setState(() => _etape = widget.preferences.tutorielVu ? _Etape.application : _Etape.tutoriel);

  void _finTutoriel() {
    widget.preferences.noterTutorielVu();
    setState(() => _etape = _Etape.application);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.api, widget.preferences]),
      builder: (context, _) => Portee(
        etat: _etat,
        child: PorteePreferences(
          preferences: widget.preferences,
          child: MaterialApp(
            title: 'FasoGuardian',
            debugShowCheckedModeBanner: false,
            theme: construireTheme(Couleurs.jour),
            darkTheme: construireTheme(Couleurs.nuit),
            themeMode: widget.preferences.theme,
            locale: const Locale('fr'),
            supportedLocales: const [Locale('fr')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: AnimatedSwitcher(
              duration: const Duration(milliseconds: 450),
              switchInCurve: Curves.easeOutCubic,
              child: switch (_etape) {
                _Etape.demarrage => Demarrage(key: const ValueKey('demarrage'), travail: _retablir, suite: _apresDemarrage),
                _Etape.tutoriel => Tutoriel(key: const ValueKey('tutoriel'), fin: _finTutoriel),
                _Etape.application when widget.api.connecte => const Coque(key: ValueKey('coque')),
                _Etape.application => Connexion(key: const ValueKey('connexion'), onConnecte: _etat.demarrer),
              },
            ),
          ),
        ),
      ),
    );
  }
}
