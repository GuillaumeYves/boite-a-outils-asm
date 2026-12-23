/* test_compter_lignes.c : vérifie la version ARM 64 bits de compter_lignes. */

#include <stdio.h>

#include "../texte.h"

static int verifier(const char *nom, size_t obtenu, size_t attendu)
{
    printf("%s : %s (%zu)\n", obtenu == attendu ? "ok" : "ÉCHEC", nom, obtenu);
    return obtenu != attendu;
}

int main(void)
{
    int echecs = 0;

    echecs += verifier("n nul", compter_lignes("\n", 0), 0);
    echecs += verifier("aucune ligne", compter_lignes("abc", 3), 0);
    echecs += verifier("lignes vides et fin", compter_lignes("a\n\nb\n", 5), 3);
    echecs += verifier("rien après n", compter_lignes("a\nb\n", 3), 1);
    return echecs > 0;
}
