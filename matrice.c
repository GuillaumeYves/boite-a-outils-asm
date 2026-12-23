/* matrice.c : somme une matrice par lignes puis par colonnes, pour mesurer
   l'effet de la localité mémoire. */

#include <stdio.h>
#include <time.h>

#define COTE 4096

static int matrice[COTE][COTE]; /* 64 Mio, trop pour tenir dans les caches */

static double maintenant_ms(void)
{
    struct timespec t;

    clock_gettime(CLOCK_MONOTONIC, &t);
    return (double)t.tv_sec * 1e3 + (double)t.tv_nsec / 1e6;
}

/* Parcourt des cases voisines en mémoire. */
static long sommer_lignes(void)
{
    long somme = 0;

    for (int l = 0; l < COTE; l++)
        for (int c = 0; c < COTE; c++)
            somme += matrice[l][c];
    return somme;
}

/* Saute 16 384 octets (une ligne entière) entre deux cases. */
static long sommer_colonnes(void)
{
    long somme = 0;

    for (int c = 0; c < COTE; c++)
        for (int l = 0; l < COTE; l++)
            somme += matrice[l][c];
    return somme;
}

int main(void)
{
    for (int l = 0; l < COTE; l++)
        for (int c = 0; c < COTE; c++)
            matrice[l][c] = (l + c) % 100;

    double debut = maintenant_ms();
    long par_lignes = sommer_lignes();
    double duree_lignes = maintenant_ms() - debut;

    debut = maintenant_ms();
    long par_colonnes = sommer_colonnes();
    double duree_colonnes = maintenant_ms() - debut;

    printf("matrice : lignes %.2f ms, colonnes %.2f ms, rapport %.1f, sommes %s\n",
           duree_lignes, duree_colonnes, duree_colonnes / duree_lignes,
           par_lignes == par_colonnes ? "égales" : "DIFFÉRENTES");
    return par_lignes == par_colonnes ? 0 : 1;
}
