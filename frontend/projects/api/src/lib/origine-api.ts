import { DOCUMENT } from '@angular/common';
import { HttpInterceptorFn } from '@angular/common/http';
import { InjectionToken, inject } from '@angular/core';

/**
 * Origine du serveur d'API quand il n'est pas servi par le même nom que l'application (hébergement web d'un côté,
 * serveur d'application de l'autre). Elle se lit dans la page, `<meta name="fg-api" content="https://…">`, posée au
 * déploiement : une même construction sert ainsi n'importe quelle adresse. Sans cette balise, les appels restent
 * relatifs (proxy de développement, nginx de la pile Docker).
 */
export const ORIGINE_API = new InjectionToken<string>('ORIGINE_API', {
  providedIn: 'root',
  factory: () => {
    const valeur = inject(DOCUMENT).querySelector('meta[name="fg-api"]')?.getAttribute('content')?.trim() ?? '';
    return valeur.replace(/\/+$/, '');
  },
});

/**
 * Préfixe les appels `/api/…` par l'origine du serveur d'API. À placer en dernier dans la chaîne : les autres
 * intercepteurs reconnaissent les adresses relatives `/api/…`.
 */
export const intercepteurOrigineApi: HttpInterceptorFn = (requete, suivant) => {
  const origine = inject(ORIGINE_API);
  return origine && requete.url.startsWith('/api/') ? suivant(requete.clone({ url: origine + requete.url })) : suivant(requete);
};
