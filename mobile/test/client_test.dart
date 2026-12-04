import 'dart:convert';

import 'package:fasoguardian/api/client.dart';
import 'package:fasoguardian/api/modeles.dart';
import 'package:fasoguardian/libelles.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues({});

  http.Response json(Object corps, int statut, {Map<String, String> entetes = const {}}) =>
      http.Response.bytes(utf8.encode(jsonEncode(corps)), statut, headers: {'content-type': 'application/json', ...entetes});

  test('garde le jeton de rafraîchissement du cookie et le renvoie avec l\'en-tête anti-CSRF', () async {
    final vus = <http.Request>[];
    var jetonValide = false;
    final client = ClientApi(
      transport: MockClient((requete) async {
        vus.add(requete);
        return switch (requete.url.path) {
          '/api/v1/auth/connexion' => json({'jetonAcces': 'a1', 'expireDansSecondes': 900}, 200,
              entetes: {'set-cookie': 'fg_rafraichissement=r1; Path=/api/v1/auth; Secure; HttpOnly; SameSite=Strict'}),
          '/api/v1/auth/rafraichir' => () {
              jetonValide = true;
              return json({'jetonAcces': 'a2', 'expireDansSecondes': 900}, 200, entetes: {'set-cookie': 'fg_rafraichissement=r2; Path=/api/v1/auth'});
            }(),
          '/api/v1/enfants' => jetonValide
              ? json([], 200)
              : json({'type': 'about:blank', 'title': 'Non authentifié', 'status': 401, 'code': 'NON_AUTHENTIFIE', 'detail': 'Session expirée.'}, 401),
          _ => json({}, 404),
        };
      }),
    );

    await client.connecter('70000011', 'soleil-de-ouaga-2026');
    expect(client.connecte, isTrue);
    expect(await client.get('/api/v1/enfants'), isEmpty);

    final rafraichissement = vus.singleWhere((r) => r.url.path == '/api/v1/auth/rafraichir');
    expect(rafraichissement.headers['Cookie'], 'fg_rafraichissement=r1');
    expect(rafraichissement.headers['X-FG-Requete'], 'parents');
    expect(vus.last.headers['Authorization'], 'Bearer a2');
  });

  test('traduit une erreur RFC 9457 en message du serveur', () async {
    final client = ClientApi(
      transport: MockClient((_) async =>
          json({'type': 'about:blank', 'title': 'Refus', 'status': 400, 'code': 'IDENTIFIANTS_INVALIDES', 'detail': 'Numéro ou mot de passe incorrect.'}, 400)),
    );
    expect(
      () => client.connecter('70000011', 'faux'),
      throwsA(isA<ErreurApi>().having((e) => e.code, 'code', 'IDENTIFIANTS_INVALIDES').having((e) => e.message, 'message', 'Numéro ou mot de passe incorrect.')),
    );
  });

  test('libellés des alertes identiques à l\'application web', () {
    final alerte = Alerte.depuis({
      'id': '1', 'enfantId': 'e', 'type': 'RETRAIT', 'gravite': 'CRITIQUE', 'statut': 'OUVERTE',
      'ouverteLe': '2026-12-05T09:00:00Z', 'actions': [
        {'type': 'ACQUITTEMENT', 'auteur': 'VOUS', 'motif': null, 'effectueeLe': '2026-12-05T09:01:00Z'},
      ],
    });
    expect(titreComplet(alerte, 'Awa'), 'Le bracelet d\'Awa a été retiré');
    expect(titreComplet(alerte, 'Bachar'), 'Le bracelet de Bachar a été retiré');
    expect(libelleAction(alerte.actions.single), 'Prise en charge · par vous');
    expect(libelleStatut('ESCALADEE'), 'Signalée');
  });
}
