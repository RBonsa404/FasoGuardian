import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Adresse du serveur, fixée à la construction :
/// `flutter build apk --dart-define=FG_API=https://api.fasoguardian.ist-club.bf`.
/// Par défaut, le serveur de la pile locale vu depuis l'émulateur Android (10.0.2.2 = l'ordinateur).
const adresseApi = String.fromEnvironment('FG_API', defaultValue: 'http://10.0.2.2:8080');

/// Erreur d'API traduite pour l'écran : le serveur fournit déjà un détail en français (RFC 9457).
class ErreurApi implements Exception {
  const ErreurApi(this.code, this.message, {this.statut = 0});

  final String code;
  final String message;
  final int statut;

  bool get introuvable => code == 'RESSOURCE_INTROUVABLE';
  bool get horsLigne => code == 'HORS_LIGNE';

  @override
  String toString() => message;
}

/// Client HTTP de l'application : jeton d'accès en mémoire, jeton de rafraîchissement dans le coffre du
/// téléphone (Keystore Android). Le serveur le pose dans un cookie HttpOnly ; l'application le lit dans
/// l'en-tête Set-Cookie et le renvoie elle-même, avec l'en-tête anti-CSRF exigé par le serveur.
class ClientApi extends ChangeNotifier {
  ClientApi({http.Client? transport, FlutterSecureStorage? coffre})
    : _http = transport ?? http.Client(),
      _coffre = coffre ?? const FlutterSecureStorage();

  static const _cookie = 'fg_rafraichissement';
  static const _cleCoffre = 'fg_rafraichissement';
  static const _delai = Duration(seconds: 20);

  final http.Client _http;
  final FlutterSecureStorage _coffre;
  String? _jetonAcces;
  Future<bool>? _rafraichissementEnCours;

  /// Vrai tant qu'une session est ouverte.
  bool get connecte => _jetonAcces != null;

  /// Au démarrage : rétablit la session à partir du jeton gardé dans le coffre.
  Future<bool> retablir() async {
    if (await _coffre.read(key: _cleCoffre) == null) return false;
    return rafraichir();
  }

  Future<void> connecter(String telephone, String motDePasse) async {
    final reponse = await _envoyer(
      'POST',
      '/api/v1/auth/connexion',
      corps: {'telephone': telephone, 'motDePasse': motDePasse},
      authentifie: false,
    );
    await _ouvrirSession(reponse);
  }

  Future<bool> rafraichir() => _rafraichissementEnCours ??= _rafraichir().whenComplete(() => _rafraichissementEnCours = null);

  Future<bool> _rafraichir() async {
    final jeton = await _coffre.read(key: _cleCoffre);
    if (jeton == null) return false;
    try {
      final reponse = await _http
          .post(Uri.parse('$adresseApi/api/v1/auth/rafraichir'), headers: {'Cookie': '$_cookie=$jeton', 'X-FG-Requete': 'parents'})
          .timeout(_delai);
      if (reponse.statusCode != 200) {
        if (reponse.statusCode == 401 || reponse.statusCode == 403) await _oublier();
        return false;
      }
      await _ouvrirSession(reponse);
      return true;
    } on Exception {
      // Pas de réseau : le jeton reste dans le coffre pour la prochaine tentative.
      return false;
    }
  }

  Future<void> deconnecter() async {
    final jeton = await _coffre.read(key: _cleCoffre);
    if (jeton != null) {
      try {
        await _http
            .post(Uri.parse('$adresseApi/api/v1/auth/deconnexion'), headers: {'Cookie': '$_cookie=$jeton', 'X-FG-Requete': 'parents'})
            .timeout(_delai);
      } on Exception {
        // La session est oubliée sur le téléphone même si le serveur n'a pas répondu.
      }
    }
    await _oublier();
  }

  Future<void> _ouvrirSession(http.Response reponse) async {
    _jetonAcces = (jsonDecode(utf8.decode(reponse.bodyBytes)) as Map<String, dynamic>)['jetonAcces'] as String;
    final cookie = RegExp('$_cookie=([^;]+)').firstMatch(reponse.headers['set-cookie'] ?? '')?.group(1);
    if (cookie != null && cookie.isNotEmpty) await _coffre.write(key: _cleCoffre, value: cookie);
    notifyListeners();
  }

  Future<void> _oublier() async {
    _jetonAcces = null;
    await _coffre.delete(key: _cleCoffre);
    notifyListeners();
  }

  Future<dynamic> get(String chemin, {Map<String, String>? parametres}) async =>
      _json(await _envoyer('GET', chemin, parametres: parametres));

  Future<dynamic> post(String chemin, [Object? corps]) async => _json(await _envoyer('POST', chemin, corps: corps ?? const {}));

  Future<dynamic> put(String chemin, Object corps) async => _json(await _envoyer('PUT', chemin, corps: corps));

  Future<dynamic> delete(String chemin) async => _json(await _envoyer('DELETE', chemin));

  Future<Uint8List> octets(String chemin) async => (await _envoyer('GET', chemin)).bodyBytes;

  dynamic _json(http.Response reponse) => reponse.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(reponse.bodyBytes));

  Future<http.Response> _envoyer(
    String methode,
    String chemin, {
    Object? corps,
    Map<String, String>? parametres,
    bool authentifie = true,
    bool rejeu = false,
  }) async {
    final requete = http.Request(methode, Uri.parse('$adresseApi$chemin').replace(queryParameters: parametres));
    requete.headers['Accept'] = 'application/json, application/pdf';
    if (authentifie && _jetonAcces != null) requete.headers['Authorization'] = 'Bearer $_jetonAcces';
    if (corps != null) {
      requete.headers['Content-Type'] = 'application/json';
      requete.body = jsonEncode(corps);
    }
    final http.Response reponse;
    try {
      reponse = await http.Response.fromStream(await _http.send(requete).timeout(_delai));
    } on Exception {
      throw const ErreurApi('HORS_LIGNE', 'Pas de connexion. Vérifiez votre réseau puis réessayez.');
    }
    // Jeton d'accès expiré : un rafraîchissement transparent, puis la requête est rejouée une seule fois.
    if (reponse.statusCode == 401 && authentifie && !rejeu) {
      if (await rafraichir()) return _envoyer(methode, chemin, corps: corps, parametres: parametres, rejeu: true);
      await _oublier();
    }
    if (reponse.statusCode >= 400) throw _lireErreur(reponse);
    return reponse;
  }

  static ErreurApi _lireErreur(http.Response reponse) {
    try {
      final probleme = jsonDecode(utf8.decode(reponse.bodyBytes)) as Map<String, dynamic>;
      final detail = probleme['detail'] as String?;
      if (detail != null) return ErreurApi(probleme['code'] as String? ?? 'INCONNUE', detail, statut: reponse.statusCode);
    } on Object {
      // Réponse qui n'est pas au format RFC 9457.
    }
    return ErreurApi('INCONNUE', 'Une erreur est survenue. Réessayez dans un instant.', statut: reponse.statusCode);
  }
}
