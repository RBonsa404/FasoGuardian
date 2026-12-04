import 'dart:typed_data';

import 'client.dart';
import 'modeles.dart';

/// Points du serveur utilisés par l'application mobile (mêmes routes que l'application Parents web).
class Services {
  Services(this.api);

  final ClientApi api;

  Future<List<Enfant>> enfants() async => [
    for (final e in await api.get('/api/v1/enfants') as List) Enfant.depuis(e as Map<String, dynamic>),
  ];

  Future<Situation?> situation(String enfantId) async {
    try {
      return Situation.depuis(await api.get('/api/v1/enfants/$enfantId/position') as Map<String, dynamic>);
    } on ErreurApi catch (erreur) {
      if (erreur.introuvable) return null; // aucun bracelet associé
      rethrow;
    }
  }

  /// « Localiser maintenant » : au plus une fois par minute.
  Future<void> localiser(String enfantId) => api.post('/api/v1/enfants/$enfantId/bracelet/localisation');

  Future<ModeAlerte> modeAlerte(String enfantId) async =>
      ModeAlerte.depuis(await api.get('/api/v1/enfants/$enfantId/bracelet/mode-alerte') as Map<String, dynamic>);

  /// Suivi rapproché de 30 minutes : une position par minute.
  Future<ModeAlerte> activerModeAlerte(String enfantId) async =>
      ModeAlerte.depuis(await api.post('/api/v1/enfants/$enfantId/bracelet/mode-alerte') as Map<String, dynamic>);

  Future<ModeAlerte> arreterModeAlerte(String enfantId) async =>
      ModeAlerte.depuis(await api.delete('/api/v1/enfants/$enfantId/bracelet/mode-alerte') as Map<String, dynamic>);

  Future<List<Position>> trajet(String enfantId, DateTime jour) async {
    final j = '${jour.year.toString().padLeft(4, '0')}-${jour.month.toString().padLeft(2, '0')}-${jour.day.toString().padLeft(2, '0')}';
    final reponse = await api.get('/api/v1/enfants/$enfantId/trajets', parametres: {'jour': j}) as Map<String, dynamic>;
    return [for (final p in reponse['points'] as List) Position.depuis(p as Map<String, dynamic>)];
  }

  Future<List<Zone>> zones(String enfantId) async {
    final reponse = await api.get('/api/v1/enfants/$enfantId/zones') as Map<String, dynamic>;
    return [for (final z in reponse['zones'] as List) Zone.depuis(z as Map<String, dynamic>)];
  }

  Future<List<Contact>> contacts(String enfantId) async => [
    for (final c in await api.get('/api/v1/enfants/$enfantId/contacts') as List) Contact.depuis(c as Map<String, dynamic>),
  ];

  Future<List<Alerte>> alertes({required bool enCours}) async => [
    for (final a in await api.get('/api/v1/alertes', parametres: {'enCours': '$enCours'}) as List) Alerte.depuis(a as Map<String, dynamic>),
  ];

  Future<Alerte> alerte(String id) async => Alerte.depuis(await api.get('/api/v1/alertes/$id') as Map<String, dynamic>);

  Future<Alerte> acquitter(String id) async => Alerte.depuis(await api.post('/api/v1/alertes/$id/acquittement') as Map<String, dynamic>);

  Future<Alerte> lever(String id, String motif) async =>
      Alerte.depuis(await api.post('/api/v1/alertes/$id/levee', {'motif': motif}) as Map<String, dynamic>);

  Future<Alerte> classerFausseAlerte(String id, String motif) async =>
      Alerte.depuis(await api.post('/api/v1/alertes/$id/fausse-alerte', {'motif': motif}) as Map<String, dynamic>);

  /// Ouvre un signalement de disparition pour l'enfant (alerte SIGNALEMENT).
  Future<Alerte> signaler(String enfantId) async =>
      Alerte.depuis(await api.post('/api/v1/enfants/$enfantId/signalement') as Map<String, dynamic>);

  Future<ApercuSignalement> apercuSignalement(String alerteId) async =>
      ApercuSignalement.depuis(await api.get('/api/v1/alertes/$alerteId/signalement/apercu') as Map<String, dynamic>);

  /// Envoie par SMS le code qui confirme une action sensible.
  Future<void> demanderCode(String action) => api.post('/api/v1/moi/second-facteur', {'action': action});

  Future<Signalement> escalader(String alerteId, String code) async =>
      Signalement.depuis(await api.post('/api/v1/alertes/$alerteId/escalade', {'codeSecondFacteur': code}) as Map<String, dynamic>);

  Future<Signalement?> signalement(String alerteId) async {
    try {
      return Signalement.depuis(await api.get('/api/v1/alertes/$alerteId/signalement') as Map<String, dynamic>);
    } on ErreurApi catch (erreur) {
      if (erreur.introuvable) return null;
      rethrow;
    }
  }

  Future<Uint8List> dossierSignalement(String alerteId) => api.octets('/api/v1/alertes/$alerteId/signalement/dossier');
}
