// Présentation du jury : photographie chaque diapositive de diapos.html (charte de l'application, polices Sora et Inter
// embarquées dans l'image, donc identiques sur n'importe quel ordinateur) et les assemble en PowerPoint, avec le texte
// du pitch (../pitch.md) dans les notes de l'orateur. Produit aussi le pitch en PDF, à apprendre par cœur.
// Usage : node communication/quinzaine/presentation/generer.mjs   (pptxgenjs : PPTXGENJS=<chemin du module>)
// Les rendus 3D et captures de la démonstration sont lus dans FG_DONNEES (D:/fg-video), servi sous /d/.
import { createRequire } from 'node:module';
import { createReadStream, existsSync, mkdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { extname, join, normalize } from 'node:path';

const ICI = import.meta.dirname;
const RACINE = join(ICI, '../../..');
const FRONTEND = join(RACINE, 'frontend');
const SORTIE = join(ICI, 'sortie');
mkdirSync(join(SORTIE, 'diapos'), { recursive: true });

const RACINES = {
  '/d/': process.env.FG_DONNEES ?? 'D:/fg-video',
  '/polices/': join(FRONTEND, 'node_modules/@fontsource-variable'),
  '/icones/': join(FRONTEND, 'projects/ui/assets/icones'),
  '/logo/': join(FRONTEND, 'projects/ui/assets/logo'),
  '/': ICI,
};
const TYPES = { '.html': 'text/html; charset=utf-8', '.png': 'image/png', '.jpg': 'image/jpeg', '.svg': 'image/svg+xml', '.woff2': 'font/woff2' };
const serveur = createServer((req, res) => {
  const chemin = decodeURIComponent(new URL(req.url, 'http://x').pathname);
  const [prefixe, racine] = Object.entries(RACINES).find(([p]) => chemin.startsWith(p));
  const fichier = normalize(join(racine, chemin.slice(prefixe.length)));
  if (!fichier.startsWith(normalize(racine)) || !existsSync(fichier) || statSync(fichier).isDirectory()) {
    res.writeHead(404).end();
    return;
  }
  res.writeHead(200, { 'content-type': TYPES[extname(fichier)] ?? 'application/octet-stream' });
  createReadStream(fichier).pipe(res);
});
await new Promise((r) => serveur.listen(0, '127.0.0.1', r));
const base = `http://127.0.0.1:${serveur.address().port}`;

// ---------------------------------------------------------------- Pitch : une partie par diapositive
const pitch = readFileSync(join(ICI, '../pitch.md'), 'utf8');
const corps = pitch.split('\n---\n')[0];
const parties = [...corps.matchAll(/^## (\d+) · (.+)\n([\s\S]*?)(?=^## |\s*$(?![\s\S]))/gm)].map((m) => ({
  n: Number(m[1]), titre: m[2].trim(), texte: m[3].trim(),
}));
const sources = pitch.split('\n---\n')[1] ?? '';

// ---------------------------------------------------------------- Captures des diapositives
const { chromium } = await import('../../../frontend/node_modules/@playwright/test/index.mjs');
const nav = await chromium.launch();
const page = await nav.newPage({ viewport: { width: 1920, height: 1080 } });
const erreurs = [];
page.on('response', (r) => r.status() >= 400 && erreurs.push(`${r.status()} ${r.url()}`));
await page.goto(`${base}/diapos.html`);
const total = await page.locator('section.diapo').count();
const images = [];
for (let i = 1; i <= total; i++) {
  await page.goto(`${base}/diapos.html?d=${i}`);
  await page.waitForLoadState('networkidle');
  await page.evaluate(() => document.fonts.ready);
  const chemin = join(SORTIE, 'diapos', `diapo-${String(i).padStart(2, '0')}.png`);
  await page.screenshot({ path: chemin });
  images.push(chemin);
}
if (erreurs.length) throw new Error(`Ressources manquantes : ${[...new Set(erreurs)].join(' ; ')}`);
if (parties.length !== total) throw new Error(`${total} diapositives mais ${parties.length} parties dans pitch.md`);

// ---------------------------------------------------------------- PowerPoint
const require = createRequire(import.meta.url);
const PptxGenJS = require(process.env.PPTXGENJS ?? 'pptxgenjs');
const pres = new PptxGenJS();
pres.layout = 'LAYOUT_16x9';
pres.author = 'Collectif Dedsec';
pres.company = 'Collectif Dedsec';
pres.title = 'FasoGuardian — présentation au jury';
const sansCrochets = (t) => t.replace(/\*\*/g, '');
images.forEach((img, k) => {
  const s = pres.addSlide();
  s.background = { color: '070B14' };
  s.addImage({ path: img, x: 0, y: 0, w: 10, h: 5.625, altText: `Diapositive ${k + 1} : ${parties[k].titre}` });
  s.addNotes(sansCrochets(parties[k].texte).replace(/\n(?!\n)/g, ' '));
});
const pptx = join(SORTIE, 'FasoGuardian-presentation-jury-v2.pptx');
await pres.writeFile({ fileName: pptx });

// ---------------------------------------------------------------- Pitch en PDF (à apprendre par cœur)
const md = (t) => t
  .replace(/&/g, '&amp;').replace(/</g, '&lt;')
  .replace(/\*\*(.+?)\*\*/g, '<b>$1</b>')
  .replace(/\[(.+?)\]/g, '<span class="jeu">$1</span>')
  .split(/\n\s*\n/).map((p) => `<p>${p.replace(/\n/g, ' ')}</p>`).join('');
const html = `<!doctype html><html lang="fr"><head><meta charset="utf-8"><style>
@font-face { font-family: Sora; src: url(${base}/polices/sora/files/sora-latin-wght-normal.woff2) format('woff2'); font-weight: 100 900; }
@font-face { font-family: Inter; src: url(${base}/polices/inter/files/inter-latin-wght-normal.woff2) format('woff2'); font-weight: 100 900; }
@page { size: A4; margin: 16mm 18mm; }
@page :first { margin-top: 0; }
body { font: 400 13.5pt/1.55 Inter, sans-serif; color: #111827; }
.entete { display: flex; justify-content: space-between; align-items: center; background: #070B14; color: #F3F5FA;
  margin: 0 -18mm 8mm; padding: 9mm 18mm; }
.entete img { height: 34px; }
.entete div { font: 600 10pt/1.4 Inter, sans-serif; color: #A9B1C7; text-align: right; }
h1 { font: 700 22pt/1.15 Sora, sans-serif; letter-spacing: -.02em; margin: 0 0 3mm; color: #123C7A; }
.duree { font-size: 10.5pt; color: #4B5563; margin-bottom: 6mm; }
section { break-inside: avoid; margin: 0 0 5mm; padding: 4mm 5mm; border-radius: 3mm; background: #F5F7FB; }
h2 { font: 700 12pt/1.2 Sora, sans-serif; margin: 0 0 2mm; color: #245BAE; }
h2 span { display: inline-block; min-width: 7mm; color: #FF9F1C; }
p { margin: 0 0 2.2mm; }
b { color: #C42B3B; }
.jeu { font: italic 500 11pt/1.4 Inter, sans-serif; color: #6B7280; }
.sources { font-size: 9.5pt; color: #4B5563; background: none; border-top: 1px solid #D1D5DB; border-radius: 0; }
.sources li { margin: 0 0 1.5mm; }
</style></head><body>
<div class="entete"><img src="${base}/logo/logo-sombre.svg"><div>Pitch · Quinzaine de l'innovation<br>Samedi 5 décembre 2026</div></div>
<h1>Le pitch, mot pour mot</h1>
<div class="duree">Environ 3 minutes, une partie par diapositive. Les indications en gris italique se jouent, elles ne se disent pas.</div>
${parties.map((p) => `<section><h2><span>${p.n}</span>${p.titre}</h2>${md(p.texte)}</section>`).join('\n')}
<section class="sources"><h2>Si le jury demande d'où viennent les chiffres</h2><ul>${
  sources.replace(/\r?\n {2,}/g, ' ').split('\n').filter((l) => l.startsWith('- ')).map((l) => `<li>${md(l.slice(2)).replace(/<\/?p>/g, '')}</li>`).join('')
}</ul></section>
</body></html>`;
writeFileSync(join(SORTIE, 'pitch.html'), html);
const doc = await nav.newPage();
await doc.goto(`${base}/sortie/pitch.html`, { waitUntil: 'networkidle' });
await doc.evaluate(() => document.fonts.ready);
const pdf = join(SORTIE, 'FasoGuardian-pitch.pdf');
await doc.pdf({ path: pdf, format: 'A4', printBackground: true, preferCSSPageSize: true });

await nav.close();
serveur.close();
console.log(`${total} diapositives\n${pptx}\n${pdf}`);
