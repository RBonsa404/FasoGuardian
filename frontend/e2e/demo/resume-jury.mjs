// Récapitulatif des comptes de la démonstration du jury, après `sh e2e/pile.sh jury`.
import { readFileSync } from 'node:fs';
import { join } from 'node:path';

const jury = JSON.parse(readFileSync(join(import.meta.dirname, '..', '.etat', 'jury.json'), 'utf8'));
console.log('\nComptes de la démonstration du jury — application Parents http://localhost:4201');
console.log(`  mot de passe de tous les comptes : ${jury.motDePasse}`);
for (const c of jury.comptes) {
  console.log(`  ${c.telephone.replace(/(\d\d)(?=\d)/g, '$1 ')}   ${c.usage.padEnd(21)} enfant ${c.enfant.padEnd(7)} bracelet ${c.bracelet}`);
  console.log(`               page QR : http://localhost:8080/q/${c.jetonQr}`);
}
console.log('  Enlèvement en direct : sh e2e/pile.sh enlevement <numéro>   (par exemple 70000011)');
console.log('  Console des forces de sécurité : http://localhost:4202, compte demo.fds (codes : sh e2e/pile.sh codes)\n');
