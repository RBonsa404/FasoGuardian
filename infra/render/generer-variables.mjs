// Prépare les variables du serveur FasoGuardian pour Render (bouton « Add from .env »), avec des secrets neufs.
// Usage : node infra/render/generer-variables.mjs [fichier de sortie]
//   Par défaut : variables-render.env dans le dossier personnel, HORS du dépôt. Le fichier contient des secrets :
//   le coller dans Render, en garder une copie dans le gestionnaire de mots de passe, puis le supprimer.
//   Les valeurs « A_REMPLIR » viennent des tableaux de bord (Supabase, EMQX) ou se choisissent (administrateur).
import { generateKeyPairSync, randomBytes } from 'node:crypto';
import { existsSync, writeFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { join, resolve } from 'node:path';

const DOMAINE = process.env.FG_DOMAINE || 'fasoguardian.ist-club.bf';
const DOMAINE_CONSOLE = process.env.FG_DOMAINE_CONSOLE || 'console.fasoguardian.ist-club.bf';
const sortie = resolve(process.argv[2] || join(homedir(), 'variables-render.env'));
if (existsSync(sortie)) throw new Error(`${sortie} existe déjà : le supprimer ou choisir un autre nom (pas d'écrasement de secrets)`);

const cle32 = () => randomBytes(32).toString('base64');
const hex32 = () => randomBytes(32).toString('hex');
/** Paire ECDSA P-256 : clé privée PKCS#8 DER en base64, clé publique en point brut base64url (VAPID). */
const paireEc = () => {
  const { privateKey, publicKey } = generateKeyPairSync('ec', { namedCurve: 'P-256' });
  const brut = publicKey.export({ format: 'der', type: 'spki' }).subarray(-65);
  return { privee: privateKey.export({ format: 'der', type: 'pkcs8' }).toString('base64'), publique: brut.toString('base64url') };
};
const push = paireEc();

const contenu = `# Variables du serveur FasoGuardian pour Render (Environment > Add from .env).
# Produit le ${new Date().toISOString().slice(0, 10)} par infra/render/generer-variables.mjs. CONTIENT DES SECRETS :
# ne jamais l'envoyer par message ni le placer dans le dépôt ; le supprimer une fois Render configuré.
# Remplacer chaque A_REMPLIR (valeur collée juste après le « = », sans espace ni guillemet).

# recette : en ligne sans exigence d'AIPD ; passer à prod quand l'analyse d'impact est validée (voir FG_AIPD_*).
SPRING_PROFILES_ACTIVE=recette
FG_ACTUATOR_EXPOSITION=health

# Base Supabase (Connect > Session pooler) : jdbc:postgresql://HOTE:5432/postgres?sslmode=require
FG_DB_URL=A_REMPLIR
# Utilisateur : postgres.<identifiant du projet>
FG_DB_USER=A_REMPLIR
FG_DB_PASSWORD=A_REMPLIR
# Offre gratuite de Supabase : peu de connexions simultanées.
SPRING_DATASOURCE_HIKARI_MAXIMUM_POOL_SIZE=5

# Adresses des applications (hébergement o2switch)
FG_ORIGINE_PARENTS=https://${DOMAINE}
FG_ORIGINE_CONSOLE=https://${DOMAINE_CONSOLE}
FG_URL_PARENTS=https://${DOMAINE}/app

# SMS : « manuel » = rien ne part ; les codes et avis attendent dans la console (Messages à transmettre),
# l'administrateur les transmet lui-même. Plus tard, envoi réel : FG_SMS_ADAPTATEUR=brevo et la clé ci-dessous.
FG_SMS_ADAPTATEUR=manuel
# FG_BREVO_CLE_API=
# FG_BREVO_EXPEDITEUR=FasoGuard

# Premier administrateur de la console (12 caractères au moins) : à retirer de Render après la première connexion
FG_ADMIN_IDENTIFIANT=A_REMPLIR
FG_ADMIN_MOT_DE_PASSE=A_REMPLIR

# Paiements : bac à sable tant que l'agrégateur mobile money n'est pas choisi
FG_PAIEMENTS_ADAPTATEUR=bac-a-sable
FG_PAIEMENTS_SECRET_WEBHOOK=${hex32()}
FG_OFFRE_D_ACCUEIL=INTERMEDIAIRE

# Notifications push (VAPID)
FG_PUSH_CLE_PUBLIQUE=${push.publique}
FG_PUSH_CLE_PRIVEE=${push.privee}
FG_PUSH_SUJET=https://${DOMAINE}

# Secrets générés (ne jamais les changer une fois des données enregistrées : elles deviendraient illisibles)
FG_JWT_SECRET=${cle32()}
FG_CLE_EMPREINTE=${cle32()}
FG_CLE_TELEPHONE=${cle32()}
FG_CLE_PIECE_KYC=${cle32()}
FG_CLE_SANTE=${cle32()}
FG_CLE_SECRET_MFA=${cle32()}
FG_CLE_IMEI=${cle32()}
FG_CLE_PROFIL_ENFANT=${cle32()}
FG_CLE_SIGNALEMENT=${cle32()}
FG_CLE_COMMANDES=${paireEc().privee}

# Broker MQTT des bracelets (EMQX Serverless, tutoriel étape 5) : ssl://<adresse relevée dans EMQX>:8883
FG_MQTT_URL=A_REMPLIR
FG_MQTT_UTILISATEUR=serveur-fasoguardian
# Mot de passe du compte serveur-fasoguardian créé dans EMQX
FG_MQTT_MOT_DE_PASSE=A_REMPLIR
`;
writeFileSync(sortie, contenu, { mode: 0o600 });
console.log(`Variables écrites dans ${sortie} (${contenu.match(/=A_REMPLIR$/gm).length} valeurs à compléter).`);
