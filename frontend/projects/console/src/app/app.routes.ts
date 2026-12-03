import { Routes } from '@angular/router';

import { roleRequis, sessionRequise } from './commun/acces';
import { routeParc } from './sav/route-parc';

export const routes: Routes = [
  { path: 'connexion', loadComponent: () => import('./connexion/connexion').then((m) => m.Connexion) },
  {
    path: '',
    canActivate: [sessionRequise],
    loadComponent: () => import('./structure/structure').then((m) => m.Structure),
    children: [
      { path: '', pathMatch: 'full', loadComponent: () => import('./pages/tableau').then((m) => m.Tableau) },
      { path: 'refuse', loadComponent: () => import('./pages/pages').then((m) => m.Refuse) },
      { path: 'kyc/litiges', canActivate: [roleRequis('KYC')], loadComponent: () => import('./kyc/litiges').then((m) => m.Litiges) },
      {
        path: 'kyc/litiges/:id',
        canActivate: [roleRequis('KYC')],
        loadComponent: () => import('./kyc/litige').then((m) => m.EcranLitige),
      },
      { path: 'kyc', canActivate: [roleRequis('KYC')], loadComponent: () => import('./kyc/file').then((m) => m.FileKyc) },
      {
        path: 'kyc/:id',
        canActivate: [roleRequis('KYC')],
        loadComponent: () => import('./kyc/instruction').then((m) => m.InstructionKyc),
      },
      { path: 'support/tickets', canActivate: [roleRequis('SUPPORT')], loadComponent: () => import('./support/tickets').then((m) => m.Tickets) },
      { path: 'support/faq', canActivate: [roleRequis('SUPPORT')], loadComponent: () => import('./support/faq').then((m) => m.Faq) },
      { path: 'fds', canActivate: [roleRequis('FDS')], loadComponent: () => import('./fds/signalement').then((m) => m.SignalementFds) },
      { matcher: routeParc, canActivate: [roleRequis('SAV')], loadComponent: () => import('./sav/parc').then((m) => m.Parc) },
      { path: 'sav/ota', canActivate: [roleRequis('SAV')], loadComponent: () => import('./sav/ota').then((m) => m.CampagnesOta) },
      { path: 'sav/muets', canActivate: [roleRequis('SAV')], loadComponent: () => import('./sav/muets').then((m) => m.Muets) },
      { path: 'admin/agents', canActivate: [roleRequis('ADMIN')], loadComponent: () => import('./admin/agents').then((m) => m.Agents) },
      {
        path: 'admin/securite',
        canActivate: [roleRequis('ADMIN')],
        loadComponent: () => import('./admin/securite').then((m) => m.Securite),
      },
      {
        path: 'admin/supervision',
        canActivate: [roleRequis('ADMIN')],
        loadComponent: () => import('./admin/supervision').then((m) => m.Supervision),
      },
      {
        path: 'admin/parametres',
        canActivate: [roleRequis('ADMIN')],
        loadComponent: () => import('./admin/parametres').then((m) => m.Parametres),
      },
      {
        path: 'admin/messages',
        canActivate: [roleRequis('ADMIN')],
        loadComponent: () => import('./admin/messages').then((m) => m.Messages),
      },
      { path: 'admin/audit', canActivate: [roleRequis('ADMIN')], loadComponent: () => import('./admin/audit').then((m) => m.Audit) },
      {
        path: 'conformite',
        canActivate: [roleRequis('ADMIN')],
        loadComponent: () => import('./admin/conformite').then((m) => m.Conformite),
      },
    ],
  },
  { path: '**', redirectTo: '' },
];
