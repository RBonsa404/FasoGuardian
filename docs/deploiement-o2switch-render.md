# Tutoriel pas à pas : mettre FasoGuardian en ligne

Ce tutoriel explique **tout**, depuis zéro, dans l'ordre. Tu n'as besoin d'aucune connaissance technique : chaque
étape dit où cliquer, quoi taper, et ce que tu dois voir à l'écran.

**Comment l'utiliser :**
- Fais les étapes **dans l'ordre**, sans en sauter.
- Chaque étape finit par un encadré **✅ Vérification**. Ne passe à l'étape suivante que si tout y est bon.
- Si quelque chose ne marche pas, regarde le paragraphe **❌ Si ça ne marche pas** de l'étape. Si tu restes bloqué,
  copie le message d'erreur exact et envoie-le-moi.
- Coche les cases ☐ au fur et à mesure (imprime ce document ou garde-le ouvert à côté).

**Durée :** compte une demi-journée (environ 4 heures), dont beaucoup d'attente. Tu peux t'arrêter entre deux étapes
et reprendre plus tard.

**Règle de sécurité très importante :** aucun mot de passe et aucune clé secrète ne s'écrit dans ce document, dans
un message WhatsApp, dans un courriel ou dans le code. Ils se gardent **uniquement** dans un gestionnaire de mots de
passe (voir étape 1.3) et se collent directement dans les sites concernés.

Décision technique correspondante (pour l'équipe) : [ADR 0044](adr/0044-hebergement-o2switch-render.md).

---

## Sommaire

- [Étape 0 — Comprendre ce qu'on va faire](#étape-0--comprendre-ce-quon-va-faire)
- [Étape 1 — Préparer ton ordinateur](#étape-1--préparer-ton-ordinateur)
- [Étape 2 — Préparer le fichier des réglages du serveur](#étape-2--préparer-le-fichier-des-réglages-du-serveur)
- [Étape 3 — La base de données (Supabase)](#étape-3--la-base-de-données-supabase)
- [Étape 4 — Le relais des bracelets (EMQX)](#étape-4--le-relais-des-bracelets-emqx)
- [Étape 5 — Les adresses du site chez o2switch](#étape-5--les-adresses-du-site-chez-o2switch)
- [Étape 6 — Mettre le code sur GitHub](#étape-6--mettre-le-code-sur-github)
- [Étape 7 — Le serveur (Render)](#étape-7--le-serveur-render)
- [Étape 8 — Donner au serveur son adresse api.fasoguardian.ist-club.bf](#étape-8--donner-au-serveur-son-adresse-apifasoguardianist-clubbf)
- [Étape 9 — Envoyer le site, l'application Parents et la console](#étape-9--envoyer-le-site-lapplication-parents-et-la-console)
- [Étape 10 — Garder le serveur éveillé (UptimeRobot)](#étape-10--garder-le-serveur-éveillé-uptimerobot)
- [Étape 11 — Les essais finaux](#étape-11--les-essais-finaux)
- [Étape 12 — Au quotidien : transmettre les codes aux familles](#étape-12--au-quotidien--transmettre-les-codes-aux-familles)
- [Étape 13 — Préparer un vrai bracelet (atelier)](#étape-13--préparer-un-vrai-bracelet-atelier)
- [Étape 14 — Faire une mise à jour plus tard](#étape-14--faire-une-mise-à-jour-plus-tard)
- [Étape 15 — Limites de cette installation gratuite](#étape-15--limites-de-cette-installation-gratuite)
- [Aide-mémoire : où retrouver chaque valeur](#aide-mémoire--où-retrouver-chaque-valeur)

---

## Étape 0 — Comprendre ce qu'on va faire

### 0.1 Les morceaux de FasoGuardian

FasoGuardian est fait de plusieurs morceaux, et chacun sera hébergé (mis en ligne) chez un service différent,
**tous gratuits** :

| Morceau | À quoi il sert | Où il sera | Son adresse |
|---|---|---|---|
| Le **site public** | La page de présentation que tout le monde peut voir | o2switch (ton hébergement déjà payé) | `https://fasoguardian.ist-club.bf` |
| L'**application Parents** | Ce que les familles utilisent sur leur téléphone | o2switch | `https://fasoguardian.ist-club.bf/app/` |
| La **console** | L'écran des agents et de l'administrateur | o2switch | `https://console.fasoguardian.ist-club.bf` |
| Le **serveur** | Le « cerveau » : il reçoit les demandes de l'application, calcule, enregistre | Render | `https://api.fasoguardian.ist-club.bf` |
| La **base de données** | Le « classeur » où tout est enregistré (comptes, enfants, positions…) | Supabase | pas d'adresse publique |
| Le **relais des bracelets** (on dit « broker MQTT ») | La « boîte aux lettres » où les bracelets déposent leurs positions et où le serveur les récupère | EMQX | pas d'adresse publique |
| Le **réveil** | Visite le serveur toutes les 5 minutes pour l'empêcher de s'endormir, et te prévient s'il tombe en panne | UptimeRobot | pas d'adresse publique |

Le dessin :

```
             Famille (téléphone)                       Agent / administrateur (ordinateur)
                    │                                                │
   fasoguardian.ist-club.bf/app/  (o2switch)          console.fasoguardian.ist-club.bf  (o2switch)
                    │                                                │
                    └──────────────────────┬─────────────────────────┘
                                           ▼
                          api.fasoguardian.ist-club.bf  =  le serveur  (Render)
                           │                        │                     ▲
                           ▼                        ▼                     │  « réveille-toi » toutes les 5 min
                 Base de données (Supabase)   Relais des bracelets (EMQX)  UptimeRobot
                                                    ▲
                                                    │
                                            Bracelets (réseau mobile)
```

### 0.2 Les mots que tu vas rencontrer

- **Hébergeur** : une entreprise qui garde ton programme allumé sur ses machines, jour et nuit.
- **Domaine** : le nom d'un site, ici `ist-club.bf` (déjà à toi, chez o2switch).
- **Sous-domaine** : un nom construit sur ton domaine, par exemple `fasoguardian.ist-club.bf`. Il est **gratuit** :
  on le crée en quelques clics, rien à acheter.
- **cPanel** : le tableau de bord d'o2switch, où l'on gère domaines, fichiers, certificats.
- **Certificat (SSL / HTTPS)** : ce qui fait apparaître le petit cadenas dans le navigateur. o2switch le fournit
  gratuitement (outil « AutoSSL »).
- **DNS** : l'annuaire d'Internet, qui dit à quelle machine correspond un nom. **CNAME** : une ligne de cet annuaire
  qui dit « ce nom-ci renvoie vers ce nom-là ».
- **Variable d'environnement** : un réglage donné au serveur sous la forme `NOM=valeur` (par exemple l'adresse de
  la base de données).
- **GitHub** : le site où est rangé le code de FasoGuardian. Render y prend le code pour construire le serveur.
- **Branche** : une version du code. Ici, la version préparée pour la mise en ligne s'appelle
  `deploiement/o2switch-render`.
- **PowerShell** : la fenêtre noire (ou bleue) de Windows où l'on tape des commandes. On s'en sert à quelques
  étapes, en copiant-collant les commandes de ce tutoriel.
- **Gestionnaire de mots de passe** : un coffre-fort numérique pour tes mots de passe (étape 1.3).

### 0.3 Ce qui est déjà prêt

Tout le travail sur le code est fait : le site sait parler au serveur à distance, le serveur accepte le relais
EMQX, les SMS sont remplacés par un envoi à la main depuis la console (pas d'abonnement SMS à payer), et des
outils préparent automatiquement les fichiers à envoyer. Ton travail consiste à **créer les comptes** et
**recopier les bonnes valeurs aux bons endroits**.

---

## Étape 1 — Préparer ton ordinateur

### 1.1 Les comptes dont tu auras besoin

☐ **Ton accès o2switch** (identifiant et mot de passe de l'espace client) : tu l'as déjà, c'est celui du site du club.

☐ **Ton compte GitHub** `RBonsa404` : celui qui possède le dépôt FasoGuardian.

☐ **Une adresse courriel** que tu consultes : les sites (Supabase, EMQX, Render, UptimeRobot) y enverront des
  courriels de confirmation.

Les comptes Supabase, EMQX, Render et UptimeRobot se créent pendant le tutoriel. Tous sont gratuits ; aucun ne
doit te demander de payer. **Si un site te demande une carte bancaire, ne la donne pas et préviens-moi.**

### 1.2 Les programmes installés sur ton ordinateur

Ils sont normalement déjà installés (ils ont servi à développer FasoGuardian). Pour le vérifier :

1. Ouvre PowerShell comme expliqué en 1.4 ci-dessous.
2. Tape `node --version` puis appuie sur **Entrée**. Tu dois voir un numéro comme `v22.11.0`.
3. Tape `python --version` puis **Entrée**. Tu dois voir un numéro comme `Python 3.12.4`.

❌ **Si ça ne marche pas** (message du genre « n'est pas reconnu comme nom d'applet de commande ») : envoie-moi le
message, je te dirai quoi installer.

### 1.3 Un gestionnaire de mots de passe

Tu vas créer une dizaine de mots de passe et de clés. Il faut **tous** les garder, au même endroit, en sécurité.

1. Si tu utilises déjà Bitwarden ou le gestionnaire de Google Chrome, garde-le.
2. Sinon : va sur `bitwarden.com`, crée un compte gratuit, installe l'extension pour ton navigateur.
3. Crée un dossier appelé **FasoGuardian**. Chaque fois que ce tutoriel dit « **Enregistre dans le gestionnaire
   sous le nom X** », crée une entrée portant ce nom dans ce dossier, et colle la valeur dans le champ « Mot de
   passe » ou « Notes ».

### 1.4 Ouvrir PowerShell dans le dossier du projet

Plusieurs étapes demandent de « taper une commande dans PowerShell, dans le dossier du projet ». Voici comment faire,
à chaque fois :

1. Ouvre l'**Explorateur de fichiers** (l'icône en forme de dossier jaune dans la barre des tâches).
2. Va dans **Bureau** > **FasoGuardian** > **Code** > **fasoguardian**.
3. Clique **une fois** dans la **barre d'adresse** en haut de la fenêtre (là où est écrit le chemin du dossier). Le
   texte devient sélectionné en bleu.
4. Tape `powershell` (le texte sélectionné est remplacé) puis appuie sur **Entrée**.
5. Une fenêtre PowerShell s'ouvre. La dernière ligne se termine par `...\Code\fasoguardian>` : tu es au bon endroit.

Pour **coller** une commande dans PowerShell : copie-la dans ce tutoriel (Ctrl + C), puis fais un **clic droit**
dans la fenêtre PowerShell (ou Ctrl + V), puis appuie sur **Entrée**.

✅ **Vérification de l'étape 1**
- ☐ `node --version` et `python --version` affichent un numéro.
- ☐ Ton gestionnaire de mots de passe est prêt, avec un dossier FasoGuardian.
- ☐ Tu sais ouvrir PowerShell dans le dossier `fasoguardian`.

---

## Étape 2 — Préparer le fichier des réglages du serveur

Le serveur a besoin d'une trentaine de réglages (variables d'environnement). Un petit programme les prépare pour toi,
et il fabrique en même temps toutes les **clés secrètes** (des suites de caractères aléatoires qui protègent les
données des familles).

### 2.1 Fabriquer le fichier

1. Ouvre PowerShell dans le dossier du projet (étape 1.4).
2. Copie-colle cette commande, puis **Entrée** :

   ```powershell
   node infra/render/generer-variables.mjs
   ```

3. Tu dois voir une phrase comme :
   `Variables écrites dans C:\Users\rachi\variables-render.env (7 valeurs à compléter).`

Le fichier `variables-render.env` est dans ton **dossier personnel** (`C:\Users\rachi`), volontairement **hors** du
dossier du projet, pour qu'il ne parte jamais sur GitHub.

❌ **Si tu vois** `existe déjà : le supprimer ou choisir un autre nom` : le fichier a déjà été fabriqué une
première fois. **Ne le supprime pas sans réfléchir** : s'il a déjà servi sur Render, ses clés protègent des données.
S'il n'a jamais servi, tu peux le supprimer et relancer la commande.

### 2.2 Ouvrir le fichier

1. Dans l'Explorateur de fichiers, va dans **Ce PC** > **Disque local (C:)** > **Utilisateurs** > **rachi**.
2. Fais un **clic droit** sur `variables-render.env` > **Ouvrir avec** > **Bloc-notes**.
   (Si « Bloc-notes » n'apparaît pas : **Choisir une autre application** > **Bloc-notes**.)

Tu vois des lignes de la forme `NOM=valeur`. Les lignes qui commencent par `#` sont des **explications** : le
serveur les ignore.

### 2.3 Ce que tu vas compléter

Sept lignes contiennent le mot `A_REMPLIR`. Tu les compléteras au fil des étapes :

| Ligne | Ce qu'il faut mettre | Quand |
|---|---|---|
| `FG_DB_URL` | l'adresse de la base de données | étape 3 |
| `FG_DB_USER` | le nom d'utilisateur de la base | étape 3 |
| `FG_DB_PASSWORD` | le mot de passe de la base | étape 3 |
| `FG_MQTT_URL` | l'adresse du relais des bracelets | étape 4 |
| `FG_MQTT_MOT_DE_PASSE` | le mot de passe du serveur chez EMQX | étape 4 |
| `FG_ADMIN_IDENTIFIANT` | ton identifiant d'administrateur de la console | maintenant (2.4) |
| `FG_ADMIN_MOT_DE_PASSE` | ton mot de passe provisoire d'administrateur | maintenant (2.4) |

**Règles pour compléter une ligne** (très important, sinon le serveur ne démarre pas) :
- Sélectionne **seulement** le mot `A_REMPLIR` (double-clic dessus) et colle ta valeur à la place.
- **Pas d'espace** avant ou après la valeur, **pas de guillemets** `"`, **pas d'apostrophe** `'`.
- Ne touche **à aucune autre ligne**.

Exemple correct : `FG_DB_USER=postgres.abcdefghij`
Exemples **faux** : `FG_DB_USER= postgres.abcdefghij` (espace) — `FG_DB_USER="postgres.abcdefghij"` (guillemets).

### 2.4 Ton compte administrateur

C'est le premier compte de la console (celui de l'administrateur, toi).

1. Ligne `FG_ADMIN_IDENTIFIANT=` : remplace `A_REMPLIR` par un identifiant simple, en minuscules, sans espace ni
   accent, par exemple `rachid.bonsa`.
2. Ligne `FG_ADMIN_MOT_DE_PASSE=` : remplace `A_REMPLIR` par un mot de passe d'au moins **12 caractères**, sans
   espace ni guillemet (fabrique-le avec la commande de l'étape 4.4 si tu veux). Ce sera **ton mot de passe de la
   console** : enregistre-le tout de suite dans le gestionnaire sous **« FasoGuardian – console admin »**.
3. Fais **Ctrl + S** pour enregistrer le fichier.

### 2.5 Sauvegarder le fichier dans le gestionnaire

Le fichier contient des clés qu'on ne peut **jamais** refabriquer à l'identique : si tu les perds après la mise en
ligne, les données chiffrées des familles deviennent illisibles.

1. Dans le Bloc-notes : **Ctrl + A** (tout sélectionner), puis **Ctrl + C** (copier).
2. Dans ton gestionnaire, crée une note sécurisée nommée **« FasoGuardian – variables Render »** et colle tout dedans.
3. Tu mettras cette note à jour à la fin de l'étape 4, quand le fichier sera complet.

Garde le Bloc-notes ouvert : tu vas le compléter aux étapes 3 et 4.

✅ **Vérification de l'étape 2**
- ☐ Le fichier `C:\Users\rachi\variables-render.env` existe et s'ouvre dans le Bloc-notes.
- ☐ Les deux lignes `FG_ADMIN_…` sont remplies ; il reste 5 `A_REMPLIR`.
- ☐ Le contenu est copié dans le gestionnaire (« FasoGuardian – variables Render »).

---

## Étape 3 — La base de données (Supabase)

Supabase garde la base de données gratuitement (jusqu'à 500 Mo, largement assez pour le pilote).

### 3.1 Créer le compte

1. Va sur **https://supabase.com** et clique sur **Start your project** (en haut à droite).
2. Clique sur **Continue with GitHub** et connecte-toi avec ton compte GitHub. Accepte l'autorisation demandée
   (bouton vert **Authorize supabase**).
3. Si Supabase te demande de créer une **organisation** : nom `FasoGuardian`, type **Personal**, plan **Free**, puis
   **Create organization**.

### 3.2 Créer le projet

1. Clique sur **New project**.
2. Remplis :
   - **Project name** : `fasoguardian` ;
   - **Database Password** : clique sur **Generate a password**, puis sur l'icône **Copier** à côté du mot de passe.
     **Tout de suite**, enregistre-le dans ton gestionnaire sous le nom **« FasoGuardian – mot de passe base
     Supabase »**. Il ne sera plus jamais affiché ;
   - **Region** : choisis **Europe** (Paris, `eu-west-3`, ou Frankfurt, `eu-central-1`) ;
   - le plan doit être **Free** (gratuit).
3. Clique sur **Create new project**. Attends 1 à 2 minutes : une page « Setting up project » s'affiche, puis le
   tableau de bord du projet.

### 3.3 Installer PostGIS (le module des cartes et des positions)

FasoGuardian calcule des distances et des zones sur la carte : la base a besoin du module **PostGIS**. Il faut
l'installer d'une façon précise.

1. Dans la colonne de gauche du projet, clique sur l'icône **SQL Editor** (elle ressemble à un petit terminal `>_` ;
   en survolant les icônes, leur nom s'affiche).
2. Si une page d'accueil s'affiche, clique sur **New query** (ou le **+** en haut).
3. Dans la grande zone de texte, colle exactement cette ligne :

   ```sql
   create extension if not exists postgis with schema public;
   ```

4. Clique sur **Run** (en bas à droite, ou Ctrl + Entrée).
5. En bas, tu dois lire **Success. No rows returned**.

⚠️ N'active **pas** PostGIS par le menu « Database > Extensions » : il serait rangé au mauvais endroit et le
serveur ne le trouverait pas.

❌ **Si ça ne marche pas** : si un message parle de « permission denied », vérifie que tu es bien dans **ton**
projet `fasoguardian` (son nom est écrit en haut de la page), puis recommence.

### 3.4 Relever l'adresse de la base

1. En haut de la page du projet, clique sur le bouton **Connect**. Une fenêtre s'ouvre.
2. Choisis l'onglet ou la ligne **Session pooler** (on l'appelle aussi « Shared pooler », mode « session »).
   ⚠️ C'est obligatoire : Render ne sait pas joindre l'autre mode (« Direct connection »).
3. Dans cette section, repère les **paramètres** (parfois sous **View parameters**) :
   - **host** : une adresse qui finit par `pooler.supabase.com`, par exemple `aws-1-eu-west-3.pooler.supabase.com`
     (les chiffres et la région varient : recopie la tienne, ne devine pas) ;
   - **port** : `5432` ;
   - **database** : `postgres` ;
   - **user** : `postgres.` suivi d'une suite de lettres, par exemple `postgres.abcdefghijklmnop`.

### 3.5 Compléter le fichier

Retourne dans le Bloc-notes (`variables-render.env`) :

1. Ligne `FG_DB_URL=A_REMPLIR` : remplace `A_REMPLIR` par
   `jdbc:postgresql://HOST:5432/postgres?sslmode=require`
   en remplaçant **HOST** par le host relevé. Exemple complet :
   `FG_DB_URL=jdbc:postgresql://aws-1-eu-west-3.pooler.supabase.com:5432/postgres?sslmode=require`
2. Ligne `FG_DB_USER=A_REMPLIR` : remplace par le user relevé (`postgres.` + les lettres).
3. Ligne `FG_DB_PASSWORD=A_REMPLIR` : remplace par le mot de passe enregistré en 3.2 (copie-le depuis le
   gestionnaire).
4. **Ctrl + S**.

Rien d'autre à faire dans Supabase : les tables seront créées toutes seules au premier démarrage du serveur.

✅ **Vérification de l'étape 3**
- ☐ La commande PostGIS a répondu **Success**.
- ☐ Les trois lignes `FG_DB_…` sont remplies, sans espace ni guillemet.
- ☐ `FG_DB_URL` contient bien `pooler.supabase.com:5432`.

---

## Étape 4 — Le relais des bracelets (EMQX)

Les bracelets n'envoient pas leurs positions directement au serveur : ils les déposent dans un **relais** (broker
MQTT), et le serveur vient les y chercher. Render ne peut pas jouer ce rôle ; on utilise donc **EMQX Serverless**,
gratuit jusqu'à 1 million de minutes de connexion et 1 Go de données par mois (assez pour le serveur et une
vingtaine de bracelets connectés jour et nuit).

Chaque appareil (le serveur, chaque bracelet) aura chez EMQX **un identifiant et un mot de passe**.

### 4.1 Créer le compte

1. Va sur **https://cloud-intl.emqx.com** et clique sur **Sign up** (s'inscrire).
2. Remplis le formulaire (courriel, mot de passe), accepte les conditions, valide. Ouvre le courriel de
   confirmation reçu et clique sur le lien.
3. Enregistre ce mot de passe dans ton gestionnaire sous **« FasoGuardian – compte EMQX »**.
4. Connecte-toi : tu arrives sur la **console EMQX**. Si on te demande de créer un **projet**, nomme-le
   `FasoGuardian` et valide.

### 4.2 Créer le relais (le « déploiement »)

1. Sur la page **Overview** (ou la page du projet), clique sur **New Deployment**.
2. Dans l'étape **Choose Plan**, choisis **Serverless**.
3. **Spend Limit** (plafond de dépense) : laisse **0**. ⚠️ C'est ce qui garantit que tu ne paieras jamais rien :
   avec 0, si le quota gratuit est épuisé, le relais s'arrête au lieu de te facturer.
4. **Deployment Name** : tape `fasoguardian`.
5. Coche la case **I have read and accept the EMQX Serverless Usage Terms**.
6. Clique sur **Deploy**. Attends une à deux minutes que l'état passe à **Running** (en marche).

### 4.3 Relever l'adresse et télécharger le certificat

1. Clique sur ton déploiement `fasoguardian` : sa page **Overview** s'ouvre.
2. Repère la section **Connection Information** :
   - **Address** : une adresse qui finit par `emqxsl.com`, par exemple `ab12cd34.ala.eu-central-1.emqxsl.com`.
     Copie-la et enregistre-la dans le gestionnaire sous **« FasoGuardian – adresse EMQX »** ;
   - **Ports** : tu dois voir **8883 (mqtts)**. C'est le port qu'on utilise.
3. Toujours dans **Connection Information**, clique sur **CA Certificate** pour télécharger le fichier
   `emqxsl-ca.crt`. Range-le dans `Bureau\FasoGuardian\EMQX\` (crée le dossier). Il servira aux vrais bracelets
   (étape 13) ; le serveur, lui, n'en a pas besoin.

### 4.4 Fabriquer les mots de passe

Il faut un mot de passe pour le serveur, et un par bracelet. Pour en fabriquer un, ouvre PowerShell (n'importe où)
et colle :

```powershell
-join ((48..57)+(65..90)+(97..122) | Get-Random -Count 28 | ForEach-Object {[char]$_})
```

Chaque fois que tu appuies sur **Entrée**, une suite de 28 lettres et chiffres s'affiche, différente à chaque fois.
Fabrique-en **deux** pour commencer :
1. le premier : enregistre-le sous **« FasoGuardian – MQTT serveur-fasoguardian »** ;
2. le second : enregistre-le sous **« FasoGuardian – MQTT FG-DEV-0001 »** (bracelet simulé, pour l'essai de
   l'étape 11).

### 4.5 Créer les comptes chez EMQX

1. Dans le menu de gauche du déploiement, clique sur **Access Control**, puis **Authentication**.
2. Clique sur **Add** (ou **+ Add**).
3. **Username** : `serveur-fasoguardian` ; **Password** : colle le premier mot de passe. Clique sur **Confirm**.
4. Recommence **Add** : **Username** `FG-DEV-0001` ; **Password** : le second mot de passe. **Confirm**.

Pour chaque vrai bracelet plus tard (étape 13), tu ajouteras de la même façon un compte dont le **Username** est
le **numéro gravé** du bracelet (par exemple `FG-2291`), avec son propre mot de passe.

⚠️ Recopie les noms **exactement** (majuscules comprises : `FG-DEV-0001`, pas `fg-dev-0001`).

### 4.6 Créer les règles d'accès (très important pour la sécurité)

Par défaut, EMQX laisse **tout le monde tout lire**. Sans ces règles, un bracelet pourrait lire les positions des
autres enfants. Les règles disent : « le serveur a accès à tout ; chaque bracelet ne peut écrire que dans sa propre
case et ne lire que ses propres ordres ; tout le reste est interdit ».

1. Dans le menu de gauche, ouvre la page des autorisations : **Access Control** > **Authorization** (la page
   s'intitule **Client Authorization** et comporte trois onglets : **Client ID**, **Username**, **All Users**).

2. **Règle du serveur** — onglet **Username** > **+ Add** :
   - **Username** : `serveur-fasoguardian`
   - **Topic** : `fg/#`
   - **Action** : **Publish and Subscribe** (publier et s'abonner)
   - **Permission** : **Allow**
   - Valide (**Confirm**).

3. **Règles des bracelets** — onglet **All Users** > **+ Add**, **six fois**, **dans cet ordre exact**.
   Le mot `${username}` est à recopier tel quel, avec le dollar et les accolades : EMQX le remplace
   automatiquement par l'identifiant de l'appareil qui se connecte.

   | Ordre | Topic | Action | Permission |
   |---|---|---|---|
   | 1 | `fg/${username}/telemetry` | Publish | Allow |
   | 2 | `fg/${username}/status` | Publish | Allow |
   | 3 | `fg/${username}/alert` | Publish | Allow |
   | 4 | `fg/${username}/ack` | Publish | Allow |
   | 5 | `fg/${username}/cmd` | Subscribe | Allow |
   | 6 | `#` | Publish and Subscribe | **Deny** |

   La règle 6 (« tout le reste est interdit ») doit être **la dernière** de la liste : EMQX lit les règles de haut en
   bas et applique la première qui correspond. Si elle se retrouve plus haut, supprime-la et recrée-la.

### 4.7 Compléter le fichier

Retourne dans le Bloc-notes (`variables-render.env`) :

1. Ligne `FG_MQTT_URL=A_REMPLIR` : remplace par `ssl://` + l'adresse relevée en 4.3 + `:8883`. Exemple :
   `FG_MQTT_URL=ssl://ab12cd34.ala.eu-central-1.emqxsl.com:8883`
2. Ligne `FG_MQTT_UTILISATEUR=serveur-fasoguardian` : déjà remplie, n'y touche pas.
3. Ligne `FG_MQTT_MOT_DE_PASSE=A_REMPLIR` : remplace par le mot de passe « MQTT serveur-fasoguardian ».
4. **Ctrl + S**.
5. Le fichier est maintenant **complet**. Fais **Ctrl + F**, cherche `A_REMPLIR` : le Bloc-notes doit répondre
   qu'il ne le trouve pas.
6. Mets à jour la note du gestionnaire **« FasoGuardian – variables Render »** : Ctrl + A, Ctrl + C dans le
   Bloc-notes, puis remplace tout le contenu de la note.

✅ **Vérification de l'étape 4**
- ☐ Le déploiement EMQX `fasoguardian` est **Running**, Spend Limit **0**.
- ☐ Deux comptes dans Authentication : `serveur-fasoguardian` et `FG-DEV-0001`.
- ☐ Une règle Username pour le serveur, six règles All Users, la règle **Deny** en dernier.
- ☐ Le fichier `variables-render.env` ne contient plus aucun `A_REMPLIR`.
- ☐ Le fichier `emqxsl-ca.crt` est rangé dans `Bureau\FasoGuardian\EMQX\`.

---

## Étape 5 — Les adresses du site chez o2switch

On crée deux sous-domaines : `fasoguardian.ist-club.bf` (site + application Parents) et
`console.fasoguardian.ist-club.bf` (console). On le fait maintenant car les certificats (cadenas) mettent un peu
de temps à arriver.

### 5.1 Ouvrir cPanel

1. Va sur l'espace client o2switch et connecte-toi.
2. Ouvre **cPanel** (le tableau de bord de l'hébergement, celui du site du club).

### 5.2 Créer le premier sous-domaine

1. Dans cPanel, cherche la rubrique **Domaines** et clique sur **Domaines** (dans l'ancienne présentation, l'outil
   s'appelle **Sous-domaines**).
2. Clique sur **Créer un domaine**.
3. Champ **Domaine** : tape `fasoguardian.ist-club.bf`.
4. **Décoche** la case **Partager la racine du document** (si elle est cochée).
5. Champ **Racine du document** : cPanel propose un nom ; il doit être `fasoguardian.ist-club.bf`. Corrige-le si
   besoin.
6. Clique sur **Soumettre**.

(Ancienne présentation « Sous-domaines » : champ **Sous-domaine** = `fasoguardian`, liste **Domaine** =
`ist-club.bf`, **Racine du document** = `fasoguardian.ist-club.bf`, puis **Créer**.)

### 5.3 Créer le second sous-domaine

Recommence 5.2 avec `console.fasoguardian.ist-club.bf`, racine du document `console.fasoguardian.ist-club.bf`.

⚠️ Ne crée **pas** `api.fasoguardian.ist-club.bf` ici : cette adresse-là pointera vers Render (étape 8).

### 5.4 Demander les cadenas (certificats)

1. Reviens à l'accueil de cPanel. Dans la rubrique **Sécurité**, clique sur **Statut SSL/TLS**.
2. Coche les lignes `fasoguardian.ist-club.bf` et `console.fasoguardian.ist-club.bf` (et leurs variantes `www.`
   si elles apparaissent).
3. Clique sur **Exécuter AutoSSL**.
4. Attends quelques minutes, puis recharge la page (touche F5) jusqu'à voir un **cadenas vert** sur ces lignes.
   Cela peut prendre jusqu'à une heure : continue le tutoriel pendant ce temps et reviens vérifier.

✅ **Vérification de l'étape 5**
- ☐ cPanel > Domaines liste `fasoguardian.ist-club.bf` et `console.fasoguardian.ist-club.bf`, chacun avec sa racine
  du même nom.
- ☐ Les cadenas sont verts (ou tu reviendras vérifier plus tard).

---

## Étape 6 — Mettre le code sur GitHub

Render construit le serveur à partir du code rangé sur GitHub. La version prête pour la mise en ligne est sur
ton ordinateur, dans la branche `deploiement/o2switch-render` : il faut l'envoyer sur GitHub.

**Le plus simple : demande-le-moi.** Écris-moi « pousse la branche de déploiement ». Je vérifie qu'aucun secret ne
part, j'enregistre les modifications et je les envoie sur GitHub, puis je te confirme.

Pour vérifier toi-même ensuite :
1. Va sur **https://github.com/RBonsa404/FasoGuardian**.
2. Clique sur le bouton qui affiche le nom de la branche (en haut à gauche de la liste des fichiers, souvent `main`).
3. La liste doit contenir **`deploiement/o2switch-render`**.

✅ **Vérification de l'étape 6**
- ☐ La branche `deploiement/o2switch-render` apparaît sur GitHub.

---

## Étape 7 — Le serveur (Render)

Render prend le code sur GitHub, le transforme en programme (« construction ») et le garde allumé gratuitement.

### 7.1 Créer le compte

1. Va sur **https://dashboard.render.com/register**.
2. Clique sur **GitHub** et connecte-toi avec ton compte GitHub. Accepte l'autorisation demandée par Render.
3. Complète les informations demandées (nom, usage). Si une carte bancaire est demandée, **arrête-toi et
   préviens-moi** : l'offre gratuite ne doit pas en avoir besoin.

### 7.2 Créer le service

1. Sur le tableau de bord Render, clique sur **+ New** (en haut à droite), puis **Web Service**.
2. Choisis l'onglet **Git Provider**. La liste de tes dépôts GitHub s'affiche.
   - Si `FasoGuardian` **n'y est pas** : clique sur **Configure account** (ou « Configure GitHub »). GitHub s'ouvre.
     Dans **Repository access**, choisis **Only select repositories**, sélectionne `FasoGuardian`, clique sur
     **Save**. Reviens sur Render : le dépôt apparaît.
3. Clique sur **Connect** à côté de `FasoGuardian`.

### 7.3 Remplir le formulaire, champ par champ

| Champ | Ce que tu mets | Pourquoi |
|---|---|---|
| **Name** | `fasoguardian-api` | donne l'adresse provisoire `fasoguardian-api.onrender.com` (si le nom est pris, Render ajoute quelques lettres : note l'adresse qu'il affiche) |
| **Project** | laisse vide | |
| **Language** | choisis **Docker** | le serveur se construit avec le fichier `Dockerfile` |
| **Branch** | choisis `deploiement/o2switch-render` | la version préparée pour la mise en ligne |
| **Region** | **Frankfurt (EU Central)** | proche de Supabase et d'EMQX |
| **Root Directory** | `backend` | le dossier du serveur dans le code |
| **Dockerfile Path** | `./Dockerfile` | si Render propose déjà `backend/Dockerfile`, garde sa proposition |
| **Instance Type** | **Free** (512 MB, 0.1 CPU) | l'offre gratuite |

### 7.4 Coller les réglages

1. Descends jusqu'à **Environment Variables**. Clique sur **Add from .env**.
2. Dans le Bloc-notes (`variables-render.env` complet) : **Ctrl + A**, **Ctrl + C**.
3. Dans la fenêtre de Render : **Ctrl + V**, puis clique sur **Add variables**.
4. Contrôle : Render affiche une liste de **31 variables**. Parcours-la : aucune valeur ne doit être `A_REMPLIR`.

### 7.5 Les réglages avancés

1. Clique sur **Advanced** pour déplier la section.
2. **Health Check Path** : tape `/actuator/health/liveness` (c'est la page que Render consulte pour savoir si le
   serveur va bien).
3. **Auto-Deploy** : laisse **On Commit**.
4. Ne remplis rien d'autre (Docker Command, Pre-Deploy Command, Secret Files, Disk : vides).
5. Clique sur **Create Web Service** (ou **Deploy Web Service**).

### 7.6 Attendre la construction (10 à 15 minutes)

Render ouvre la page du service, onglet **Logs** (journal). Ce que tu vas voir défiler, dans l'ordre :

| Moment | Ce qui s'affiche | Durée |
|---|---|---|
| Récupération du code | `Cloning from https://github.com/...` | quelques secondes |
| Construction | beaucoup de lignes avec `mvn`, `Downloading`, `BUILD SUCCESS` | 5 à 10 minutes |
| Envoi | `Pushing image to registry...`, `Upload succeeded` | 1 minute |
| Démarrage | `Migrating schema ...` (création des tables), puis `Started ...` | 1 à 3 minutes |
| En ligne | `Your service is live` ; en haut de page, l'état devient **Live** (vert) | |

### 7.7 Tester

Dans ton navigateur, ouvre l'adresse affichée en haut de la page du service, suivie de `/actuator/health/liveness`.
Exemple :

```
https://fasoguardian-api.onrender.com/actuator/health/liveness
```

La page doit afficher : `{"status":"UP"}`.

Puis vérifie que le serveur est bien relié à EMQX : retourne sur la console EMQX > ton déploiement > **Overview** :
le nombre de **connexions** (Connections / Sessions) doit être d'au moins **1** (le serveur).

### 7.8 ❌ Si ça ne marche pas

Si l'état devient **Failed** (échec) : menu **Events** > clique sur le déploiement en échec > lis le journal et
cherche la **première** ligne d'erreur. Puis :

| Tu lis… | Ça veut dire | Que faire |
|---|---|---|
| `Dockerfile not found` ou `failed to read dockerfile` | chemin du Dockerfile | **Settings** > **Build & Deploy** > **Dockerfile Path** : essaie `backend/Dockerfile` (ou l'inverse, `./Dockerfile`) |
| `password authentication failed` ou `Tenant or user not found` | mauvais utilisateur ou mot de passe de base | vérifie `FG_DB_USER` (avec `postgres.` devant) et `FG_DB_PASSWORD` |
| `Network is unreachable`, `UnknownHost`, `Connection refused` | mauvaise adresse de base | `FG_DB_URL` doit contenir `pooler.supabase.com:5432` |
| `type "geography" does not exist` ou `function st_... does not exist` | PostGIS absent | refais l'étape 3.3, puis **Manual Deploy** > **Deploy latest commit** |
| `fasoguardian.mqtt.url doit être une adresse ssl://` | `FG_MQTT_URL` mal écrite | elle doit commencer par `ssl://` et finir par `:8883` |
| `Broker MQTT injoignable` qui se répète, ou `Non autorisé` | mot de passe EMQX ou adresse | compare `FG_MQTT_MOT_DE_PASSE` avec le compte `serveur-fasoguardian` d'EMQX ; vérifie que le déploiement EMQX est **Running** |
| `OutOfMemoryError` ou redémarrages en boucle | mémoire gratuite dépassée | **Manual Deploy** > **Restart service** ; si ça recommence, envoie-moi le journal |
| `Timed out` sur le health check | démarrage lent | **Manual Deploy** > **Deploy latest commit** (le premier démarrage est le plus long) |

**Corriger une variable** : menu de gauche **Environment** > crayon (**Edit**) à côté de la variable > nouvelle
valeur > **Save Changes** > **Save and deploy**. Corrige aussi le fichier `variables-render.env` et la note du
gestionnaire, pour qu'ils restent identiques.

✅ **Vérification de l'étape 7**
- ☐ L'état du service est **Live**.
- ☐ `https://fasoguardian-api.onrender.com/actuator/health/liveness` affiche `{"status":"UP"}`.
- ☐ EMQX montre au moins une connexion.

---

## Étape 8 — Donner au serveur son adresse api.fasoguardian.ist-club.bf

Le serveur a pour l'instant une adresse provisoire en `onrender.com`. On lui donne la vraie adresse, sous ton
domaine : c'est indispensable pour que la connexion des familles fonctionne.

### 8.1 Déclarer l'adresse chez Render

1. Page du service sur Render > menu de gauche **Settings**.
2. Descends jusqu'à **Custom Domains** > **+ Add Custom Domain**.
3. Tape `api.fasoguardian.ist-club.bf` > **Save**.
4. Render affiche la ligne avec l'état « Pending » (en attente) et une **cible** de la forme
   `fasoguardian-api.onrender.com`. Copie cette cible.

### 8.2 Ajouter la ligne dans l'annuaire (DNS) chez o2switch

1. cPanel > rubrique **Domaines** > **Zone Editor** (Éditeur de zone).
2. Sur la ligne `ist-club.bf`, clique sur **Gérer**.
3. Clique sur **+ Ajouter un enregistrement** (ou la flèche à côté de « Add Record » puis **Add CNAME Record**).
4. Remplis :
   - **Nom** : `api.fasoguardian.ist-club.bf.` (avec le **point** à la fin ; cPanel le complète souvent tout seul) ;
   - **TTL** : laisse la valeur proposée ;
   - **Type** : **CNAME** ;
   - **Enregistrement** (ou Cible) : colle la cible copiée chez Render.
5. Clique sur **Save Record** (Enregistrer).

⚠️ Ne crée aucune autre ligne (A ou AAAA) pour `api.fasoguardian`.

### 8.3 Vérifier

1. Attends 5 minutes. Dans PowerShell, colle :

   ```powershell
   nslookup api.fasoguardian.ist-club.bf 1.1.1.1
   ```

   La réponse doit contenir `onrender.com`. Sinon, attends encore quelques minutes et recommence.
2. Sur Render > **Settings** > **Custom Domains**, clique sur **Verify** à côté de l'adresse. L'état passe à
   **Verified**, puis « Certificate issued » (certificat émis) en quelques minutes.

✅ **Vérification de l'étape 8**
- ☐ `https://api.fasoguardian.ist-club.bf/actuator/health/liveness` affiche `{"status":"UP"}` avec un cadenas.
  (Une erreur 502 juste après la vérification est normale pendant une ou deux minutes : recharge.)

---

## Étape 9 — Envoyer le site, l'application Parents et la console

### 9.1 Fabriquer les fichiers à envoyer

1. Ouvre PowerShell dans le dossier du projet (étape 1.4), puis va dans le sous-dossier `frontend` :

   ```powershell
   cd frontend
   ```

2. Installe les outils (une seule fois, quelques minutes) :

   ```powershell
   npm ci
   ```

3. Fabrique les fichiers (5 à 10 minutes) :

   ```powershell
   npm run build:o2switch
   ```

4. À la fin, tu dois voir les noms de deux archives. Elles sont dans le dossier
   `Code\fasoguardian\frontend\dist\o2switch\` :
   - `fasoguardian.ist-club.bf.zip` : le site et l'application Parents ;
   - `console.fasoguardian.ist-club.bf.zip` : la console.

(Pour l'application Android plus tard : il faudra d'abord l'empreinte de sa clé de signature ; je te guiderai le
moment venu.)

### 9.2 Afficher les fichiers cachés dans cPanel

Certains fichiers importants commencent par un point (`.htaccess`) : ils sont **cachés** par défaut.

1. cPanel > **Gestionnaire de fichiers**.
2. En haut à droite, clique sur **Paramètres**.
3. Coche **Afficher les fichiers cachés (dotfiles)**, puis **Enregistrer**.

### 9.3 Envoyer le site et l'application Parents

1. Dans le Gestionnaire de fichiers, colonne de gauche, ouvre le dossier `fasoguardian.ist-club.bf`.
2. S'il contient des fichiers d'exemple (créés par o2switch) : regarde-les, puis sélectionne-les et clique sur
   **Supprimer**.
3. Clique sur **Charger** (en haut). Une page d'envoi s'ouvre : clique sur **Sélectionner un fichier** et choisis
   `fasoguardian.ist-club.bf.zip` (dans `frontend\dist\o2switch\`). Attends que la barre arrive à 100 %.
4. Reviens dans le Gestionnaire de fichiers (lien « Retourner à … »), recharge si besoin.
5. Fais un **clic droit** sur `fasoguardian.ist-club.bf.zip` > **Extract** (Extraire) > confirme le dossier proposé
   (`/fasoguardian.ist-club.bf`) > **Extract File(s)**.
6. Vérifie que le dossier contient maintenant `index.html`, `.htaccess` et un dossier `app` (qui contient lui aussi
   un `.htaccess`).
7. Supprime l'archive `fasoguardian.ist-club.bf.zip` (clic droit > **Supprimer**).

### 9.4 Envoyer la console

Recommence 9.3 avec le dossier `console.fasoguardian.ist-club.bf` et l'archive
`console.fasoguardian.ist-club.bf.zip`. Après extraction, le dossier doit contenir `index.html`, `.htaccess` et
`robots.txt`.

✅ **Vérification de l'étape 9** (ouvre chaque adresse dans ton navigateur)
- ☐ `https://fasoguardian.ist-club.bf` affiche le site de présentation, avec un cadenas.
- ☐ `https://fasoguardian.ist-club.bf/app/` affiche l'application Parents.
- ☐ `https://console.fasoguardian.ist-club.bf` affiche l'écran de connexion de la console.
- ☐ `https://fasoguardian.ist-club.bf/q/essai` t'emmène sur une page de `api.fasoguardian.ist-club.bf`.
- ☐ Sur l'application Parents, appuie sur **F12**, onglet **Console** : aucune ligne rouge contenant « CORS » ou
  « Content Security Policy ». (Referme avec F12.)

❌ **Si une page affiche « 404 » ou « Index of »** : l'archive a été extraite dans un sous-dossier. Ouvre le dossier,
vérifie que `index.html` est directement dedans (et pas dans un sous-dossier), sinon déplace les fichiers d'un
niveau vers le haut.

### 9.5 Vérifier l'aperçu des liens partagés

Quand on partage un lien du site (WhatsApp, Facebook, LinkedIn…), une **miniature** s'affiche, avec un titre et
une phrase de description. Chaque page du site a la sienne ; l'application Parents, la console et la page QR ont
aussi la leur. Les images sont dans le dossier `partage` du site.

1. Sur ton téléphone, ouvre **WhatsApp**.
2. Ouvre la discussion avec **toi-même** (en haut de la liste des contacts : ton nom suivi de « (vous) »).
3. Colle l'adresse `https://fasoguardian.ist-club.bf/bracelet` dans la zone de message, **sans l'envoyer**.
4. Attends 2 secondes : au-dessus du message, une carte apparaît avec l'image du bracelet, le titre
   « Le bracelet · FasoGuardian » et une phrase de description.
5. Fais de même avec `https://fasoguardian.ist-club.bf/app/` : l'image montre l'application sur un téléphone.

❌ **Si l'ancienne carte (ou aucune carte) s'affiche** : WhatsApp garde les aperçus en mémoire quelque temps. Ajoute
`?v=2` à la fin de l'adresse (par exemple `https://fasoguardian.ist-club.bf/bracelet?v=2`) : WhatsApp relit alors la
page.

La page QR (`/q/…`) est fabriquée par le serveur : son aperçu n'apparaît qu'une fois le serveur mis à jour sur Render
(étape 14, ligne « Le serveur »).

---

## Étape 10 — Garder le serveur éveillé (UptimeRobot)

Le serveur gratuit de Render **s'endort** après 15 minutes sans visite, et met ensuite jusqu'à une minute à se
réveiller : une famille qui ouvre l'application attendrait, et le serveur ne recevrait plus les positions des
bracelets. UptimeRobot le visite toutes les 5 minutes pour l'en empêcher, et t'envoie un courriel s'il tombe en
panne.

### 10.1 Créer le compte

1. Va sur **https://uptimerobot.com** > **Register for FREE** (s'inscrire gratuitement).
2. Remplis le formulaire, puis clique sur le lien du courriel de confirmation.

### 10.2 Créer la première sonde : le serveur

1. Clique sur **+ New monitor** (ou **Add New Monitor**).
2. **Monitor Type** : choisis **Keyword** (mot-clé).
3. **Friendly Name** (nom) : `FasoGuardian serveur`.
4. **URL** : `https://api.fasoguardian.ist-club.bf/actuator/health/liveness`
5. **Keyword** : `UP`. Choisis l'alerte quand le mot-clé **n'existe pas** (« Keyword not exists » / « Alert when
   keyword does not exist »).
6. **Monitoring Interval** : **5 minutes**.
7. **Alert Contacts** : coche ton adresse courriel.
8. Clique sur **Create Monitor**.

### 10.3 Créer les deux autres sondes

Recommence **+ New monitor**, type **HTTP(s)**, intervalle 5 minutes, ton courriel coché :
1. nom `FasoGuardian site`, URL `https://fasoguardian.ist-club.bf/` ;
2. nom `FasoGuardian console`, URL `https://console.fasoguardian.ist-club.bf/`.

✅ **Vérification de l'étape 10**
- ☐ Les trois sondes sont vertes (**Up**) après quelques minutes.
- ☐ Le lendemain, `https://api.fasoguardian.ist-club.bf/actuator/health/liveness` répond tout de suite.

---

## Étape 11 — Les essais finaux

### 11.1 Première connexion à la console

1. Ouvre `https://console.fasoguardian.ist-club.bf`.
2. Connecte-toi avec l'identifiant et le mot de passe de l'étape 2.4 (gestionnaire : « FasoGuardian – console
   admin »).
3. À cette première connexion, la console te demande d'activer la **double authentification**. Elle affiche un QR
   code et, juste en dessous, sous « Ou saisissez cette clé dans l'application », une **clé** : une longue suite de
   lettres et de chiffres. Tu n'as pas besoin de téléphone : les codes seront calculés sur ton ordinateur.
   1. Double-clique sur la clé pour la sélectionner, puis **Ctrl + C** pour la copier.
   2. Dans l'Explorateur de fichiers, ouvre le dossier **Bureau > FasoGuardian > Outils** et double-clique sur
      **Ajouter un compte console**. Une fenêtre noire s'ouvre.
   3. Elle demande ton identifiant : tape-le (par exemple `rachid.admin`), puis **Entrée**.
   4. Elle demande la clé : **clic droit** dans la fenêtre pour la coller, puis **Entrée**.
   5. La fenêtre affiche un **code à 6 chiffres** : tape-le dans la console et valide. Appuie sur une touche pour
      fermer la fenêtre.
   6. Enregistre aussi la clé dans ton gestionnaire de mots de passe (« FasoGuardian – clé double authentification
      admin ») : si l'ordinateur tombe en panne, c'est elle qui te permettra de refaire tes codes.

   Ensuite, à chaque connexion : double-clique sur **Code console** (même dossier) et tape le code affiché.

   **Si ça ne marche pas** : « Clé invalide » veut dire que la clé est mal recopiée (elle ne contient que des
   lettres de A à Z et des chiffres de 2 à 7) ; « Code incorrect » dans la console veut dire en général que
   l'horloge de l'ordinateur est fausse : Paramètres Windows > **Heure et langue** > **Synchroniser maintenant**.
4. **Sécurité** : sur Render > **Environment**, supprime les deux variables `FG_ADMIN_IDENTIFIANT` et
   `FG_ADMIN_MOT_DE_PASSE` (icône corbeille), puis **Save Changes** > **Save and deploy**. Elles ne servaient qu'à
   créer ton compte.

### 11.2 Inscription d'une famille

1. Sur ton téléphone, ouvre `https://fasoguardian.ist-club.bf/app/` et commence une inscription avec **ton**
   numéro.
2. L'application attend un code. Sur l'ordinateur, dans la console : menu **Messages à transmettre** >
   **Actualiser**. Le message avec le code apparaît.
3. Tape ce code dans l'application et termine l'inscription.
4. Recharge la page de l'application : tu dois rester connecté.

### 11.3 Un enfant de test

Dans l'application Parents, ajoute un enfant de test (prénom fictif) avec une photo, puis ouvre sa fiche : la photo
s'affiche.

### 11.4 Créer ton compte d'atelier (rôle SAV)

L'écran qui enregistre les bracelets est réservé au rôle **SAV** (service après-vente et atelier). Par sécurité,
un administrateur ne peut pas se donner lui-même des droits : tu crées donc un **second compte**, pour l'atelier.

1. Console (connecté en administrateur) > menu **Agents et rôles** > bouton **Ajouter un agent**.
2. **Identifiant** : par exemple `rachid.atelier`. **Mot de passe provisoire** : 12 caractères au moins (commande
   de l'étape 4.4), enregistré dans le gestionnaire sous **« FasoGuardian – console atelier »**.
3. **Rôles** : coche **SAV** seulement. Clique sur **Créer l'agent**.
4. Déconnecte-toi, puis reconnecte-toi avec `rachid.atelier`. Comme pour l'administrateur, la console demande
   d'activer la double authentification : copie la nouvelle clé, double-clique sur **Ajouter un compte console**,
   tape `rachid.atelier`, colle la clé, puis tape dans la console le code affiché.
5. Dans le menu, tu vois maintenant **Parc de bracelets**.

### 11.5 Enregistrer le bracelet d'essai au parc

Le faux bracelet `FG-DEV-0001` doit être inscrit au parc, comme un vrai.

1. Il lui faut une **clé publique**. Dans PowerShell (dans le dossier du projet), colle cette commande : elle en
   fabrique une et l'affiche (une longue ligne qui commence par `MFkw`) :

   ```powershell
   node -e "const c=require('crypto');console.log(c.generateKeyPairSync('ec',{namedCurve:'P-256'}).publicKey.export({type:'spki',format:'der'}).toString('base64'))"
   ```

2. Console (compte atelier) > **Parc de bracelets** > bouton **Enregistrer un bracelet** (en haut à droite). Une
   fenêtre s'ouvre. Remplis :
   - **Numéro gravé** : `FG-DEV-0001` ;
   - **IMEI du modem** : `490154203237518` (un numéro d'essai valide ; un vrai bracelet a le sien) ;
   - **Révision matérielle** : laisse **V1** ;
   - **Version du logiciel** : laisse `1.0.0` ;
   - **Clé publique du bracelet** : colle la ligne affichée à l'étape 1 ;
   - ne déplie pas « Bracelet à certificat ».
3. Clique sur **Ajouter au parc**.
4. La fenêtre affiche la **carte d'activation** : le **code d'appairage** (de la forme `K7QF-2M9P`) et le **jeton du
   QR**. ⚠️ Ils ne s'affichent **qu'une fois**. Clique sur **Copier les deux valeurs** et colle-les dans ton
   gestionnaire (« FasoGuardian – carte FG-DEV-0001 »). Puis **J'ai noté, terminer**.
5. Le bracelet apparaît dans la liste, à l'état **En stock**, et sa fiche s'ouvre à droite.

❌ **Si un message rouge apparaît** : « Le numéro de série a la forme FG-2291 » (numéro mal tapé), « L'IMEI compte
15 chiffres » (IMEI mal recopié), « La clé publique… n'est pas une clé EC » (ligne incomplète : recopie-la en
entier), « déjà au parc » (ce bracelet, cet IMEI ou cette clé sont déjà enregistrés).

### 11.6 Appairer le bracelet à l'enfant de test

1. Sur ton téléphone, dans l'application Parents, ouvre la fiche de l'enfant de test et choisis d'**associer un
   bracelet**.
2. Tape le **code d'appairage** noté en 11.5. Le bracelet est associé à l'enfant.

### 11.7 Un bracelet simulé qui envoie des positions

On fait parler le **faux bracelet**, lancé depuis ton ordinateur, au vrai relais EMQX.

1. Crée un fichier texte `C:\Users\rachi\bracelets.properties` (Bloc-notes > Fichier > Enregistrer sous, type
   « Tous les fichiers »), contenant **une seule ligne** :
   `FG-DEV-0001=` suivi du mot de passe « MQTT FG-DEV-0001 » de l'étape 4.4, sans espace.
2. Ouvre PowerShell dans le dossier du projet (étape 1.4), puis colle, **en remplaçant l'adresse EMQX** par la
   tienne (étape 4.3) :

   ```powershell
   java -jar simulator/target/fasoguardian-simulateur-0.1.0-SNAPSHOT.jar --broker=ssl://ab12cd34.ala.eu-central-1.emqxsl.com:8883 --mots-de-passe=C:\Users\rachi\bracelets.properties --bracelets=FG-DEV-0001 --intervalle=PT1M --duree=PT10M
   ```

3. Tu dois lire `1 bracelet(s) connecté(s) à ssl://...`. Le faux bracelet envoie une position chaque minute
   pendant 10 minutes.
4. Dans EMQX > **Overview**, le nombre de connexions passe à **2** (le serveur et le faux bracelet).
5. Dans l'application Parents, ouvre l'enfant de test : sa position apparaît sur la carte (elle se met à jour chaque
   minute). Dans la console, la fiche de `FG-DEV-0001` passe à l'état **Actif**.

❌ **Si tu lis** `L'utilisateur n'est pas autorisé à se connecter` : le mot de passe du fichier ne correspond pas au
compte `FG-DEV-0001` d'EMQX. **Si tu lis** `java n'est pas reconnu` ou que le fichier `.jar` est introuvable :
dis-le-moi, je le préparerai.

✅ **Vérification de l'étape 11**
- ☐ Connexion à la console avec double authentification ; variables `FG_ADMIN_…` supprimées de Render.
- ☐ Inscription terminée grâce au code transmis depuis la console.
- ☐ Compte atelier (rôle SAV) créé, avec sa double authentification.
- ☐ `FG-DEV-0001` enregistré au parc ; sa carte d'activation notée dans le gestionnaire.
- ☐ Bracelet appairé à l'enfant de test.
- ☐ Le bracelet simulé se connecte (EMQX affiche 2 connexions) et sa position apparaît dans l'application Parents.

---

## Étape 12 — Au quotidien : transmettre les codes aux familles

Pour ne rien payer, **aucun SMS ne part automatiquement**. Chaque message que la plateforme enverrait par SMS
(code d'inscription, code de connexion, invitation d'un second parent, avis aux contacts d'urgence) attend dans la
console. C'est toi (ou un administrateur) qui le transmets.

Comment faire, à chaque fois qu'une famille attend un code :
1. Console > menu **Messages à transmettre** > bouton **Actualiser**.
2. Sur le message concerné :
   - **Ouvrir dans WhatsApp** : WhatsApp s'ouvre sur le bon numéro, avec le texte déjà écrit ; il ne reste qu'à
     appuyer sur Envoyer ;
   - ou **Copier le texte**, pour l'envoyer autrement (SMS depuis ton téléphone, appel).
3. Clique ensuite sur **Marquer transmis** : le message passe en gris.

À savoir :
- Les codes expirent vite : transmets-les **aussitôt**.
- Les messages restent 48 heures. Un redémarrage du serveur les efface : la famille redemande simplement un code.
- Chaque ouverture de cet écran est notée dans le **journal d'audit** de la console.
- Plus tard, avec un budget SMS : on passera à l'envoi automatique par Brevo (déjà prêt dans le code ; je te
  guiderai).

---

## Étape 13 — Préparer un vrai bracelet (atelier)

À faire pour chaque carte FasoGuardian V1, avant de la remettre à une famille.

1. **Compte EMQX du bracelet** : fabrique un mot de passe (étape 4.4) et enregistre-le sous
   **« FasoGuardian – MQTT FG-XXXX »** (le numéro gravé). Puis EMQX > **Access Control** > **Authentication** >
   **Add** : **Username** = le numéro gravé (par exemple `FG-2291`), **Password** = ce mot de passe. Les règles de
   l'étape 4.6 s'appliquent toutes seules (grâce à `${username}`).
2. **Fichier de configuration du bracelet** : dans PowerShell, dans le dossier du projet, colle cette commande en
   remplaçant `FG-2291`, le mot de passe, l'adresse EMQX et les chemins des fichiers de clés (je te fournirai ces
   fichiers de clés pour chaque bracelet) :

   ```powershell
   python firmware/outils/provisionner.py --identifiant FG-2291 --autorite C:\Users\rachi\Desktop\FasoGuardian\EMQX\emqxsl-ca.crt --cle bracelet-FG-2291.key --mot-de-passe "LE_MOT_DE_PASSE" --cle-plateforme commandes-publique.pem --cle-publication ota-publique.pem --hote ab12cd34.ala.eu-central-1.emqxsl.com --port 8883 --apn internet --sortie config-FG-2291.bin
   ```

   Le programme affiche une **clé publique** (ligne « clé publique à enregistrer au parc ») : copie-la, elle sert à
   l'étape 6.
3. **Écriture dans la carte** : branche la sonde de programmation et lance la commande affichée par le programme
   (elle commence par `STM32_Programmer_CLI`).
4. **Supprime** ensuite le fichier `config-FG-2291.bin` : il contient le mot de passe et la clé du bracelet.
5. Allume le bracelet : dans EMQX > **Overview**, le nombre de connexions augmente d'une unité.
6. **Enregistrement au parc** : console (compte atelier) > **Parc de bracelets** > **Enregistrer un bracelet**,
   exactement comme en 11.5, avec le vrai numéro gravé, le vrai **IMEI** (15 chiffres, sur l'étiquette du module
   A7670E de la carte) et la clé publique de l'étape 2. Note la carte d'activation affichée.
7. **Carte d'activation** : imprime le **code d'appairage** sur la carte remise à la famille ; le QR gravé sur le
   bracelet ouvre `https://fasoguardian.ist-club.bf/q/` suivi du **jeton du QR**.
8. La famille associe le bracelet depuis l'application Parents avec ce code (comme en 11.6).

---

## Étape 14 — Faire une mise à jour plus tard

| Ce qui change | Ce qu'il faut faire |
|---|---|
| Le serveur | Demande-moi de pousser les modifications sur la branche `deploiement/o2switch-render`. Render reconstruit et redémarre tout seul (environ 15 minutes). Si la nouvelle version ne démarre pas, Render garde l'ancienne en service. |
| Le site, l'application Parents ou la console | Refais l'étape 9 en entier (fabriquer les archives, vider les dossiers, envoyer, extraire), puis la vérification 9.5. Les familles reçoivent la nouvelle version à la prochaine ouverture. |
| Les images d'aperçu des liens | Depuis `frontend`, lance `node ../communication/apercus-partage/generer.mjs`, puis refais l'étape 9. |
| Un réglage du serveur | Render > **Environment** > **Edit** > **Save and deploy**, puis mets à jour la note « FasoGuardian – variables Render ». |
| Les clés secrètes `FG_CLE_…` et `FG_JWT_SECRET` | **Ne jamais les changer.** Les données déjà enregistrées deviendraient illisibles. Si tu penses qu'une clé a fuité, préviens-moi : il existe une procédure sans perte. |
| Sauvegarde de la base | Une fois par semaine, demande-moi de faire une copie de la base (l'offre gratuite de Supabase ne garde pas d'historique téléchargeable). |

---

## Étape 15 — Limites de cette installation gratuite

- **Mémoire du serveur** : 512 Mo. Si Render redémarre souvent le serveur, il faudra passer à l'offre payante
  « Starter » de Render.
- **Base de données** : 500 Mo chez Supabase, largement assez pour le pilote.
- **Relais des bracelets** : environ une vingtaine d'appareils connectés en permanence avec le quota gratuit. Au-delà,
  le relais s'arrête (plafond à 0) : il faudra alors passer à une offre payante. Un relais EMQX sans **aucune**
  connexion pendant 30 jours est arrêté ; tant que le serveur tourne, il reste connecté.
- **Redémarrage du serveur** : pendant qu'il redémarre (mise à jour, panne), un message isolé d'un bracelet
  (par exemple une alerte) peut ne pas arriver. Les positions reprennent au cycle suivant. Évite donc les mises à
  jour pendant les essais sur le terrain.
- **SMS** : envoi à la main (étape 12), suffisant pour un pilote avec peu de familles, pas pour des alertes urgentes à
  grande échelle.
- **Protection** : la console est accessible depuis Internet (protégée par mot de passe et double authentification).
- **Surveillance** : seulement UptimeRobot ; les journaux de Render sont gardés 7 jours.

---

## Aide-mémoire : où retrouver chaque valeur

| Valeur | Où elle sert | Où la retrouver |
|---|---|---|
| Toutes les variables du serveur | Render > Environment | gestionnaire : « FasoGuardian – variables Render » |
| Mot de passe de la base | `FG_DB_PASSWORD` | gestionnaire : « FasoGuardian – mot de passe base Supabase » |
| Adresse de la base | `FG_DB_URL`, `FG_DB_USER` | Supabase > projet > **Connect** > **Session pooler** |
| Adresse du relais EMQX | `FG_MQTT_URL`, simulateur, bracelets | EMQX > déploiement > **Overview** > Connection Information ; gestionnaire |
| Mots de passe MQTT | serveur (`FG_MQTT_MOT_DE_PASSE`), simulateur, bracelets | gestionnaire : « FasoGuardian – MQTT … » |
| Certificat d'EMQX | bracelets réels | `Bureau\FasoGuardian\EMQX\emqxsl-ca.crt` ; EMQX > Overview > **CA Certificate** |
| Cible de l'adresse du serveur | Zone Editor d'o2switch | Render > **Settings** > **Custom Domains** |
| Mot de passe de la console | connexion à la console | gestionnaire : « FasoGuardian – console admin » |

### Ce que le code fait pour cette installation (pour l'équipe technique)

| Élément | Rôle |
|---|---|
| `frontend/tools/preparer-o2switch.mjs` (`npm run build:o2switch`) | construit les applications et produit les deux archives, avec leurs `.htaccess` (règles et en-têtes de sécurité repris du proxy nginx) et l'adresse de l'API posée dans les pages (`<meta name="fg-api">`) |
| `api/src/lib/origine-api.ts` | les applications envoient leurs appels `/api/…` à l'adresse lue dans la page (absente en développement : rien ne change) |
| `ConfigurationSecurite` (CORS) | le serveur n'accepte que les origines déclarées (`FG_ORIGINE_PARENTS`, `FG_ORIGINE_CONSOLE`) ; les routes de la console n'acceptent que la console |
| `SmsATransmettre` (`FG_SMS_ADAPTATEUR=manuel`) et l'écran « Messages à transmettre » | aucun envoi : les messages attendent 48 h en mémoire ; consultations journalisées |
| `SmsBrevo` (`FG_SMS_ADAPTATEUR=brevo`) | envoi réel par l'API de Brevo, quand le budget le permettra |
| `ConfigurationMqtt`, simulateur (`--mots-de-passe`), `provisionner.py` (`--mot-de-passe`), option `FG_OPTION_MOT_DE_PASSE` du bracelet | connexion au relais par identifiant et mot de passe (EMQX Serverless) en plus des certificats ; le certificat d'EMQX (DigiCert Global Root G2) est reconnu par Java sans fichier |
| `application.yml`, `backend/Dockerfile` | port fourni par Render, métriques fermées (`FG_ACTUATOR_EXPOSITION=health`), mémoire réglée pour 512 Mo |
| `infra/render/generer-variables.mjs` | fichier de variables pour Render, secrets neufs compris |
