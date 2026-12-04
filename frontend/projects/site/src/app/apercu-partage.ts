import { Injectable, inject } from '@angular/core';
import { Meta, Title } from '@angular/platform-browser';
import { ActivatedRouteSnapshot, RouterStateSnapshot, TitleStrategy } from '@angular/router';

/** Adresse publique du site : les aperçus de liens exigent des adresses absolues. */
export const ADRESSE_SITE = 'https://fasoguardian.ist-club.bf';

const DESCRIPTION_PAR_DEFAUT = 'Bracelet connecté de sécurisation, d\'identification et de géolocalisation des enfants au Burkina Faso.';

/**
 * Titre de l'onglet et aperçu des liens partagés (Open Graph, WhatsApp, Facebook, LinkedIn, X) de chaque page.
 * Les pages étant prérendues, les balises figurent dans le HTML lu par les robots des messageries.
 * La description vient de `data.description` de la route.
 */
@Injectable({ providedIn: 'root' })
export class ApercuPartage extends TitleStrategy {
  private readonly titre = inject(Title);
  private readonly meta = inject(Meta);

  override updateTitle(etat: RouterStateSnapshot): void {
    let route: ActivatedRouteSnapshot = etat.root;
    while (route.firstChild) route = route.firstChild;
    const titre = this.buildTitle(etat) ?? 'FasoGuardian';
    const description: string = route.data['description'] ?? DESCRIPTION_PAR_DEFAUT;
    const chemin = etat.url.split(/[?#]/)[0];
    const adresse = ADRESSE_SITE + (chemin === '/' ? '/' : chemin);

    this.titre.setTitle(titre);
    for (const [nom, valeur] of [['description', description], ['twitter:title', titre], ['twitter:description', description]]) {
      this.meta.updateTag({ name: nom, content: valeur });
    }
    for (const [propriete, valeur] of [['og:title', titre], ['og:description', description], ['og:url', adresse]]) {
      this.meta.updateTag({ property: propriete, content: valeur });
    }
  }
}
