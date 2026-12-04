import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

import { APIRequestContext, expect, test } from '@playwright/test';

import { MOT_DE_PASSE_PARENT, PNG, SERVEUR, braceletAuParc, codeTotp, dernierCodeSms, journeeDeTrajet } from '../aides';

/**
 * Comptes de la démonstration devant le jury (Quinzaine de l'innovation) : deux comptes de répétition et le compte
 * de la démonstration finale, au même scénario (Tampouy : la maison, l'école, la journée de trajet). Se lance après
 * `sh e2e/pile.sh demo` (il réutilise l'agent KYC de démonstration) : `sh e2e/pile.sh jury`. Récapitulatif dans
 * e2e/.etat/jury.json. Bachar est un enfant réellement disparu : sa fiche ne porte que ce que sa famille a rendu
 * public (prénom, nom, quartier) ; aucun détail physique ni médical n'est inventé.
 */

const ETAT = join(__dirname, '..', '.etat');

const MAISON = { latitude: 12.4045, longitude: -1.5490 };
const ECOLE = { latitude: 12.3985, longitude: -1.5405 };

const COMPTES = [
  { usage: 'répétition 1', telephone: '70000011', parent: { nom: 'Kaboré', prenoms: 'Aminata' }, piece: 'B00000011',
    enfant: { prenom: 'Ali', nom: 'Kaboré', dateNaissance: '2019-05-10' } },
  { usage: 'répétition 2', telephone: '70000012', parent: { nom: 'Sawadogo', prenoms: 'Rasmata' }, piece: 'B00000012',
    enfant: { prenom: 'Fatim', nom: 'Sawadogo', dateNaissance: '2019-02-20' } },
  // Date de naissance : la famille indique seulement « 5 ans » ; le 1er janvier de l'année correspondante est une
  // valeur de remplacement, à corriger dans la fiche si la famille la communique.
  { usage: 'démonstration finale', telephone: '70000013', parent: { nom: 'Terra', prenoms: 'Parent (démonstration)' }, piece: 'B00000013',
    enfant: { prenom: 'Bachar', nom: 'Terra', dateNaissance: '2021-01-01' } },
];

async function inscrire(api: APIRequestContext, telephone: string): Promise<string> {
  const auth = `${SERVEUR}/api/v1/auth/inscription`;
  expect((await api.post(`${auth}/numero`, { data: { telephone } })).status(), `numéro ${telephone} déjà inscrit ? relancez demarrer puis demo`).toBe(202);
  const code = await dernierCodeSms(api, telephone);
  const { preuve } = await (await api.post(`${auth}/code`, { data: { telephone, code } })).json();
  const reponse = await api.post(`${auth}/terminer`, {
    data: { preuve, motDePasse: MOT_DE_PASSE_PARENT, consentements: ['CONDITIONS_GENERALES', 'DONNEES_ENFANT'] },
  });
  expect(reponse.ok(), `inscription de ${telephone}`).toBe(true);
  return (await reponse.json()).jetonAcces;
}

async function jetonKyc(api: APIRequestContext): Promise<string> {
  const demo = JSON.parse(readFileSync(join(ETAT, 'demo.json'), 'utf8'));
  const session = await api.post(`${SERVEUR}/api/v1/auth/agents/connexion`, {
    data: { identifiant: 'demo.kyc', motDePasse: demo.motDePasseAgents, codeTotp: codeTotp(demo.agents['demo.kyc'].secret) },
  });
  expect(session.status(), 'agent demo.kyc : lancez « sh e2e/pile.sh demo » avant « jury »').toBe(200);
  return (await session.json()).jetonAcces;
}

test('comptes de la démonstration du jury', async ({ request }) => {
  test.setTimeout(300_000);
  const kyc = { Authorization: `Bearer ${await jetonKyc(request)}` };
  const recapitulatif = [];

  for (const compte of COMPTES) {
    // Inscription, dossier d'identité déposé en ligne puis approuvé par l'équipe KYC.
    const jeton = await inscrire(request, compte.telephone);
    const entetes = { Authorization: `Bearer ${jeton}` };
    const dossiers = `${SERVEUR}/api/v1/kyc/dossiers`;
    const dossier = await (await request.post(dossiers, { headers: entetes, data: {
      canal: 'EN_LIGNE', natureLien: 'PARENT',
      demandeur: { ...compte.parent, typePiece: 'CNIB', numeroPiece: compte.piece }, enfant: compte.enfant,
    } })).json();
    for (const [type, name, mimeType, buffer] of [
      ['PIECE_RECTO', 'recto.png', 'image/png', PNG],
      ['ACTE_NAISSANCE', 'acte.pdf', 'application/pdf', Buffer.from('%PDF-1.7 acte de naissance fictif')],
    ] as [string, string, string, Buffer][]) {
      expect((await request.post(`${dossiers}/${dossier.id}/pieces`, { headers: entetes, multipart: { type, fichier: { name, mimeType, buffer } } })).status()).toBe(201);
    }
    expect((await request.post(`${dossiers}/${dossier.id}/depot`, { headers: entetes })).status()).toBe(200);
    expect((await request.post(`${SERVEUR}/api/v1/console/kyc/dossiers/${dossier.id}/prise-en-charge`, { headers: kyc })).status()).toBe(200);
    expect((await request.post(`${SERVEUR}/api/v1/console/kyc/dossiers/${dossier.id}/decision`, { headers: kyc, data: { decision: 'APPROUVER' } })).status()).toBe(200);

    // Nouvelle session (le compte vient d'être activé), bracelet neuf appairé.
    const session = await (await request.post(`${SERVEUR}/api/v1/auth/connexion`, { data: { telephone: compte.telephone, motDePasse: MOT_DE_PASSE_PARENT } })).json();
    const parent = { Authorization: `Bearer ${session.jetonAcces}` };
    const [enfant] = await (await request.get(`${SERVEUR}/api/v1/enfants`, { headers: parent })).json();
    const bracelet = await braceletAuParc(request);
    expect((await request.post(`${SERVEUR}/api/v1/enfants/${enfant.id}/bracelet/appairage`, { headers: parent, data: { code: bracelet.codeAppairage } })).status()).toBe(200);
    const fiche = `${SERVEUR}/api/v1/enfants/${enfant.id}`;
    expect((await request.patch(fiche, { headers: parent, data: { profil: { quartier: 'Tampouy' } } })).status()).toBe(200);
    expect((await request.post(`${fiche}/contacts`, { headers: parent, data: { lien: 'Parent', nom: `${compte.parent.prenoms} ${compte.parent.nom}`, telephone: compte.telephone, visibleSurQr: true } })).status()).toBe(201);

    // Safe Zones : la maison (tous les jours) et l'école (jours de classe).
    for (const zone of [
      { forme: 'CERCLE', nom: 'Maison', categorie: 'MAISON', centre: MAISON, rayonM: 120, sommets: null,
        jours: [1, 2, 3, 4, 5, 6, 7], debut: '00:00', fin: '00:00', toleranceS: 300 },
      { forme: 'CERCLE', nom: 'École', categorie: 'ECOLE', centre: ECOLE, rayonM: 180, sommets: null,
        jours: [1, 2, 3, 4, 5], debut: '07:00', fin: '17:30', toleranceS: 300 },
    ]) {
      expect((await request.post(`${SERVEUR}/api/v1/moi/second-facteur`, { headers: parent, data: { action: 'MODIFIER_SAFE_ZONE' } })).status()).toBe(202);
      const code = await dernierCodeSms(request, compte.telephone);
      expect((await request.post(`${fiche}/zones`, { headers: parent, data: { ...zone, codeSecondFacteur: code } })).status()).toBe(201);
    }

    // Journée de trajet : départ de la maison, arrêt en route, arrivée à l'école ; dernière position à l'école.
    journeeDeTrajet(bracelet.numeroSerie, MAISON, ECOLE);
    recapitulatif.push({ usage: compte.usage, telephone: compte.telephone, enfant: compte.enfant.prenom, bracelet: bracelet.numeroSerie, jetonQr: bracelet.jetonQr });
  }

  writeFileSync(join(ETAT, 'jury.json'), JSON.stringify({ motDePasse: MOT_DE_PASSE_PARENT, comptes: recapitulatif }, null, 2));
});
