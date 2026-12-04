// Images d'aperçu des liens partagés (WhatsApp, Facebook, LinkedIn, X…) : 1200 × 630, une par espace.
// Lancer depuis frontend/ : node ../communication/apercus-partage/generer.mjs
// Sortie : frontend/projects/site/public/partage/*.jpg (servies par le site, adresses absolues dans les pages).
import { readFileSync, mkdirSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

const ICI = import.meta.dirname;
const RACINE = join(ICI, '..', '..');
const FRONTEND = join(RACINE, 'frontend');
const { chromium } = await import(pathToFileURL(join(FRONTEND, 'node_modules', '@playwright', 'test', 'index.mjs')).href);
const SORTIE = join(FRONTEND, 'projects', 'site', 'public', 'partage');
mkdirSync(SORTIE, { recursive: true });

const b64 = (fichier, type) => `data:${type};base64,${readFileSync(fichier).toString('base64')}`;
const polices = join(FRONTEND, 'node_modules', '@fontsource-variable');
const SORA = b64(join(polices, 'sora', 'files', 'sora-latin-wght-normal.woff2'), 'font/woff2');
const INTER = b64(join(polices, 'inter', 'files', 'inter-latin-wght-normal.woff2'), 'font/woff2');
const LOGO = readFileSync(join(FRONTEND, 'projects', 'ui', 'assets', 'logo', 'logo-sombre.svg'), 'utf8');
const SYMBOLE = readFileSync(join(FRONTEND, 'projects', 'ui', 'assets', 'logo', 'symbole.svg'), 'utf8');
const CAPTURES = join(RACINE, 'communication', 'video-plateforme', 'captures');
const BRACELET = b64(join(CAPTURES, 'bracelet', 'tour-018.png'), 'image/png');
const ACCUEIL = b64(join(CAPTURES, 'p1-accueil.png'), 'image/png');

const visuels = {
  bracelet: `<img class="bracelet" src="${BRACELET}" alt="">`,
  telephone: `<div class="telephone"><img src="${ACCUEIL}" alt=""></div>`,
  symbole: `<div class="symbole">${SYMBOLE}</div>`,
};

const CARTES = [
  { fichier: 'site', surtitre: 'Bracelet connecté pour enfants', titre: 'Identifier,<br>localiser,<br>alerter.',
    texte: 'Le bracelet qui protège les enfants au Burkina Faso.', visuel: 'bracelet' },
  { fichier: 'parents', surtitre: 'Application des parents', titre: 'Votre enfant,<br>en un coup d’œil.',
    texte: 'Position, zones de sécurité et alertes SOS en temps réel.', visuel: 'telephone' },
  { fichier: 'console', surtitre: 'Console interne', titre: 'Espace des agents',
    texte: 'Accès réservé aux agents habilités, avec double authentification.', visuel: 'symbole' },
  { fichier: 'qr', surtitre: 'Bracelet FasoGuardian', titre: 'Vous avez trouvé<br>un enfant ?',
    texte: 'Ouvrez la page pour prévenir sa famille ou appeler les secours.', visuel: 'symbole' },
];

const page = (c) => `<!doctype html><html lang="fr"><head><meta charset="utf-8"><style>
@font-face { font-family: Sora; src: url(${SORA}) format('woff2'); font-weight: 100 900; }
@font-face { font-family: Inter; src: url(${INTER}) format('woff2'); font-weight: 100 900; }
* { margin: 0; box-sizing: border-box; }
html, body { width: 1200px; height: 630px; overflow: hidden; }
body { background: #0A0E1A; color: #F3F5FA; font-family: Inter, sans-serif; position: relative; }
.halo { position: absolute; inset: 0; background:
  radial-gradient(45% 70% at 80% 45%, rgba(47,168,255,.26), transparent 70%),
  radial-gradient(40% 60% at 10% 100%, rgba(36,91,174,.30), transparent 70%); }
.grille { position: absolute; inset: 0; opacity: .07; background-image:
  linear-gradient(#fff 1px, transparent 1px), linear-gradient(90deg, #fff 1px, transparent 1px); background-size: 48px 48px; }
.texte { position: absolute; left: 72px; top: 64px; bottom: 64px; width: 640px; display: flex; flex-direction: column; }
.logo svg { height: 48px; width: auto; }
.surtitre { margin-top: auto; font-size: 22px; font-weight: 600; letter-spacing: .08em; text-transform: uppercase; color: #2FA8FF; }
h1 { margin-top: 14px; font-family: Sora, sans-serif; font-weight: 700; font-size: 62px; line-height: 1.06; letter-spacing: -.02em; }
p { margin-top: 22px; font-size: 26px; line-height: 1.35; color: #AEB7CC; max-width: 560px; }
.bande { position: absolute; left: 0; right: 0; bottom: 0; height: 8px; background: linear-gradient(90deg, #245BAE, #2FA8FF); }
.bracelet { position: absolute; right: 40px; top: -40px; height: 720px; filter: drop-shadow(0 30px 60px rgba(0,0,0,.55)); }
.telephone { position: absolute; right: 110px; top: 70px; width: 300px; height: 650px; border-radius: 44px; padding: 10px;
  background: #1A2139; border: 2px solid #323C5C; box-shadow: 0 30px 80px rgba(0,0,0,.6); transform: rotate(-4deg); }
.telephone img { width: 100%; height: 100%; object-fit: cover; object-position: top; border-radius: 34px; display: block; }
.symbole { position: absolute; right: 120px; top: 135px; width: 340px; height: 360px; display: grid; place-items: center;
  filter: drop-shadow(0 30px 60px rgba(0,0,0,.5)); }
.symbole svg { width: 100%; height: 100%; }
</style></head><body><div class="halo"></div><div class="grille"></div>${visuels[c.visuel]}
<div class="texte"><div class="logo">${LOGO}</div><div class="surtitre">${c.surtitre}</div><h1>${c.titre}</h1><p>${c.texte}</p></div>
<div class="bande"></div></body></html>`;

const navigateur = await chromium.launch();
const onglet = await navigateur.newPage({ viewport: { width: 1200, height: 630 } });
for (const carte of CARTES) {
  await onglet.setContent(page(carte));
  await onglet.evaluate(() => document.fonts.ready);
  await onglet.screenshot({ path: join(SORTIE, `${carte.fichier}.jpg`), type: 'jpeg', quality: 88 });
  console.log(`partage/${carte.fichier}.jpg`);
}
await navigateur.close();
