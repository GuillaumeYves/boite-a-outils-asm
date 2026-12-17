/* reference.c : équivalents en C de en_majuscules et compter_lignes.
   Compilé en -O0 et en -O2 pour comparer le code de GCC à lib.asm. */

#include "reference.h"

void en_majuscules_c(char *tampon, size_t n)
{
    for (size_t i = 0; i < n; i++) {
        if (tampon[i] >= 'a' && tampon[i] <= 'z')
            tampon[i] -= 'a' - 'A';
    }
}

size_t compter_lignes_c(const char *tampon, size_t n)
{
    size_t lignes = 0;

    for (size_t i = 0; i < n; i++) {
        if (tampon[i] == '\n')
            lignes++;
    }
    return lignes;
}
