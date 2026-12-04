import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Préférences gardées sur le téléphone : l'apparence (comme le choix du thème de l'application web), le tutoriel vu.
class Preferences extends ChangeNotifier {
  Preferences._(this._stockage);

  static const _cleTheme = 'fg.theme';
  static const _cleTutoriel = 'fg.tutoriel-vu';

  final SharedPreferences _stockage;

  static Future<Preferences> charger() async => Preferences._(await SharedPreferences.getInstance());

  ThemeMode get theme => switch (_stockage.getString(_cleTheme)) {
    'clair' => ThemeMode.light,
    'sombre' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  /// Le tutoriel ne s'ouvre seul qu'à la première ouverture ; il reste accessible depuis les Réglages.
  bool get tutorielVu => _stockage.getBool(_cleTutoriel) ?? false;

  Future<void> noterTutorielVu() => _stockage.setBool(_cleTutoriel, true);

  Future<void> choisirTheme(ThemeMode mode) async {
    await _stockage.setString(_cleTheme, switch (mode) {
      ThemeMode.light => 'clair',
      ThemeMode.dark => 'sombre',
      _ => 'systeme',
    });
    notifyListeners();
  }
}

class PorteePreferences extends InheritedWidget {
  const PorteePreferences({super.key, required this.preferences, required super.child});

  final Preferences preferences;

  static Preferences de(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PorteePreferences>()!.preferences;

  @override
  bool updateShouldNotify(PorteePreferences ancien) => true;
}
