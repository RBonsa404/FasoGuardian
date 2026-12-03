/*
 * Lecture des réponses du A7670E (heure, position, champs numériques), sans matériel ni FreeRTOS : ces fonctions
 * sont essayées sur machine hôte (essais/essais_port.c) avec des réponses relevées dans le manuel AT de SIMCom.
 */
#ifndef FG_ANALYSE_AT_H
#define FG_ANALYSE_AT_H

#include <stdbool.h>
#include <stdint.h>

#include "../../noyau/fg_types.h"

#define AT_SANS_VALEUR (-1000)

/* Entier qui suit le `rang`-ième séparateur « , » après « +XXX: » ; AT_SANS_VALEUR s'il manque. */
int at_champ_entier(const char *texte, int rang);

/* Jours depuis le 1er janvier 1970 (algorithme « days_from_civil » de H. Hinnant). */
int32_t at_jours_depuis_1970(int32_t annee, int32_t mois, int32_t jour);

/* « +CCLK: "26/11/26,14:03:22+00" » (heure locale, décalage en quarts d'heure) → heure Unix UTC. Faux tant que
 * le module n'a pas reçu l'heure du réseau (son horloge part de 1970 ou 1980). */
bool at_heure_cclk(const char *reponse, uint32_t *heure_unix);

/* Degrés × 100 000 depuis « ddmm.mmmmmm » (« dddmm.mmmmmm » en longitude) ou depuis des degrés décimaux. */
bool at_coordonnee(const char *texte, bool longitude, int32_t *e5);

/*
 * « +CGNSSINFO: … » → position. `reponse` est découpée sur place. `heure` est l'heure courante ; l'heure UTC du point,
 * si elle est lisible, la remplace et est rendue dans `heure_point`. Faux sans point ou sans heure.
 */
bool at_position_gnss(char *reponse, uint32_t heure, fg_position_t *position, uint32_t *heure_point);

#endif
