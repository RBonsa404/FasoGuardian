#include "analyse_at.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int at_champ_entier(const char *texte, int rang)
{
    const char *p = strchr(texte, ':');
    if (p == NULL) {
        return AT_SANS_VALEUR;
    }
    p++;
    for (int i = 0; i < rang; i++) {
        p = strchr(p, ',');
        if (p == NULL) {
            return AT_SANS_VALEUR;
        }
        p++;
    }
    while (*p == ' ') {
        p++;
    }
    if ((*p < '0' || *p > '9') && *p != '-') {
        return AT_SANS_VALEUR;
    }
    return atoi(p);
}

int32_t at_jours_depuis_1970(int32_t annee, int32_t mois, int32_t jour)
{
    annee -= mois <= 2 ? 1 : 0;
    int32_t ere = (annee >= 0 ? annee : annee - 399) / 400;
    int32_t annee_ere = annee - ere * 400;
    int32_t jour_annee = (153 * (mois + (mois > 2 ? -3 : 9)) + 2) / 5 + jour - 1;
    int32_t jour_ere = annee_ere * 365 + annee_ere / 4 - annee_ere / 100 + jour_annee;
    return ere * 146097 + jour_ere - 719468;
}

bool at_heure_cclk(const char *reponse, uint32_t *heure_unix)
{
    int aa, mo, jj, hh, mi, ss, decalage;
    char signe;
    const char *guillemet = strchr(reponse, '"');
    if (guillemet == NULL || sscanf(guillemet + 1, "%d/%d/%d,%d:%d:%d%c%d", &aa, &mo, &jj, &hh, &mi, &ss, &signe, &decalage) != 8) {
        return false;
    }
    if (aa < 24 || aa >= 70 || mo < 1 || mo > 12 || jj < 1 || jj > 31 || (signe != '+' && signe != '-')) {
        return false;
    }
    int32_t secondes = at_jours_depuis_1970(2000 + aa, mo, jj) * 86400 + hh * 3600 + mi * 60 + ss;
    secondes -= (signe == '-' ? -1 : 1) * decalage * 15 * 60;
    *heure_unix = (uint32_t)secondes;
    return true;
}

bool at_coordonnee(const char *texte, bool longitude, int32_t *e5)
{
    const char *point = strchr(texte, '.');
    if (point == NULL || point == texte) {
        return false;
    }
    int64_t entier = 0;
    for (const char *p = texte; p < point; p++) {
        if (*p < '0' || *p > '9') {
            return false;
        }
        entier = entier * 10 + (*p - '0');
    }
    int64_t fraction = 0;
    int chiffres = 0;
    for (const char *p = point + 1; *p >= '0' && *p <= '9' && chiffres < 6; p++, chiffres++) {
        fraction = fraction * 10 + (*p - '0');
    }
    for (; chiffres < 6; chiffres++) {
        fraction *= 10;
    }
    bool minutes = (point - texte) >= (longitude ? 5 : 4);
    if (minutes) {
        int64_t degres = entier / 100;
        int64_t minutes_e6 = (entier % 100) * 1000000 + fraction;
        *e5 = (int32_t)(degres * 100000 + minutes_e6 / 600);
    } else {
        *e5 = (int32_t)(entier * 100000 + fraction / 10);
    }
    return true;
}

static int deux_chiffres(const char *p)
{
    return (p[0] - '0') * 10 + (p[1] - '0');
}

bool at_position_gnss(char *reponse, uint32_t heure, fg_position_t *position, uint32_t *heure_point)
{
    memset(position, 0, sizeof *position);
    *heure_point = 0;
    char *champs[24];
    int nombre = 0;
    char *p = strchr(reponse, ':');
    if (p == NULL) {
        return false;
    }
    p++;
    while (*p == ' ') {
        p++;
    }
    champs[nombre++] = p;
    for (; *p != '\0' && nombre < 24; p++) {
        if (*p == ',') {
            *p = '\0';
            champs[nombre++] = p + 1;
        }
    }
    /* Repère : le champ « N » ou « S » ; la latitude le précède, puis viennent longitude, E/W, date, heure,
     * altitude, vitesse, cap, PDOP, HDOP. Le nombre de champs de satellites varie selon le logiciel du module. */
    int ns = -1;
    for (int i = 1; i < nombre; i++) {
        if (strcmp(champs[i], "N") == 0 || strcmp(champs[i], "S") == 0) {
            ns = i;
            break;
        }
    }
    if (ns < 1 || ns + 9 >= nombre) {
        return false;
    }
    int32_t lat, lon;
    if (!at_coordonnee(champs[ns - 1], false, &lat) || !at_coordonnee(champs[ns + 1], true, &lon)) {
        return false;
    }
    if (lat == 0 && lon == 0) {
        return false;
    }
    if (champs[ns][0] == 'S') {
        lat = -lat;
    }
    if (champs[ns + 2][0] == 'W') {
        lon = -lon;
    }
    const char *date = champs[ns + 3];
    const char *temps = champs[ns + 4];
    if (strlen(date) == 6 && strlen(temps) >= 6) {
        int aa = deux_chiffres(date + 4);
        if (aa >= 24 && aa < 70) {
            *heure_point = (uint32_t)(at_jours_depuis_1970(2000 + aa, deux_chiffres(date + 2), deux_chiffres(date)) * 86400
                                      + deux_chiffres(temps) * 3600 + deux_chiffres(temps + 2) * 60 + deux_chiffres(temps + 4));
            heure = *heure_point;
        }
    }
    if (heure == 0U) {
        return false; /* sans heure, la plateforme refuserait le point */
    }
    /* Incertitude : environ 5 m par unité de HDOP. */
    int32_t hdop_e5 = 0;
    int32_t incertitude = at_coordonnee(champs[ns + 9], false, &hdop_e5) && hdop_e5 > 0 ? hdop_e5 * 5 / 100000 : 15;
    position->valide = true;
    position->t = heure;
    position->lat_e5 = lat;
    position->lon_e5 = lon;
    position->acc_m = (uint16_t)(incertitude < 3 ? 3 : incertitude > 999 ? 999 : incertitude);
    position->src = FG_SRC_GNSS;
    return true;
}
