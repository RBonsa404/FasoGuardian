// Icônes Android de l'application (lanceur classique et adaptatif), depuis le symbole de la marque.
// Lancer depuis frontend/ : node ../mobile/outils/icones.mjs
import { mkdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

const RACINE = join(import.meta.dirname, '..', '..');
const { chromium } = await import(pathToFileURL(join(RACINE, 'frontend', 'node_modules', '@playwright', 'test', 'index.mjs')).href);
const SYMBOLE = readFileSync(join(RACINE, 'mobile', 'assets', 'symbole.svg'), 'utf8');
const RES = join(RACINE, 'mobile', 'android', 'app', 'src', 'main', 'res');
const DENSITES = { mdpi: 1, hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4 };
const FOND = '#0A0E1A';

// Lanceur classique 48 dp : carré arrondi nuit, symbole au centre. Premier plan adaptatif 108 dp : symbole dans
// la zone sûre (66 dp), sur fond transparent ; le fond adaptatif est la couleur nuit (values/couleurs_icone.xml).
const page = (taille, mode) => `<!doctype html><html><body style="margin:0;width:${taille}px;height:${taille}px;background:transparent">
<div style="width:${taille}px;height:${taille}px;display:grid;place-items:center;${mode === 'classique' ? `background:${FOND};border-radius:${taille * 0.22}px` : ''}">
<div style="width:${taille * (mode === 'classique' ? 0.68 : 0.5)}px;height:${taille * (mode === 'classique' ? 0.68 : 0.5)}px">${SYMBOLE.replace('<svg ', '<svg width="100%" height="100%" ')}</div></div></body></html>`;

const navigateur = await chromium.launch();
const onglet = await navigateur.newPage();
for (const [nom, facteur] of Object.entries(DENSITES)) {
  const dossier = join(RES, `mipmap-${nom}`);
  mkdirSync(dossier, { recursive: true });
  for (const [fichier, taille, mode] of [['ic_launcher.png', 48 * facteur, 'classique'], ['ic_launcher_foreground.png', 108 * facteur, 'adaptatif']]) {
    await onglet.setViewportSize({ width: taille, height: taille });
    await onglet.setContent(page(taille, mode));
    await onglet.screenshot({ path: join(dossier, fichier), omitBackground: true });
  }
}
await navigateur.close();
console.log('icônes écrites dans', RES);
