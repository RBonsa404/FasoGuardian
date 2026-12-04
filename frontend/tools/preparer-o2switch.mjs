// Prépare les applications construites pour un hébergement Apache (o2switch), l'API tournant ailleurs (Render).
// Transpose les règles du proxy nginx (infra/nginx, ADR 0040) en fichiers .htaccess et pose l'adresse de l'API
// dans les pages. À lancer après « npm run build:tout » (ou via « npm run build:o2switch »).
//
// Variables (valeurs par défaut entre parenthèses) :
//   FG_DOMAINE          site public et application Parents   (fasoguardian.ist-club.bf)
//   FG_DOMAINE_CONSOLE  console des agents                    (console.fasoguardian.ist-club.bf)
//   FG_DOMAINE_API      serveur d'application                 (api.fasoguardian.ist-club.bf)
//   FG_ANDROID_PAQUET, FG_ANDROID_EMPREINTE  lien de l'application Android (facultatif)
//
// Sortie : dist/o2switch/<FG_DOMAINE>/ et dist/o2switch/<FG_DOMAINE_CONSOLE>/, chacun avec son archive .zip,
// à extraire dans le dossier du (sous-)domaine sur o2switch.
import { spawnSync } from 'node:child_process';
import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const DOMAINE = process.env.FG_DOMAINE || 'fasoguardian.ist-club.bf';
const DOMAINE_CONSOLE = process.env.FG_DOMAINE_CONSOLE || 'console.fasoguardian.ist-club.bf';
const API = `https://${process.env.FG_DOMAINE_API || 'api.fasoguardian.ist-club.bf'}`;
const PAQUET = process.env.FG_ANDROID_PAQUET || 'bf.fasoguardian.parents';
const EMPREINTE = (process.env.FG_ANDROID_EMPREINTE || '').trim();

const DIST = join(dirname(fileURLToPath(import.meta.url)), '..', 'dist');
const SORTIE = join(DIST, 'o2switch');
const source = (app) => {
  const dossier = join(DIST, app, 'browser');
  if (!existsSync(join(dossier, 'index.html'))) throw new Error(`${dossier}/index.html absent : lancer « npm run build:tout » d'abord`);
  return dossier;
};

/** Pose l'adresse de l'API dans une page d'entrée (lue par ORIGINE_API, bibliothèque api). */
function poserApi(page) {
  const html = readFileSync(page, 'utf8');
  if (html.includes('name="fg-api"')) return;
  const balise = `<meta name="fg-api" content="${API}">`;
  if (!/<meta charset="utf-8" ?\/?>/i.test(html)) throw new Error(`${page} : balise charset introuvable`);
  writeFileSync(page, html.replace(/(<meta charset="utf-8" ?\/?>)/i, `$1\n    ${balise}`));
}

// En-têtes posés sur toute réponse (infra/nginx/entetes/communs.conf).
const COMMUNS = `  Header always set Strict-Transport-Security "max-age=63072000; includeSubDomains"
  Header always set X-Content-Type-Options "nosniff"
  Header always set Referrer-Policy "no-referrer"
  Header always set X-Frame-Options "DENY"
  Header always set Cross-Origin-Opener-Policy "same-origin"
  Header always set Cross-Origin-Resource-Policy "same-origin"`;

const CSP = {
  site: "default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; connect-src 'self'; font-src 'self'; object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'none'",
  parents: `default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob: https://tile.openstreetmap.org; connect-src 'self' ${API}; font-src 'self'; worker-src 'self'; manifest-src 'self'; object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'none'`,
  console: `default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; frame-src blob:; connect-src 'self' ${API}; font-src 'self'; object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'none'`,
};

const CACHE = (sansCache) => `  <FilesMatch "${sansCache}">
    Header set Cache-Control "no-cache"
  </FilesMatch>
  <FilesMatch "-[A-Za-z0-9_-]{8}\\.(js|css)$">
    Header set Cache-Control "public, max-age=31536000, immutable"
  </FilesMatch>`;

const ENTETE = (role) => `# ${role} — fichier produit par frontend/tools/preparer-o2switch.mjs (règles reprises de infra/nginx, ADR 0040).`;

const htaccessSite = `${ENTETE(`Domaine ${DOMAINE} : site prérendu à la racine, application Parents sous /app/`)}
Options -Indexes
DirectoryIndex index.html
DirectorySlash Off
AddDefaultCharset utf-8
AddType application/manifest+json .webmanifest

<IfModule mod_rewrite.c>
  RewriteEngine On
  RewriteBase /

  # Certificats (AutoSSL) et outils de l'hébergeur : jamais redirigés.
  RewriteRule ^\\.well-known/ - [L]
  RewriteRule ^(webmail|cpanel|webdisk)(/|$) - [L]

  # Adresse unique : HTTPS, sans www.
  RewriteCond %{HTTPS} !=on [OR]
  RewriteCond %{HTTP_HOST} ^www\\. [NC]
  RewriteRule ^ https://${DOMAINE}%{REQUEST_URI} [R=301,L]

  # Page publique du QR gravé sur le bracelet : rendue par le serveur d'application.
  RewriteRule ^q/(.*)$ ${API}/q/$1 [R=302,L]
  # API : servie par le serveur d'application sur son propre nom.
  RewriteRule ^api/(.*)$ ${API}/api/$1 [R=307,L]

  # Application Parents : /app sans barre finale.
  RewriteRule ^app$ /app/ [R=301,L]

  # Site prérendu : fichier existant, sinon dossier/index.html.
  RewriteRule ^$ index.html [L]
  RewriteCond %{REQUEST_FILENAME} -f
  RewriteRule ^ - [L]
  RewriteCond %{DOCUMENT_ROOT}/$1/index.html -f
  RewriteRule ^(.+?)/?$ $1/index.html [L]
</IfModule>

<IfModule mod_headers.c>
${COMMUNS}
  Header always set Permissions-Policy "geolocation=(), camera=(), microphone=()"
  Header always set Content-Security-Policy "${CSP.site}"
${CACHE('\\.html$|^theme\\.js$')}
</IfModule>

<IfModule mod_deflate.c>
  AddOutputFilterByType DEFLATE text/html text/plain text/css application/javascript text/javascript application/json application/manifest+json image/svg+xml
</IfModule>
`;

// Règles propres au dossier app/ : elles remplacent celles de la racine pour cette partie du site.
const htaccessParents = `${ENTETE('Application Parents (PWA) sous /app/')}
Options -Indexes
DirectoryIndex index.html
# /app sans barre finale : redirigé vers /app/ par Apache (la racine coupe ce comportement pour le site).
DirectorySlash On
AddType application/manifest+json .webmanifest

<IfModule mod_rewrite.c>
  RewriteEngine On
  RewriteBase /app/
  # Ces règles remplacent celles de la racine pour app/ : le passage en HTTPS est donc repris ici.
  RewriteCond %{HTTPS} !=on [OR]
  RewriteCond %{HTTP_HOST} ^www\\. [NC]
  RewriteRule ^ https://${DOMAINE}%{REQUEST_URI} [R=301,L]
  RewriteCond %{REQUEST_FILENAME} -f
  RewriteRule ^ - [L]
  RewriteRule ^ index.html [L]
</IfModule>

<IfModule mod_headers.c>
${COMMUNS}
  Header always set Permissions-Policy "geolocation=(), camera=(self), microphone=()"
  Header always set Content-Security-Policy "${CSP.parents}"
  # L'entrée, le service worker et le manifeste ne se gardent jamais : une mise en ligne est prise aussitôt.
${CACHE('^(index\\.html|sw\\.js|manifest\\.webmanifest|precache\\.json|theme\\.js)$')}
</IfModule>
`;

const htaccessConsole = `${ENTETE(`Console des agents sur ${DOMAINE_CONSOLE}`)}
Options -Indexes
DirectoryIndex index.html
AddDefaultCharset utf-8

<IfModule mod_rewrite.c>
  RewriteEngine On
  RewriteBase /
  RewriteRule ^\\.well-known/ - [L]
  RewriteRule ^(webmail|cpanel|webdisk)(/|$) - [L]
  RewriteCond %{HTTPS} !=on
  RewriteRule ^ https://${DOMAINE_CONSOLE}%{REQUEST_URI} [R=301,L]
  RewriteCond %{REQUEST_FILENAME} -f
  RewriteRule ^ - [L]
  RewriteRule ^ index.html [L]
</IfModule>

<IfModule mod_headers.c>
${COMMUNS}
  Header always set Permissions-Policy "geolocation=(), camera=(), microphone=()"
  Header always set Content-Security-Policy "${CSP.console}"
  Header always set X-Robots-Tag "noindex, nofollow"
${CACHE('^(index\\.html|theme\\.js)$')}
</IfModule>
`;

rmSync(SORTIE, { recursive: true, force: true });

// 1. Domaine public : site à la racine, Parents sous app/.
const publique = join(SORTIE, DOMAINE);
cpSync(source('site'), publique, { recursive: true });
cpSync(source('parents'), join(publique, 'app'), { recursive: true });
poserApi(join(publique, 'app', 'index.html'));
const sw = join(publique, 'app', 'sw.js');
const codeSw = readFileSync(sw, 'utf8');
if (!codeSw.includes("const API = '';")) throw new Error("sw.js : la constante « const API = ''; » est introuvable");
writeFileSync(sw, codeSw.replace("const API = '';", `const API = '${API}';`));
writeFileSync(join(publique, '.htaccess'), htaccessSite);
writeFileSync(join(publique, 'app', '.htaccess'), htaccessParents);
if (EMPREINTE) {
  mkdirSync(join(publique, '.well-known'), { recursive: true });
  writeFileSync(join(publique, '.well-known', 'assetlinks.json'), JSON.stringify([{ relation: ['delegate_permission/common.handle_all_urls'],
    target: { namespace: 'android_app', package_name: PAQUET, sha256_cert_fingerprints: [EMPREINTE] } }]));
}

// 2. Console.
const console_ = join(SORTIE, DOMAINE_CONSOLE);
cpSync(source('console'), console_, { recursive: true });
poserApi(join(console_, 'index.html'));
writeFileSync(join(console_, '.htaccess'), htaccessConsole);
writeFileSync(join(console_, 'robots.txt'), 'User-agent: *\nDisallow: /\n');

// 3. Aperçus des liens partagés : les pages portent les adresses par défaut ; on les adapte aux domaines choisis.
function adapterDomaines(dossier) {
  for (const entree of readdirSync(dossier, { withFileTypes: true, recursive: true })) {
    if (!entree.isFile() || !entree.name.endsWith('.html')) continue;
    const page = join(entree.parentPath, entree.name);
    const html = readFileSync(page, 'utf8');
    const adapte = html.replaceAll('https://console.fasoguardian.ist-club.bf', `https://${DOMAINE_CONSOLE}`)
      .replaceAll('https://fasoguardian.ist-club.bf', `https://${DOMAINE}`);
    if (adapte !== html) writeFileSync(page, adapte);
  }
}
if (DOMAINE !== 'fasoguardian.ist-club.bf' || DOMAINE_CONSOLE !== 'console.fasoguardian.ist-club.bf') {
  adapterDomaines(publique);
  adapterDomaines(console_);
}

// 4. Archives à charger dans le gestionnaire de fichiers de cPanel (fichiers cachés compris).
for (const dossier of [publique, console_]) {
  const zip = spawnSync('python', ['-c', `import os,sys,zipfile
src,dst=sys.argv[1],sys.argv[2]
with zipfile.ZipFile(dst,'w',zipfile.ZIP_DEFLATED) as z:
    for r,_,fs in os.walk(src):
        for f in fs:
            p=os.path.join(r,f); z.write(p,os.path.relpath(p,src).replace(os.sep,'/'))`, dossier, `${dossier}.zip`], { stdio: 'inherit' });
  if (zip.status !== 0) console.warn(`archive non créée pour ${dossier} (Python absent ?) : compresser le contenu du dossier à la main`);
}
console.log(`o2switch : ${publique}${EMPREINTE ? '' : ' (sans assetlinks.json : FG_ANDROID_EMPREINTE vide)'}`);
console.log(`o2switch : ${console_}`);
console.log(`API attendue sur ${API}`);
