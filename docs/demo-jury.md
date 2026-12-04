# Démonstration devant le jury — mode d'emploi

Ce guide explique comment préparer et jouer la démonstration de FasoGuardian : un enfant porte le bracelet, il est
enlevé devant son école, ses parents reçoivent l'alerte, récupèrent son dernier trajet, préparent le dossier pour la
police, et la police en accuse réception.

Tout tourne **sur ton ordinateur** (la version locale), sans Internet pour la plateforme : c'est la version la plus
sûre pour une démonstration. Seuls les fonds de carte viennent d'Internet.

## Les comptes

Mot de passe de **tous** les comptes parents : `soleil-de-ouaga-2026`

| Numéro à taper | À quoi il sert | Enfant |
|---|---|---|
| `70000011` | répétition 1 | Ali |
| `70000012` | répétition 2 | Fatim |
| `70000013` | **démonstration finale** (le jury) : n'y touche pas avant | Bachar |

Les trois comptes ont exactement le même décor : la maison et l'école à Tampouy, et la journée de trajet de l'enfant
(départ de la maison, arrêt en route, arrivée à l'école). Ce que tu répètes avec 70000011 ou 70000012 se passera
donc à l'identique avec 70000013.

Chaque compte ne sert **qu'une fois** : après un enlèvement et un signalement, il garde son dossier. Pour retrouver
trois comptes neufs, refais la partie 1 (environ 8 minutes).

Pour la police : console **http://localhost:4202**, identifiant `demo.fds`, mot de passe `demo-fasoguardian-2026`.

Bachar : sa fiche ne contient que son prénom, son nom et son quartier. Aucune photo, aucune information médicale,
aucun signe distinctif n'a été inventé. Sa date de naissance est une valeur de remplacement (« 5 ans ») : corrige-la
dans sa fiche si la famille te la donne.

---

## Partie 1 — Tout préparer (le matin de la démo, environ 10 minutes)

Fais cette partie **le jour même**, peu avant la démonstration : la journée de trajet de l'enfant est créée à l'heure
où tu lances les commandes.

### 1.1 Démarrer Docker
1. Appuie sur la touche **Windows**, tape `docker`, clique sur **Docker Desktop**.
2. Attends que la petite baleine, en bas à droite près de l'heure, ne bouge plus (environ 1 minute).

### 1.2 Ouvrir Git Bash au bon endroit
1. Touche **Windows**, tape `git bash`, clique sur **Git Bash**. Une fenêtre noire s'ouvre.
2. Copie cette ligne, colle-la dans Git Bash (clic droit > **Paste**), puis **Entrée** :
   ```bash
   cd /c/Users/rachi/Desktop/FasoGuardian/Code/fasoguardian/frontend
   ```
3. Colle cette ligne, puis **Entrée** (rien ne s'affiche, c'est normal) :
   ```bash
   export JAVA_HOME="/c/Program Files/Java/jdk-21.0.12"; export PATH="$JAVA_HOME/bin:$PATH"
   ```

### 1.3 Démarrer la plateforme
```bash
sh e2e/pile.sh demarrer
```
Attends 3 à 5 minutes. C'est prêt quand tu lis : `Pile prête : serveur 8080, parents 4201, console 4202, site 4203`.

### 1.4 Créer les comptes de démonstration
```bash
sh e2e/pile.sh demo
```
Attends la fin (environ 30 secondes), puis :
```bash
sh e2e/pile.sh jury
```
La fenêtre affiche les trois comptes, avec le numéro de bracelet et la page QR de chaque enfant. **Laisse cette
fenêtre Git Bash ouverte** : tu en auras besoin pendant la démo.

✅ **Vérification** : la dernière commande affiche `1 passed` puis la liste des trois comptes.

### 1.5 Préparer le navigateur (Chrome)

Ouvre une **fenêtre de navigation privée** de Chrome : **Ctrl + Maj + N**. Elle démarre propre, sans les restes
d'une démo précédente. Ouvre-y trois onglets (**Ctrl + T** pour un nouvel onglet) :

1. **Onglet 1 — L'application des parents** : `http://localhost:4201`
   - Appuie sur **F12** : un panneau s'ouvre à droite.
   - En haut de ce panneau, clique sur la petite icône **téléphone et tablette** (ou **Ctrl + Maj + M**) : la page
     prend la forme d'un téléphone.
   - Tu peux laisser le panneau F12 ouvert, ou le fermer avec **F12** : l'affichage téléphone reste.
2. **Onglet 2 — Les SMS** : `http://localhost:8080/api/v1/dev/sms`. Les codes envoyés « par SMS » s'affichent
   ici (sur la version locale, aucun vrai SMS ne part).
3. **Onglet 3 — La console de la police** : `http://localhost:4202`
   - Identifiant `demo.fds`, mot de passe `demo-fasoguardian-2026`, clique sur **Continuer**.
   - La console demande un code à 6 chiffres. Dans Git Bash, tape `sh e2e/pile.sh codes` et **Entrée** ; prends le
     code de la ligne `demo.fds` et tape-le dans la console.
   - Connecte-toi **avant** la démo : pendant la démo, l'onglet sera déjà prêt.

---

## Partie 2 — La démonstration (environ 6 minutes)

Les phrases en italique sont des idées de ce que tu peux dire. Pour la répétition, remplace `70000013` par
`70000011` ou `70000012`.

### Étape 1 — Le parent ouvre l'application
1. Onglet 1. Numéro mobile : `70000013`. Mot de passe : `soleil-de-ouaga-2026`. Clique sur **Se connecter**.
2. L'accueil montre où est l'enfant, la batterie de son bracelet et son réseau.

*« Voici l'application des parents de Bachar. Ce matin, Bachar est à l'école : on voit sa position, la batterie de
son bracelet. »*

3. Montre son trajet du jour : en bas, **Carte**, puis le bouton des trajets (ou Accueil > fiche de l'enfant >
   **Trajets**). On voit le départ de la maison, l'arrêt en route, l'arrivée à l'école.

### Étape 2 — L'enlèvement
1. Dans **Git Bash**, tape (sans appuyer sur Entrée tout de suite) :
   ```bash
   sh e2e/pile.sh enlevement 70000013
   ```
2. *« Devant l'école, un inconnu attrape Bachar. Bachar appuie trois secondes sur le bouton SOS de son bracelet. »*
   → Appuie sur **Entrée**.
3. La commande envoie le SOS, puis une position toutes les 5 secondes qui s'éloigne vers la route de Ouahigouya,
   comme dans une voiture, pendant une minute. À la fin, le bracelet est arraché.
4. Reviens à l'onglet 1 et appuie sur **F5** : l'alerte SOS apparaît en orange (sans F5, elle apparaît d'elle-même
   en moins de 30 secondes).

*« En quelques secondes, les parents reçoivent l'alerte, avec la position. »*

5. Ouvre l'alerte : la position du déclenchement sur la carte, les boutons pour appeler un proche et suivre en
   direct. Pendant que la commande tourne, ouvre **Voir en direct** : le point se déplace (appuie sur **F5** de
   temps en temps).
6. Quand Git Bash affiche `Bracelet arraché`, appuie sur **F5** : une alerte **Retrait non autorisé** apparaît.

*« Le ravisseur arrache le bracelet. Mais la plateforme a gardé tout son trajet. »*

### Étape 3 — Récupérer les derniers trajets
1. Ouvre les **Trajets** de l'enfant (comme à l'étape 1) : le chemin part de l'école et file vers le nord-ouest.
   Appuie sur le bouton **lecture** sous la carte pour rejouer le trajet.

*« Les parents voient exactement par où il est passé, et où le bracelet a été arraché. »*

### Étape 4 — Préparer le dossier pour la police
1. En bas, **Alertes**, puis le bouton **Signaler une disparition** (en bas de la liste).
2. Une fenêtre demande confirmation : clique sur **Signaler pour Bachar**, puis sur le lien **Signaler une
   disparition**.
3. L'écran **Préparer le dossier** résume ce qui sera remis : l'enfant, la dernière position, le trajet récent.
4. Clique sur **Confirmer par code SMS**. Va dans l'**onglet 2** (SMS), appuie sur **F5**, et prends le dernier
   code à 6 chiffres envoyé au `+22670000013`. Reviens à l'onglet 1 et tape-le.
5. Le **Dossier FG-SIG-000…** est prêt. Note sa référence (par exemple `FG-SIG-000001`).
6. Clique sur **Télécharger le PDF** et ouvre-le : fiche de l'enfant, dernière position connue, trajet des deux
   dernières heures avec les heures et les coordonnées.

*« En un geste, le dossier est prêt pour le commissariat : plus besoin de tout raconter de mémoire. »*

### Étape 5 — La police accuse réception
1. Onglet 3 (console, déjà connectée en `demo.fds`). Menu **Signalements**.
2. Dans **Référence du signalement**, tape la référence notée (`FG-SIG-000001`), clique sur **Retrouver**.
3. Clique sur **Accuser réception · agent demo.fds**. Le message « Les parents en ont été informés » s'affiche.
4. Reviens à l'onglet 1 et appuie sur **F5** : le dossier affiche **Accusé de réception reçu**.

*« La police confirme qu'elle a reçu le dossier. Les parents le voient tout de suite. »*

### Étape 6 — Si quelqu'un retrouve l'enfant
1. Ouvre un nouvel onglet avec l'adresse **page QR** affichée par `sh e2e/pile.sh jury` pour le compte 70000013
   (elle commence par `http://localhost:8080/q/`). Mets-la aussi en affichage téléphone (F12, icône téléphone).
2. C'est ce que voit un passant qui scanne le QR code gravé sur le bracelet : un bouton pour appeler la famille, les
   numéros d'urgence, sans le nom de l'enfant ni sa position.

*« Si un passant retrouve Bachar, il scanne le bracelet et appelle sa famille. Il ne voit ni son nom, ni sa
position. »*

---

## Partie 3 — Entre deux répétitions

- Après la répétition 1 (`70000011`), fais la répétition 2 avec `70000012` : pas besoin de tout relancer.
- Après les deux, pour retrouver trois comptes neufs : dans Git Bash, refais les commandes de **1.3** puis **1.4**
  (`demarrer`, `demo`, `jury`). Dans Chrome, ferme la fenêtre privée et rouvre-en une (1.5).
- Le jour de la démo, refais **toute la partie 1** une dernière fois, peu avant de passer : la journée de trajet
  aura des heures de la journée, et le compte 70000013 sera neuf.

## Si ça ne marche pas

| Ce que tu vois | Ce qu'il faut faire |
|---|---|
| `JAVA_HOME doit pointer sur un JDK 21` | refais l'étape 1.2, point 3 |
| `Cannot connect to the Docker daemon` | Docker n'est pas lancé : étape 1.1, puis recommence 1.3 |
| `ports are not available` | redémarre l'ordinateur, puis recommence à 1.1 |
| `jury` échoue avec « déjà inscrit » | les comptes existent déjà : refais 1.3 puis 1.4 |
| `jury` échoue avec « lancez demo avant jury » | lance `sh e2e/pile.sh demo` puis `sh e2e/pile.sh jury` |
| L'alerte n'apparaît pas | appuie sur **F5** dans l'onglet 1 |
| « Votre session a expiré » ou un ancien enfant s'affiche | ferme la fenêtre privée, rouvre-en une (Ctrl + Maj + N) |
| `Compte inconnu` après `enlevement` | vérifie le numéro (70000011, 70000012 ou 70000013) |
| Le code de la console est refusé | il change toutes les 30 secondes : relance `sh e2e/pile.sh codes` |
| La carte reste grise | les fonds de carte viennent d'Internet : vérifie la connexion |

Quand tout est fini : `sh e2e/pile.sh arreter` arrête la plateforme et efface les données de démonstration.
