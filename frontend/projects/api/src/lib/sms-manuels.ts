import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';

/** Message qui aurait dû partir par SMS et attend d'être transmis à la main (envoi manuel). */
export interface SmsATransmettre {
  readonly id: string;
  /** Numéro au format international (+226…). */
  readonly destinataire: string;
  readonly texte: string;
  readonly creeLe: string;
  readonly transmisLe: string | null;
}

const SMS = '/api/v1/console/sms';

/** Messages à transmettre, réservés à l'administrateur ; 404 quand l'envoi des SMS est automatique. */
@Injectable({ providedIn: 'root' })
export class ClientSmsManuels {
  private readonly http = inject(HttpClient);

  messages(): Observable<SmsATransmettre[]> {
    return this.http.get<SmsATransmettre[]>(SMS);
  }

  marquerTransmis(id: string): Observable<SmsATransmettre> {
    return this.http.post<SmsATransmettre>(`${SMS}/${id}/transmis`, null);
  }
}
