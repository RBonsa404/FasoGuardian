// Codes à six chiffres de la console en ligne (double authentification), calculés sur le poste du porteur, à la place
// d'une application d'authentification sur téléphone. Même calcul (TOTP, RFC 6238, 30 s) que Google Authenticator.
//
//   node infra/codes-console.mjs ajouter <identifiant> <clé>   enregistre la clé affichée par la console à l'activation
//   node infra/codes-console.mjs                               affiche le code du moment de chaque compte enregistré
//   node infra/codes-console.mjs retirer <identifiant>         oublie un compte
//
// Les clés restent sur ce poste, hors du dépôt : %USERPROFILE%\.fasoguardian\codes-console.json. Quiconque lit ce
// fichier peut produire les codes : il ne doit jamais être copié, envoyé ni versionné.
import { createHmac } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { join } from 'node:path';

const DOSSIER = join(homedir(), '.fasoguardian');
const FICHIER = join(DOSSIER, 'codes-console.json');
const ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

const lire = () => (existsSync(FICHIER) ? JSON.parse(readFileSync(FICHIER, 'utf8')) : {});
const ecrire = (comptes) => {
  mkdirSync(DOSSIER, { recursive: true });
  writeFileSync(FICHIER, JSON.stringify(comptes, null, 2), { mode: 0o600 });
};

function code(secret, instant = Date.now()) {
  const bits = [...secret].map((c) => ALPHABET.indexOf(c).toString(2).padStart(5, '0')).join('');
  const cle = Buffer.from((bits.match(/.{8}/g) ?? []).map((o) => parseInt(o, 2)));
  const pas = Buffer.alloc(8);
  pas.writeBigUInt64BE(BigInt(Math.floor(instant / 30_000)));
  const sceau = createHmac('sha1', cle).update(pas).digest();
  const decalage = sceau[sceau.length - 1] & 0x0f;
  return String((sceau.readUInt32BE(decalage) & 0x7fffffff) % 1_000_000).padStart(6, '0');
}

let [commande, identifiant, ...reste] = process.argv.slice(2);
const comptes = lire();

if (commande === 'ajouter' && !identifiant) {
  // Lancé par double-clic (« Ajouter un compte console.cmd ») : on pose les deux questions.
  const { createInterface } = await import('node:readline');
  const lecteur = createInterface({ input: process.stdin });
  const lignes = lecteur[Symbol.asyncIterator]();
  const demander = async (texte) => {
    process.stdout.write(texte);
    return ((await lignes.next()).value ?? '').trim();
  };
  identifiant = await demander('Votre identifiant de console (par exemple rachid.admin) : ');
  reste = [await demander('Collez la clé affichée sous le QR code (clic droit pour coller), puis Entrée : ')];
  lecteur.close();
}

if (commande === 'ajouter') {
  // La console affiche la clé par groupes ; espaces et minuscules sont tolérés.
  const secret = reste.join('').replace(/[\s-]/g, '').toUpperCase().replace(/=+$/, '');
  if (!identifiant || !secret) {
    console.error('Usage : node infra/codes-console.mjs ajouter <identifiant> <clé affichée par la console>');
    process.exit(1);
  }
  if (secret.length < 16 || [...secret].some((c) => !ALPHABET.includes(c))) {
    console.error('Clé invalide : recopiez exactement la clé affichée sous le QR code (lettres A à Z et chiffres 2 à 7).');
    process.exit(1);
  }
  comptes[identifiant] = secret;
  ecrire(comptes);
  console.log(`Compte « ${identifiant} » enregistré dans ${FICHIER}.`);
} else if (commande === 'retirer') {
  delete comptes[identifiant];
  ecrire(comptes);
  console.log(`Compte « ${identifiant} » retiré.`);
} else if (commande !== undefined) {
  console.error('Commandes : ajouter <identifiant> <clé> | retirer <identifiant> | (rien) pour afficher les codes');
  process.exit(1);
}

const noms = Object.keys(comptes);
if (noms.length === 0) {
  console.log('Aucun compte enregistré. Commencez par : node infra/codes-console.mjs ajouter <identifiant> <clé>');
} else {
  const restantes = 30 - (Math.floor(Date.now() / 1000) % 30);
  console.log(`Codes valables encore ${restantes} s :`);
  for (const nom of noms) console.log(`  ${nom.padEnd(20)} ${comptes[nom] ? code(comptes[nom]) : ''}`);
}
