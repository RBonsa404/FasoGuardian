import { HttpErrorResponse } from '@angular/common/http';
import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { Router } from '@angular/router';

import { ClientSmsManuels, SmsATransmettre } from 'api';
import { FgBanniere, FgBouton, FgSquelette } from 'ui';

import { erreurLisible, estRefus } from '../commun/acces';

/** Lien wa.me vers le destinataire, texte prérempli. */
export const lienWhatsapp = (message: Pick<SmsATransmettre, 'destinataire' | 'texte'>): string =>
  `https://wa.me/${message.destinataire.replace(/\D/g, '')}?text=${encodeURIComponent(message.texte)}`;

const HORODATAGE = new Intl.DateTimeFormat('fr-FR', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' });

/**
 * Messages à transmettre (envoi manuel des SMS) : tant qu'aucun agrégateur SMS n'est payé, les codes et avis que la
 * plateforme enverrait par SMS attendent ici. L'administrateur les transmet lui-même (WhatsApp, appel), puis les
 * marque transmis. Les messages restent 48 heures, en mémoire du serveur seulement ; chaque consultation est
 * journalisée, d'où l'actualisation à la demande plutôt qu'automatique.
 */
@Component({
  selector: 'app-messages',
  imports: [FgBanniere, FgBouton, FgSquelette],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <div class="flex flex-wrap items-center justify-between gap-3">
      <h1 class="m-0 text-titre-ecran font-bold tracking-tight" i18n="@@messages.titre">Messages à transmettre</h1>
      <button fg-button variante="secondary" type="button" [chargement]="enCours()" (click)="charger()" i18n="@@messages.actualiser">Actualiser</button>
    </div>
    <span class="text-label text-text-2" i18n="@@messages.texte">Codes et avis que la plateforme enverrait par SMS. Transmettez chacun à son destinataire, puis marquez-le transmis. Ils restent 48 heures.</span>
    @if (erreur(); as message) {
      <fg-banner ton="erreur">{{ message }}</fg-banner>
    }
    @if (automatique()) {
      <p class="m-0 rounded-lg border border-line bg-surface p-4 text-body text-text-2" i18n="@@messages.automatique">L'envoi des SMS est automatique : aucun message n'attend ici.</p>
    } @else if (messages(); as liste) {
      @if (liste.length === 0) {
        <p class="m-0 rounded-lg border border-line bg-surface p-4 text-body text-text-2" i18n="@@messages.vide">Aucun message sur les dernières 48 heures.</p>
      } @else {
        <span class="text-label font-semibold" i18n="@@messages.compte">{ enAttente(), plural, =0 {Tout est transmis.} =1 {1 message en attente.} other {{{ enAttente() }} messages en attente.}}</span>
        <ul class="m-0 flex list-none flex-col gap-3 p-0">
          @for (message of liste; track message.id) {
            <li class="flex flex-col gap-2 rounded-lg border bg-surface p-4" [class.border-accent]="!message.transmisLe" [class.border-line]="!!message.transmisLe">
              <div class="flex flex-wrap items-baseline justify-between gap-2">
                <span class="font-mono text-label font-semibold tabular-nums">{{ message.destinataire }}</span>
                <span class="text-caption text-text-2 tabular-nums">
                  {{ horodatage(message.creeLe) }}
                  @if (message.transmisLe) {
                    <ng-container i18n="@@messages.transmisLe"> · transmis à {{ heure(message.transmisLe) }}</ng-container>
                  }
                </span>
              </div>
              <p class="m-0 whitespace-pre-wrap text-body" [class.text-text-2]="!!message.transmisLe">{{ message.texte }}</p>
              <div class="flex flex-wrap gap-2">
                <button fg-button variante="secondary" taille="sm" type="button" (click)="ouvrirWhatsapp(message)" i18n="@@messages.whatsapp">Ouvrir dans WhatsApp</button>
                <button fg-button variante="secondary" taille="sm" type="button" [succes]="copie() === message.id" (click)="copier(message)" i18n="@@messages.copier">Copier le texte</button>
                @if (!message.transmisLe) {
                  <button fg-button taille="sm" type="button" (click)="marquer(message)" i18n="@@messages.marquer">Marquer transmis</button>
                }
              </div>
            </li>
          }
        </ul>
      }
    } @else if (!erreur()) {
      <fg-skeleton forme="carte" />
      <fg-skeleton forme="carte" />
    }
  `,
  host: { class: 'contents' },
})
export class Messages {
  private readonly client = inject(ClientSmsManuels);
  private readonly router = inject(Router);

  protected readonly messages = signal<readonly SmsATransmettre[] | null>(null);
  protected readonly automatique = signal(false);
  protected readonly enCours = signal(false);
  protected readonly erreur = signal<string | null>(null);
  protected readonly copie = signal<string | null>(null);
  protected readonly enAttente = computed(() => (this.messages() ?? []).filter((m) => !m.transmisLe).length);

  constructor() {
    this.charger();
  }

  protected charger(): void {
    this.enCours.set(true);
    this.erreur.set(null);
    this.client.messages().subscribe({
      next: (liste) => {
        this.messages.set(liste);
        this.enCours.set(false);
      },
      error: (cause: unknown) => {
        this.enCours.set(false);
        if (cause instanceof HttpErrorResponse && cause.status === 404) {
          this.automatique.set(true);
        } else if (estRefus(cause)) {
          void this.router.navigate(['/refuse']);
        } else {
          this.erreur.set(erreurLisible(cause).message);
        }
      },
    });
  }

  protected marquer(message: SmsATransmettre): void {
    this.client.marquerTransmis(message.id).subscribe({
      next: (transmis) => this.messages.update((liste) => (liste ?? []).map((m) => (m.id === transmis.id ? transmis : m))),
      error: (cause: unknown) => this.erreur.set(erreurLisible(cause).message),
    });
  }

  protected copier(message: SmsATransmettre): void {
    void navigator.clipboard.writeText(message.texte).then(() => this.copie.set(message.id));
  }

  /** Conversation WhatsApp ouverte sur le bon numéro, texte prérempli (wa.me attend le numéro sans « + »). */
  protected ouvrirWhatsapp(message: SmsATransmettre): void {
    window.open(lienWhatsapp(message), '_blank', 'noopener,noreferrer');
  }

  protected horodatage(iso: string): string {
    return HORODATAGE.format(new Date(iso));
  }

  protected heure(iso: string): string {
    return new Date(iso).toLocaleTimeString('fr-FR', { hour: '2-digit', minute: '2-digit' });
  }
}
