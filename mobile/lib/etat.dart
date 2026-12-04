import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'api/client.dart';
import 'api/modeles.dart';
import 'api/services.dart';

/// État partagé par les écrans : enfants du parent, enfant affiché, alertes en cours, relus toutes les 30 s
/// tant que l'application est au premier plan (comme l'application web).
class EtatApplication extends ChangeNotifier with WidgetsBindingObserver {
  EtatApplication(this.api) : services = Services(api) {
    WidgetsBinding.instance.addObserver(this);
  }

  static const rafraichissement = Duration(seconds: 30);

  final ClientApi api;
  final Services services;

  List<Enfant> enfants = const [];
  int _rang = 0;
  List<Alerte> alertesEnCours = const [];
  Situation? situation;
  bool chargement = true;
  ErreurApi? erreur;
  Timer? _minuteur;
  Set<String>? _connues;

  Enfant? get enfant => enfants.isEmpty ? null : enfants[_rang.clamp(0, enfants.length - 1)];

  Enfant? enfantParId(String id) => enfants.where((e) => e.id == id).firstOrNull;

  List<Alerte> get alertesDeLEnfant => alertesEnCours.where((a) => a.enfantId == enfant?.id).toList();

  void choisirEnfant(Enfant e) {
    _rang = enfants.indexOf(e);
    situation = null;
    notifyListeners();
    unawaited(actualiser());
  }

  /// Premier chargement après la connexion, puis relecture régulière.
  Future<void> demarrer() async {
    await actualiser();
    _minuteur?.cancel();
    _minuteur = Timer.periodic(rafraichissement, (_) => unawaited(actualiser()));
  }

  void arreter() {
    _minuteur?.cancel();
    enfants = const [];
    alertesEnCours = const [];
    situation = null;
    chargement = true;
    _connues = null;
  }

  Future<void> actualiser() async {
    try {
      final resultats = await Future.wait([services.enfants(), services.alertes(enCours: true)]);
      enfants = resultats[0] as List<Enfant>;
      alertesEnCours = resultats[1] as List<Alerte>;
      _signalerNouvelles();
      final courant = enfant;
      situation = courant == null ? null : await services.situation(courant.id);
      erreur = null;
    } on ErreurApi catch (e) {
      erreur = e;
    }
    chargement = false;
    notifyListeners();
  }

  /// Nouvelle alerte critique depuis la dernière relecture : le téléphone vibre (trois impulsions fortes).
  void _signalerNouvelles() {
    final ids = alertesEnCours.map((a) => a.id).toSet();
    final connues = _connues;
    _connues = ids;
    if (connues == null) return;
    if (alertesEnCours.any((a) => a.critique && !connues.contains(a.id))) unawaited(_vibrer());
  }

  static Future<void> _vibrer() async {
    for (var i = 0; i < 3; i++) {
      await HapticFeedback.heavyImpact();
      await Future<void>.delayed(const Duration(milliseconds: 180));
    }
  }

  /// Nouvelle position reçue par l'onglet Carte, qui relit plus souvent.
  void majSituation(Situation? nouvelle) {
    situation = nouvelle;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // En arrière-plan, plus aucune relecture ; au retour, une relecture immédiate.
    if (state == AppLifecycleState.resumed && api.connecte) {
      unawaited(demarrer());
    } else if (state == AppLifecycleState.paused) {
      _minuteur?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _minuteur?.cancel();
    super.dispose();
  }
}

/// Donne l'état à tous les écrans : `Portee.de(context)`.
class Portee extends InheritedNotifier<EtatApplication> {
  const Portee({super.key, required EtatApplication etat, required super.child}) : super(notifier: etat);

  static EtatApplication de(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Portee>()!.notifier!;

  /// Sans s'abonner aux changements (dans un gestionnaire d'appui).
  static EtatApplication lire(BuildContext context) => context.getInheritedWidgetOfExactType<Portee>()!.notifier!;
}
