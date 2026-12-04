import { ApplicationConfig, inject, provideAppInitializer, provideBrowserGlobalErrorListeners } from '@angular/core';
import { provideClientHydration } from '@angular/platform-browser';
import { TitleStrategy, provideRouter, withInMemoryScrolling, withViewTransitions } from '@angular/router';

import { Theme } from 'ui';

import { ApercuPartage } from './apercu-partage';
import { routes } from './app.routes';

export const appConfig: ApplicationConfig = {
  providers: [
    provideBrowserGlobalErrorListeners(),
    // Chaque page s'ouvre en haut ; un lien vers une ancre y défile.
    // Les pages s'enchaînent par un fondu (styles.css), là où le navigateur sait le faire.
    provideRouter(
      routes,
      withInMemoryScrolling({ scrollPositionRestoration: 'enabled', anchorScrolling: 'enabled' }),
      withViewTransitions({ skipInitialTransition: true }),
    ),
    // Titre de l'onglet et aperçu des liens partagés, page par page.
    { provide: TitleStrategy, useExisting: ApercuPartage },
    provideClientHydration(),
    provideAppInitializer(() => void inject(Theme)),
  ],
};
