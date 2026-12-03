import { HttpClient, provideHttpClient, withInterceptors } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';

import { ORIGINE_API, intercepteurOrigineApi } from './origine-api';

describe('intercepteurOrigineApi', () => {
  const preparer = (origine: string) => {
    TestBed.configureTestingModule({
      providers: [
        provideHttpClient(withInterceptors([intercepteurOrigineApi])),
        provideHttpClientTesting(),
        { provide: ORIGINE_API, useValue: origine },
      ],
    });
    return { http: TestBed.inject(HttpClient), serveur: TestBed.inject(HttpTestingController) };
  };

  it("préfixe les appels d'API par l'origine du serveur", () => {
    const { http, serveur } = preparer('https://api.exemple.bf');
    http.get('/api/v1/moi').subscribe();
    http.get('/assets/x.json').subscribe();
    serveur.expectOne('https://api.exemple.bf/api/v1/moi');
    serveur.expectOne('/assets/x.json');
    serveur.verify();
  });

  it('laisse les adresses relatives sans origine configurée', () => {
    const { http, serveur } = preparer('');
    http.get('/api/v1/moi').subscribe();
    serveur.expectOne('/api/v1/moi');
    serveur.verify();
  });
});

describe('ORIGINE_API', () => {
  afterEach(() => document.querySelector('meta[name="fg-api"]')?.remove());

  it('se lit dans la balise meta fg-api, sans barre finale', () => {
    const meta = document.createElement('meta');
    meta.name = 'fg-api';
    meta.content = 'https://api.exemple.bf/';
    document.head.append(meta);
    expect(TestBed.inject(ORIGINE_API)).toBe('https://api.exemple.bf');
  });

  it('est vide sans balise', () => {
    expect(TestBed.inject(ORIGINE_API)).toBe('');
  });
});
