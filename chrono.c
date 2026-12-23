/* chrono.c : compare les temps de lib.asm et de reference.c sur 16 Mio de texte.
   Sept essais par fonction, médiane en millisecondes. */

#include <stdio.h>
#include <stdlib.h>
#include <time.h>

#include "reference.h"
#include "texte.h"

#define TAILLE (16u * 1024 * 1024)
#define NB_ESSAIS 7

/* Remplit le tampon d'un texte pseudo-aléatoire, identique à chaque appel :
   minuscules, majuscules, espaces et fins de ligne. */
static void remplir(char *tampon)
{
    static const char alphabet[64] = "abcdefghijklmnopqrstuvwxyzabcdefghijklmnop"
                                     "ABCDEFGHIJKLMNOP     \n";
    unsigned int graine = 42;

    for (size_t i = 0; i < TAILLE; i++) {
        graine = graine * 1103515245u + 12345u;
        tampon[i] = alphabet[graine >> 26]; /* 6 bits de poids fort : 0 à 63 */
    }
}

static double maintenant_ms(void)
{
    struct timespec t;

    clock_gettime(CLOCK_MONOTONIC, &t);
    return (double)t.tv_sec * 1e3 + (double)t.tv_nsec / 1e6;
}

static int comparer(const void *a, const void *b)
{
    double x = *(const double *)a;
    double y = *(const double *)b;

    return (x > y) - (x < y);
}

static double mediane(double *durees)
{
    qsort(durees, NB_ESSAIS, sizeof *durees, comparer);
    return durees[NB_ESSAIS / 2];
}

/* Le remplissage se fait avant chaque essai, hors de la zone chronométrée. */
static double mesurer_majuscules(void (*fonction)(char *, size_t), char *tampon)
{
    double durees[NB_ESSAIS];

    for (int i = 0; i < NB_ESSAIS; i++) {
        remplir(tampon);
        double debut = maintenant_ms();
        fonction(tampon, TAILLE);
        durees[i] = maintenant_ms() - debut;
    }
    return mediane(durees);
}

static double mesurer_lignes(size_t (*fonction)(const char *, size_t), const char *tampon,
                             size_t *lignes)
{
    double durees[NB_ESSAIS];

    for (int i = 0; i < NB_ESSAIS; i++) {
        double debut = maintenant_ms();
        *lignes = fonction(tampon, TAILLE);
        durees[i] = maintenant_ms() - debut;
    }
    return mediane(durees);
}

int main(int argc, char **argv)
{
    char *tampon = malloc(TAILLE);
    size_t lignes_asm, lignes_c;

    (void)argc;
    if (tampon == NULL) {
        fputs("chrono : mémoire insuffisante\n", stderr);
        return 1;
    }
    printf("%s : 16 Mio, médiane de %d essais\n", argv[0], NB_ESSAIS);
    printf("en_majuscules    NASM : %7.2f ms\n", mesurer_majuscules(en_majuscules, tampon));
    printf("en_majuscules_c  C    : %7.2f ms\n", mesurer_majuscules(en_majuscules_c, tampon));

    remplir(tampon);
    printf("compter_lignes   NASM : %7.2f ms\n", mesurer_lignes(compter_lignes, tampon, &lignes_asm));
    printf("compter_lignes_c C    : %7.2f ms\n", mesurer_lignes(compter_lignes_c, tampon, &lignes_c));
    free(tampon);

    if (lignes_asm != lignes_c) {
        fputs("chrono : les deux versions ne comptent pas le même nombre de lignes\n", stderr);
        return 1;
    }
    return 0;
}
