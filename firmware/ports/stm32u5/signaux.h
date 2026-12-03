/*
 * Signaux au porteur (LED RVB, buzzer piézo, vibreur) joués par une tâche à part, pour que le noyau ne soit jamais
 * retenu par une mélodie. Entre deux signaux, la LED donne l'état par un bref éclat toutes les 5 s : vert = relié à
 * la plateforme, bleu = recherche du réseau, rouge = batterie faible.
 */
#ifndef FG_SIGNAUX_H
#define FG_SIGNAUX_H

#include "../fg_port.h"

void signaux_init(void);
void signaux_tache(void *argument);
void signaux_jouer(fg_signal_t signal);

#endif
