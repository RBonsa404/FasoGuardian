/*
 * Capteurs du bracelet : bouton SOS, boucle de la sangle, électrode de peau (TSC), accéléromètre LIS2DW12
 * (mouvement, chute libre), jauge MAX17048, chargeur BQ25180. Tout est lu par la tâche du bracelet.
 */
#ifndef FG_CAPTEURS_H
#define FG_CAPTEURS_H

#include <stdbool.h>
#include <stdint.h>

/* Réglage de l'accéléromètre et du chargeur ; faux si l'un d'eux ne répond pas (le bracelet continue sans). */
bool capteurs_init(void);

/* Une fois par seconde : jauge, chargeur, accéléromètre, électrode. */
void capteurs_relever(void);

bool capteurs_bouton(void);
bool capteurs_boucle_fermee(void);
bool capteurs_contact_peau(void);
/* Aucun mouvement depuis 60 s. */
bool capteurs_immobile(void);
/* Mouvement vu depuis le dernier appel. */
bool capteurs_mouvement(void);
/* Chute libre vue depuis le dernier appel. */
bool capteurs_chute(void);
/* Pour cent, ou -1 si la jauge ne répond pas (pas de batterie). */
int capteurs_batterie(void);
/* Alimentation de charge présente. */
bool capteurs_en_charge(void);

#endif
