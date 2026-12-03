# Décisions d'architecture (ADR)

Les décisions ADR-01 à ADR-08 du dossier d'architecture (FG-DOC-06, tableau 3) restent la référence.
Ce dossier consigne les décisions prises pendant le développement, en particulier chaque contradiction
relevée entre les documents de conception, le brief de développement et le paquet de design.

Ordre de priorité des sources : FG-DOC-04 > FG-DOC-06 > FG-DOC-05 > FG-DOC-07 > FG-DOC-08 > design.

| N° | Décision | Statut |
|---|---|---|
| [0001](0001-site-vitrine-et-organisation-du-depot.md) | Site vitrine en quatrième application ; organisation `projects/` | Acceptée |
| [0002](0002-page-qr-minimisation-renforcee.md) | Page publique QR : numéro du bracelet seulement, ni prénom ni initiale | Acceptée |
| [0003](0003-module-plateforme.md) | Socle technique partagé `plateforme` à côté des neuf modules métier | Acceptée |
| [0004](0004-versions-figees.md) | Versions figées au démarrage et écarts par rapport à FG-DOC-06 | Acceptée |
| [0005](0005-ecarts-du-design.md) | Sept écarts et ajouts du paquet de design | Acceptée en partie |
| [0006](0006-rendu-de-la-page-qr.md) | Page QR rendue par le serveur à partir d'un gabarit produit par Angular, sans script | Acceptée |
| [0007](0007-politique-de-mot-de-passe.md) | Mot de passe des parents : 10 caractères dont un chiffre (écart ASVS) | Acceptée |
| [0008](0008-chiffrement-dans-les-cas-d-usage.md) | Chiffrement appelé par les cas d'usage plutôt que par convertisseurs JPA | Acceptée |
| [0009](0009-cycle-de-vie-du-bracelet.md) | Identifiant d'appareil, perte (suivi 72 h), vol (révocation immédiate), casse et liste de révocation | Acceptée |
| [0010](0010-evaluation-des-safe-zones.md) | Appartenance calculée dans le domaine, sortie après présence et tolérance, positions imprécises ignorées | Acceptée |
| [0011](0011-alertes-et-retrait.md) | Gravité et notification des alertes, résolution par le système, journal en ajout seul, fenêtre de retrait | Acceptée |
| [0012](0012-commandes-signees.md) | Commandes vers le bracelet : signature ECDSA, destinataire, expiration, anti-rejeu, accusé et réémission | Acceptée |
| [0013](0013-escalade-et-dossier-de-signalement.md) | Escalade sous second facteur ; sans convention, dossier PDF remis par le parent, chiffré et gardé 30 jours | Acceptée |
| [0014](0014-notifications-push-et-repli-sms.md) | Notifications : choix du canal, Web Push chiffré, accusé et repli SMS à 60 s, adresses de livraison limitées | Acceptée |
| [0015](0015-abonnements-et-paiements.md) | Abonnement par enfant, activation sur notification signée seulement, relances et restriction, droits exposés aux autres modules | Acceptée |
| [0016](0016-conformite-droits-des-personnes-et-purges.md) | Garde-fou AIPD au démarrage, accès servi aussitôt, effacement exécuté sous 30 jours dans chaque module, registre des purges et rapport mensuel | Acceptée |
| [0017](0017-partage-temporaire-de-la-position.md) | Partage de la position par lien personnel envoyé à un contact d'urgence, borné dans le temps, révocable, sans rien montrer de l'enfant | Acceptée |
| [0018](0018-supervision-et-alertes-d-exploitation.md) | Disponibilité mesurée par minutes répondues, délai événement → notification au 95e centile, alerte d'exploitation au journal et dans Prometheus | Acceptée |
| [0019](0019-litige-de-filiation.md) | Litige sur un lien de tutelle : gel appliqué par un intercepteur, suspension conservatoire de la position, décision fondée, sécurité jamais suspendue | Acceptée |
| [0020](0020-session-expiree-et-copie-locale.md) | Réauthentification complète, copie locale minimale de la fiche effacée à la déconnexion, application gardée pour l'ouverture hors ligne | Acceptée |
| [0021](0021-support-et-base-de-connaissances.md) | Demandes de support suivies dans le compte, réponses jamais envoyées par SMS, articles en texte simple publiés par l'opérateur | Acceptée |
| [0022](0022-cascade-des-alertes-sans-reponse.md) | Alerte critique sans réponse : contacts d'urgence puis point de contact institutionnel, par SMS sans donnée de l'enfant, chaque étape au journal | Acceptée |
| [0023](0023-accuse-de-reception-des-forces-de-securite.md) | Espace des forces de sécurité : signalement retrouvé par référence exacte, accusé horodaté et notifié, aucune donnée de l'enfant hors dossier transmis par passerelle, accès fermé à 30 jours | Acceptée |
| [0024](0024-passerelles-lorawan-en-zone-pilote.md) | Registre des passerelles LoRaWAN et réception scellée des trames : une trame entendue vaut présence dans l'enceinte ; non validable sur le bracelet actuel, sans radio LoRa | Acceptée |
| [0025](0025-essai-en-temperature-hors-perimetre-logiciel.md) | US-SYS-009 : la tenue au-delà de 50 °C se prouve par un essai en étuve sur prototype, pas par du code | Acceptée |
| [0026](0026-espace-parent-sur-grand-ecran.md) | Version web de l'espace parent : même application, barre latérale et cartes plein cadre à partir de 1024 px, téléphone inchangé | Acceptée |
| [0027](0027-mise-a-jour-signee-du-logiciel-embarque.md) | Mise à jour du logiciel embarqué : manifeste signé par une clé de publication distincte, vérifié par la plateforme puis par le bracelet ; quatre vagues manuelles ; parents informés ; notifications relues dans l'application | Acceptée |
| [0028](0028-theme-clair-et-choix-de-l-apparence.md) | Le thème suit le système ; la personne peut imposer sombre ou clair ; choix gardé sur l'appareil et appliqué avant le premier affichage | Acceptée |
| [0029](0029-site-vitrine.md) | Site vitrine prérendu, bracelet 3D construit par du code et chargé à la demande avec repli, contenus alignés sur ce que le service fait, aucune donnée recueillie | Acceptée |
| [0030](0030-noyau-portable-du-logiciel-embarque.md) | Logiciel embarqué : règles du bracelet dans un noyau C sans matériel, essayé sur machine hôte et en CI ; port STM32U575 (pilotes, FreeRTOS, amorce sécurisée, tampon en flash) écrit avec le prototype | Acceptée |
| [0031](0031-remise-en-point-relais.md) | Bracelet muet : diagnostic par localisation signée, rendez-vous transmis au parent par la plateforme, unité réservée que le parent associe lui-même ; le SAV ne connaît pas la famille | Acceptée |
| [0032](0032-second-tuteur.md) | Second tuteur : invitation confirmée par SMS, dossier KYC propre à l'invité sur l'enfant déjà suivi, deux tuteurs au plus, mêmes droits ; la différenciation est celle du contact secondaire | Acceptée |
| [0033](0033-photo-de-l-enfant.md) | Photo de l'enfant chiffrée en base, servie aux seuls tuteurs, jointe au dossier de signalement, jamais sur la page QR | Acceptée |
| [0034](0034-suivi-rapproche-depuis-la-carte.md) | Bascule « Mode alerte » de la carte : suivi rapproché de 30 minutes, journalisé, qui ne coupe jamais le mode d'une alerte critique | Acceptée |
| [0035](0035-rendez-vous-en-point-d-inscription.md) | Point d'inscription : où se présenter avec la référence et les originaux, sans réservation de créneau ; liste des points partagée avec le site | Acceptée |
| [0036](0036-actions-rejouees-hors-ligne.md) | Actions de configuration rejouées hors ligne : file locale, idempotence générique côté serveur, jamais une action protégée par code SMS | Acceptée |
| [0037](0037-etats-transverses.md) | États transverses de l'écran 49 : hors ligne, actions en attente, connexion lente (photos non chargées), service indisponible sans promesse de SMS ; pas de bandeau de maintenance | Acceptée |
| [0038](0038-verrou-de-session-console.md) | Verrou de session de la console après 30 min d'inactivité, session close côté serveur, reprise par mot de passe et code TOTP | Acceptée |
| [0039](0039-historique-de-la-supervision.md) | Écran 72 : les six indicateurs de FG-DOC-06 avec leurs objectifs, relevés chaque heure en base pour montrer leur évolution ; latence mesurée toutes routes confondues ; occupation du disque rapportée à une capacité déclarée | Acceptée |
| [0040](0040-topologie-web-et-application-android.md) | Production : site à la racine, Parents sous /app/, console sur son propre nom, CSP par application ; application Android en Trusted Web Activity | Acceptée |
| [0041](0041-modeles-de-reponse-du-support.md) | Modèles de réponse du support : partagés entre opérateurs, insérés par raccourci et relus avant l'envoi, sans donnée d'un parent | Acceptée |
| [0042](0042-carte-v1-du-bracelet.md) | Carte V1 du bracelet : modem alimenté par la batterie via un interrupteur commandé, broches corrigées (PB11 absente, JTAG au démarrage), antenne GNSS alimentée par le module, translateurs à sens fixe, format 41 × 36 mm double face, STM32U585 en remplacement du U575 en rupture, placement à la convention JLCPCB | Acceptée |
| [0044](0044-hebergement-o2switch-render.md) | Mise en ligne : fichiers sur o2switch (ist-club.bf), serveur sur Render, base sur Supabase, SMS en envoi manuel depuis la console (Brevo prêt), réveil par UptimeRobot ; adresse de l'API lue dans la page, CORS par configuration, règles nginx transposées en .htaccess | Proposée |
