# ADR 0044 — Hébergement sur o2switch, Render et Supabase

Statut : proposée — 3 décembre 2026

## Contexte

L'ADR 0040 suppose un serveur unique : un proxy nginx sert le site, l'application Parents et la console, et relaie
l'API sous le même nom. Le porteur retient pour la mise en ligne l'architecture déjà utilisée par la plateforme du
Club Informatique de l'IST : fichiers statiques sur l'hébergement o2switch du domaine `ist-club.bf`, serveur Java
chez Render (offre gratuite), base PostgreSQL chez Supabase, envoi des messages par Brevo (plus tard), réveil et surveillance
par UptimeRobot.

## Décision

1. **Noms** : `fasoguardian.ist-club.bf` (site, Parents sous `/app/`), `console.fasoguardian.ist-club.bf` (console),
   `api.fasoguardian.ist-club.bf` (serveur, CNAME vers Render). Tous du même site `ist-club.bf` : le cookie de
   rafraîchissement (SameSite=Strict, limité à `/api/v1/auth`) reste envoyé.
2. **Adresse de l'API lue dans la page** (`<meta name="fg-api">`, posée par `preparer-o2switch.mjs`) plutôt que
   fixée à la construction : une même construction sert toute adresse ; sans balise, les appels restent relatifs et
   la pile Docker de l'ADR 0040 fonctionne sans changement.
3. **CORS par configuration** (`FG_ORIGINE_PARENTS`, `FG_ORIGINE_CONSOLE`), avec identifiants ; les routes
   `/api/v1/console/**`, `/api/v1/admin/**` et `/api/v1/auth/agents/**` n'admettent que l'origine de la console,
   à défaut de la séparation par nom que faisait nginx. Sans origine déclarée, aucun appel d'une autre origine.
4. **Règles nginx transposées en `.htaccess`** (en-têtes de sécurité, politiques de contenu par application, cache,
   réécritures) ; `/q/…` renvoie (302) vers l'API, qui rend la page publique du QR : l'adresse gravée sur les
   bracelets reste celle du domaine public.
5. **Métriques fermées** quand le serveur est exposé sans proxy (`FG_ACTUATOR_EXPOSITION=health`).
6. **SMS en envoi manuel au démarrage** (`FG_SMS_ADAPTATEUR=manuel`, choix du porteur faute de budget) : rien ne
   part ; les messages attendent 48 h en mémoire (rien en base) et l'administrateur les transmet lui-même depuis
   l'écran « Messages à transmettre » de la console (consultations journalisées). L'adaptateur Brevo
   (`FG_SMS_ADAPTATEUR=brevo`) est prêt pour l'envoi réel.
7. **Base** : PostGIS installé dans le schéma `public` de Supabase, comme dans l'image `postgis/postgis`.
8. **Broker MQTT chez EMQX Cloud, offre Serverless** (choix du porteur, gratuit avec plafond de dépense à 0) :
   EMQX Serverless n'accepte pas de certificat client, donc le serveur, le simulateur et le logiciel du bracelet
   s'authentifient aussi par identifiant et mot de passe dans une connexion TLS (`FG_MQTT_UTILISATEUR`,
   `FG_MQTT_MOT_DE_PASSE` ; option `FG_OPTION_MOT_DE_PASSE` de la page de configuration). L'identifiant d'un bracelet
   est son numéro ; les règles d'accès d'EMQX (`fg/${username}/…`, puis tout refuser) reprennent l'ACL de Mosquitto.
   Le mode certificats reste disponible pour un Mosquitto auto-hébergé.

## Conséquences

- Plus de limitation de débit en frontal ni de console réservée au réseau de l'équipe ; la double authentification
  des agents et les protections du serveur restent.
- Bracelets : un mot de passe par bracelet remplace le certificat (un secret volé n'ouvre que ce bracelet, révocable
  dans EMQX) ; quota gratuit suffisant pour le pilote (une vingtaine d'appareils connectés en permanence). Abonnement
  partagé et session persistante ne se combinent pas chez EMQX : un message émis pendant un redémarrage du serveur
  peut manquer.
- La supervision Prometheus/Grafana n'est pas déployée ; UptimeRobot surveille la disponibilité.
- Procédure complète : `docs/deploiement-o2switch-render.md`.
