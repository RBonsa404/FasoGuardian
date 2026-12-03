import { ChangeDetectionStrategy, Component, inject, input, output, signal } from '@angular/core';
import { FormControl, ReactiveFormsModule } from '@angular/forms';

import { CarteActivationParc, ClientSav } from 'api';
import { FgBanniere, FgBouton, FgChamp, FgFeuille } from 'ui';

import { erreurLisible } from '../commun/acces';

/** Révisions matérielles connues du serveur (FabriqueBracelet) ; la carte V1 est celle de l'atelier. */
export const REVISIONS = ['V1', 'V0'] as const;

/** Clé publique telle que l'affiche provisionner.py : base64 sur une ligne, blancs ignorés. */
export const nettoyerCle = (texte: string): string => texte.replace(/\s/g, '');

/**
 * Enregistrement au parc d'un bracelet préparé à l'atelier (US-SAV-002). L'agent recopie ce qu'affiche
 * `provisionner.py` : numéro gravé, IMEI du modem, version du logiciel et clé publique. Un bracelet relié au broker
 * par mot de passe (EMQX, ADR 0044) n'a pas de certificat : le serveur retient alors l'empreinte de sa clé publique.
 * La carte d'activation (code d'appairage, jeton du QR) n'est montrée qu'une fois : le serveur n'en garde que les
 * empreintes.
 */
@Component({
  selector: 'app-enregistrement-bracelet',
  imports: [ReactiveFormsModule, FgBanniere, FgBouton, FgChamp, FgFeuille],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <fg-sheet [titre]="carte() ? titreCarte : titre" [ouverte]="ouverte()" (fermee)="fermer()">
      @if (carte(); as c) {
        <fg-banner ton="succes" i18n="@@enregistrement.reussi">Bracelet {{ c.numeroSerie }} ajouté au parc, en stock.</fg-banner>
        <div class="flex flex-col gap-2 rounded-lg border border-attention bg-surface-2 p-4">
          <strong class="text-label font-semibold" i18n="@@fiche.carte.titre">Carte d'activation à imprimer — affichée une seule fois</strong>
          <dl class="m-0 grid grid-cols-[130px_1fr] gap-y-1.5 text-label">
            <dt class="text-text-2" i18n="@@fiche.carte.code">Code d'appairage</dt>
            <dd class="m-0 font-mono font-semibold" data-code-appairage>{{ c.codeAppairage }}</dd>
            @if (c.jetonQr) {
              <dt class="text-text-2" i18n="@@fiche.carte.qr">Jeton du QR</dt>
              <dd class="m-0 break-all font-mono text-caption" data-jeton-qr>{{ c.jetonQr }}</dd>
            }
          </dl>
          <span class="text-caption text-text-2" i18n="@@enregistrement.carte.aide">Le QR gravé sur le bracelet ouvre l'adresse du site public suivie de /q/ et de ce jeton. Notez ces deux valeurs maintenant : elles ne seront plus affichées.</span>
        </div>
        <button fg-button variante="secondary" type="button" [succes]="copie()" (click)="copier(c)" i18n="@@enregistrement.copier">Copier les deux valeurs</button>
        <button fg-button type="button" (click)="fermer()" i18n="@@enregistrement.termine">J'ai noté, terminer</button>
      } @else {
        <span class="text-label text-text-2" i18n="@@enregistrement.texte">Recopiez ce qu'affiche l'outil de l'atelier (provisionner.py) pour ce bracelet.</span>
        <fg-input [formControl]="numeroSerie" i18n-libelle="@@enregistrement.numero" libelle="Numéro gravé" autocomplete="off" [longueurMax]="16" i18n-aide="@@enregistrement.numero.aide" aide="De la forme FG-2291. C'est aussi l'identifiant du bracelet chez le broker." />
        <fg-input [formControl]="imei" i18n-libelle="@@enregistrement.imei" libelle="IMEI du modem" autocomplete="off" [longueurMax]="20" i18n-aide="@@enregistrement.imei.aide" aide="15 chiffres, sur l'étiquette du module A7670E." />
        <fieldset class="m-0 flex flex-col gap-2 border-0 p-0">
          <legend class="pb-2 text-label font-semibold" i18n="@@enregistrement.revision">Révision matérielle</legend>
          <div class="flex gap-2">
            @for (revision of revisions; track revision) {
              <label class="flex min-h-11 flex-1 cursor-pointer items-center justify-center rounded-md border px-3 text-label font-medium focus-within:outline-2 focus-within:outline-accent" [class]="revisionChoisie() === revision ? 'border-accent bg-accent-soft' : 'border-line'">
                <input class="sr-only" type="radio" name="revision" [checked]="revisionChoisie() === revision" (change)="revisionChoisie.set(revision)" />{{ revision }}
              </label>
            }
          </div>
        </fieldset>
        <fg-input [formControl]="version" i18n-libelle="@@enregistrement.version" libelle="Version du logiciel" autocomplete="off" [longueurMax]="16" i18n-aide="@@enregistrement.version.aide" aide="De la forme 1.0.0." />
        <fg-input [formControl]="clePublique" i18n-libelle="@@enregistrement.cle" libelle="Clé publique du bracelet" autocomplete="off" [longueurMax]="400" i18n-aide="@@enregistrement.cle.aide" aide="La longue ligne « clé publique à enregistrer au parc » affichée par l'outil. Elle vérifie les SMS de secours du bracelet." />
        <details class="text-label">
          <summary class="cursor-pointer font-semibold text-text-2" i18n="@@enregistrement.avance">Bracelet à certificat (broker de l'équipe)</summary>
          <div class="pt-3">
            <fg-input [formControl]="empreinte" i18n-libelle="@@enregistrement.empreinte" libelle="Empreinte SHA-256 du certificat" autocomplete="off" [longueurMax]="100" i18n-aide="@@enregistrement.empreinte.aide" aide="À laisser vide pour un bracelet relié par mot de passe (EMQX)." />
          </div>
        </details>
        @if (erreur(); as message) {
          <fg-banner ton="erreur">{{ message }}</fg-banner>
        }
        <button fg-button type="button" [chargement]="enCours()" (click)="valider()" i18n="@@enregistrement.valider">Ajouter au parc</button>
        <button fg-button variante="ghost" type="button" (click)="fermer()" i18n="@@commun.annuler">Annuler</button>
      }
    </fg-sheet>
  `,
})
export class EnregistrementBracelet {
  readonly ouverte = input(false);
  /** Émis à la fermeture ; porte le numéro enregistré, s'il y en a eu un. */
  readonly fermee = output<string | null>();

  private readonly client = inject(ClientSav);

  protected readonly titre = $localize`:@@enregistrement.titre:Enregistrer un bracelet`;
  protected readonly titreCarte = $localize`:@@enregistrement.titreCarte:Carte d'activation`;
  protected readonly revisions = REVISIONS;

  protected readonly numeroSerie = new FormControl('', { nonNullable: true });
  protected readonly imei = new FormControl('', { nonNullable: true });
  protected readonly version = new FormControl('1.0.0', { nonNullable: true });
  protected readonly clePublique = new FormControl('', { nonNullable: true });
  protected readonly empreinte = new FormControl('', { nonNullable: true });
  protected readonly revisionChoisie = signal<string>('V1');

  protected readonly enCours = signal(false);
  protected readonly erreur = signal<string | null>(null);
  protected readonly carte = signal<CarteActivationParc | null>(null);
  protected readonly copie = signal(false);

  protected valider(): void {
    const cle = nettoyerCle(this.clePublique.value);
    const empreinte = this.empreinte.value.trim();
    if (!this.numeroSerie.value.trim() || !this.imei.value.trim()) {
      this.erreur.set($localize`:@@enregistrement.manque:Indiquez le numéro gravé et l'IMEI.`);
      return;
    }
    if (!cle && !empreinte) {
      this.erreur.set($localize`:@@enregistrement.sansCle:Indiquez la clé publique du bracelet.`);
      return;
    }
    this.erreur.set(null);
    this.enCours.set(true);
    this.client
      .enregistrer({
        numeroSerie: this.numeroSerie.value.trim().toUpperCase(),
        imei: this.imei.value.replace(/\s/g, ''),
        revisionMaterielle: this.revisionChoisie(),
        versionLogiciel: this.version.value.trim(),
        clePublique: cle || null,
        empreinteCertificat: empreinte || null,
      })
      .subscribe({
        next: (carte) => {
          this.enCours.set(false);
          this.carte.set(carte);
        },
        error: (cause: unknown) => {
          this.enCours.set(false);
          this.erreur.set(erreurLisible(cause).message);
        },
      });
  }

  protected copier(carte: CarteActivationParc): void {
    const texte = `${carte.numeroSerie}\n${carte.codeAppairage}\n${carte.jetonQr ?? ''}`;
    void navigator.clipboard.writeText(texte).then(() => this.copie.set(true));
  }

  /** Remet le formulaire à zéro : la carte d'activation ne doit plus être visible à la réouverture. */
  protected fermer(): void {
    const numero = this.carte()?.numeroSerie ?? null;
    this.carte.set(null);
    this.copie.set(false);
    this.erreur.set(null);
    this.numeroSerie.reset();
    this.imei.reset();
    this.version.reset();
    this.clePublique.reset();
    this.empreinte.reset();
    this.revisionChoisie.set('V1');
    this.fermee.emit(numero);
  }
}
