// Scénario d'enlèvement joué en direct pendant la démonstration du jury : `sh e2e/pile.sh enlevement 70000013`.
// Le bracelet de l'enfant (MQTT, TLS mutuel, comme le bracelet réel) émet un SOS devant l'école, puis une position
// toutes les 5 secondes qui s'éloigne vers le nord-ouest (route de Ouahigouya), comme dans un véhicule ; à la fin,
// le bracelet est arraché (alerte de retrait). Données fictives : seule la pile locale est touchée.
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';

const FRONTEND = join(import.meta.dirname, '..', '..');
const RACINE = join(FRONTEND, '..');
const jury = JSON.parse(readFileSync(join(FRONTEND, 'e2e', '.etat', 'jury.json'), 'utf8'));
const cible = process.argv[2] ?? '';
const compte = jury.comptes.find((c) => c.telephone === cible.replace(/\s/g, '') || c.bracelet === cible);
if (!compte) {
  console.error(`Compte inconnu : ${cible}. Comptes : ${jury.comptes.map((c) => `${c.telephone} (${c.enfant})`).join(', ')}`);
  process.exit(1);
}
const PAUSE_S = Number(process.env.FG_PAUSE ?? 5);

function emettre(flux, corps) {
  execFileSync('sh', [join(RACINE, 'infra', 'generer-certificats-dev.sh'), compte.bracelet], { stdio: 'ignore' });
  const c = '/mosquitto/certs';
  execFileSync('docker', ['exec', 'fasoguardian-mosquitto-1', 'mosquitto_pub', '-h', 'localhost', '-p', '8883', '-q', '1',
    '-i', `${compte.bracelet}-demo`, '--cafile', `${c}/ca.crt`, '--cert', `${c}/bracelet-${compte.bracelet}.crt`,
    '--key', `${c}/bracelet-${compte.bracelet}.key`, '-t', `fg/${compte.bracelet}/${flux}`, '-m', JSON.stringify(corps)],
  { stdio: 'ignore', env: { ...process.env, MSYS_NO_PATHCONV: '1' } });
}
const attendre = (s) => new Promise((r) => setTimeout(r, s * 1000));
let rang = 0;
const horodatage = () => {
  const t = Math.floor(Date.now() / 1000);
  return { t, seq: t * 10 + (rang++ % 10) };
};

// Devant l'école, puis la fuite : rues de Tampouy, échangeur du Nord, route nationale 2 vers Ouahigouya.
const TRAJET = [
  [12.3992, -1.5412], [12.4008, -1.5430], [12.4031, -1.5452], [12.4060, -1.5470], [12.4094, -1.5492],
  [12.4131, -1.5518], [12.4170, -1.5547], [12.4212, -1.5580], [12.4255, -1.5614], [12.4301, -1.5650],
  [12.4348, -1.5688], [12.4396, -1.5726],
];

console.log(`${compte.enfant} (${compte.telephone}, bracelet ${compte.bracelet}) : SOS devant l'école`);
emettre('alert', { ...horodatage(), ev: 'sos', lat: TRAJET[0][0], lon: TRAJET[0][1], acc: 8 });
for (const [i, [lat, lon]] of TRAJET.entries()) {
  await attendre(PAUSE_S);
  emettre('telemetry', { ...horodatage(), lat, lon, acc: 9, src: 'gnss', bat: 74 - i, rssi: -81, net: '4g', op: 'Orange BF' });
  console.log(`  position ${i + 1}/${TRAJET.length} envoyée`);
}
await attendre(PAUSE_S);
const [lat, lon] = TRAJET[TRAJET.length - 1];
emettre('alert', { ...horodatage(), ev: 'strap', lat, lon, acc: 9 });
console.log('Bracelet arraché : alerte de retrait envoyée. Dernière position connue sur la route de Ouahigouya.');
