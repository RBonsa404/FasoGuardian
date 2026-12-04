// Imprime les éléments de réponse en PDF A4 avec le Chromium de Playwright installé pour le frontend.
import { chromium } from '../../frontend/node_modules/@playwright/test/index.mjs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

const ICI = import.meta.dirname;
const navigateur = await chromium.launch();
const page = await navigateur.newPage();
await page.goto(pathToFileURL(join(ICI, 'elements-de-reponse.html')).href, { waitUntil: 'load' });
await page.pdf({ path: join(ICI, 'elements-de-reponse.pdf'), format: 'A4', printBackground: true, preferCSSPageSize: true });
await navigateur.close();
