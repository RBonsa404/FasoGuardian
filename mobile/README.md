# Application mobile FasoGuardian (Flutter)

Application Android des parents, écrite en Flutter (Dart). Elle parle au **même serveur** que l'application
Parents web (`/api/v1/…`) et se concentre sur ce qu'un parent fait depuis son téléphone :

| Onglet | Ce qu'on y fait |
|---|---|
| **Accueil** | Où est l'enfant (carte, Safe Zone, précision), batterie et réseau du bracelet, bandeau des alertes, quatre gestes : localiser maintenant, suivre en direct, appeler un proche, signaler |
| **Carte** | Position en direct, suivi rapproché de 30 minutes (une position par minute), trajets des 7 derniers jours avec relecture |
| **Alertes** | Alertes en cours (les plus graves en tête) et historique ; pour chacune : prise en charge, appel d'un proche, signalement, levée ou fausse alerte, journal |
| **Réglages** | Apparence (auto, clair, sombre), liens vers l'espace parent web, déconnexion |

Le **signalement d'une disparition** se fait entièrement dans l'application : aperçu du dossier, confirmation
par code SMS, dossier PDF (ouvert, imprimé ou envoyé depuis le téléphone), suivi jusqu'à l'accusé de réception
des forces de sécurité.

Ce qui reste sur l'espace parent web (ouvert dans le navigateur depuis l'application) : l'inscription et la
vérification d'identité, les Safe Zones, les contacts d'urgence, la fiche de l'enfant, le bracelet, l'abonnement,
l'aide.

## Session

Le serveur pose le jeton de rafraîchissement dans un cookie `HttpOnly`. L'application le lit dans la réponse de
connexion, le garde dans le coffre du téléphone (Keystore Android, `flutter_secure_storage`) et le renvoie
elle-même avec l'en-tête `X-FG-Requete`. Le jeton d'accès ne vit qu'en mémoire. Aucun changement du serveur.

## Construire

Prérequis : Flutter (stable), le SDK Android, un JDK 17 ou plus.

```bash
cd mobile
flutter pub get
# Essai sur l'émulateur, contre la pile locale (sh frontend/e2e/pile.sh demarrer) :
flutter run
# APK signée pour la production :
flutter build apk --release --dart-define=FG_API=https://api.fasoguardian.ist-club.bf --dart-define=FG_WEB=https://fasoguardian.ist-club.bf/app
```

- `FG_API` : adresse du serveur. Par défaut `http://10.0.2.2:8080`, la pile locale vue depuis l'émulateur.
  Le HTTP en clair n'est permis que vers cette adresse et `localhost` (`network_security_config.xml`).
- `FG_WEB` : espace parent web, pour les liens « Espace parent complet ».

## Signature

L'APK de production est signée avec la **clé d'envoi** du projet, qui ne va jamais dans le dépôt :

- le magasin de clés : `%USERPROFILE%\.fasoguardian\android\fasoguardian-envoi.jks` ;
- ses mots de passe : `mobile/android/key.properties` (ignoré par Git), qui pointe sur ce magasin.

`sh mobile/outils/creer-cle.sh` crée la clé une seule fois et écrit `key.properties`. Sans `key.properties`,
`flutter build apk --release` signe avec la clé de débogage (APK installable pour un essai, pas publiable).

**Garder une copie du fichier `.jks` et de ses mots de passe** hors de l'ordinateur (gestionnaire de mots de
passe) : sans eux, on ne peut plus publier de mise à jour de l'application sous le même nom.

Paquet Android : `bf.fasoguardian.parents`. Il remplace l'application web de confiance (`android/`, ADR 0040),
qui n'a jamais été publiée.
