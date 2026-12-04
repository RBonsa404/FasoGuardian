import { Routes } from '@angular/router';

const SUFFIXE = ' · FasoGuardian';

export const routes: Routes = [
  { path: '', pathMatch: 'full', title: 'FasoGuardian — Identifier, localiser, alerter', data: { description: 'Bracelet connecté qui identifie, localise et alerte : les parents voient où est leur enfant et reçoivent ses SOS, au Burkina Faso.' }, loadComponent: () => import('./pages/accueil').then((m) => m.Accueil) },
  { path: 'bracelet', title: 'Le bracelet' + SUFFIXE, data: { description: 'Un bracelet robuste et sans écran : bouton SOS, détection du retrait, géolocalisation et QR code pour joindre la famille.' }, loadComponent: () => import('./pages/bracelet').then((m) => m.PageBracelet) },
  { path: 'fonctionnement', title: 'Fonctionnement' + SUFFIXE, data: { description: 'Ce que voient les parents, ce que voit un inconnu qui scanne le bracelet, et ce que personne ne voit.' }, loadComponent: () => import('./pages/produit').then((m) => m.Fonctionnement) },
  { path: 'offres', title: 'Offres' + SUFFIXE, data: { description: 'Les offres FasoGuardian : SOS, alerte de retrait et page QR inclus dans toutes les formules.' }, loadComponent: () => import('./pages/produit').then((m) => m.Offres) },
  { path: 'ecoles', title: 'Établissements scolaires' + SUFFIXE, data: { description: 'L\'offre École : le bracelet fourni par l\'établissement pour la sécurité de ses élèves.' }, loadComponent: () => import('./pages/produit').then((m) => m.Ecoles) },
  { path: 'securite', title: 'Sécurité et données' + SUFFIXE, data: { description: 'Comment FasoGuardian protège les données des enfants et des familles.' }, loadComponent: () => import('./pages/produit').then((m) => m.Securite) },
  { path: 'points-relais', title: 'Points relais' + SUFFIXE, data: { description: 'Où obtenir, faire activer ou réparer un bracelet FasoGuardian près de chez vous.' }, loadComponent: () => import('./pages/aide').then((m) => m.PointsRelais) },
  { path: 'faq', title: 'Questions fréquentes' + SUFFIXE, data: { description: 'Les réponses aux questions fréquentes sur le bracelet et l\'application FasoGuardian.' }, loadComponent: () => import('./pages/aide').then((m) => m.Faq) },
  { path: 'contact', title: 'Contact' + SUFFIXE, data: { description: 'Contacter l\'équipe FasoGuardian.' }, loadComponent: () => import('./pages/aide').then((m) => m.Contact) },
  { path: 'mentions', title: 'Mentions légales' + SUFFIXE, data: { description: 'Mentions légales du site FasoGuardian.' }, loadComponent: () => import('./pages/legal').then((m) => m.Mentions) },
  { path: 'confidentialite', title: 'Confidentialité' + SUFFIXE, data: { description: 'Politique de confidentialité de FasoGuardian.' }, loadComponent: () => import('./pages/legal').then((m) => m.Confidentialite) },
  { path: 'cgu', title: 'Conditions générales' + SUFFIXE, data: { description: 'Conditions générales d\'utilisation de FasoGuardian.' }, loadComponent: () => import('./pages/legal').then((m) => m.Cgu) },
  { path: '**', title: 'Page introuvable' + SUFFIXE, loadComponent: () => import('./pages/aide').then((m) => m.Introuvable) },
];
