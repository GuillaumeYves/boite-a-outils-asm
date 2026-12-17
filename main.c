/* main.c : démonstration de libtexte, les cinq fonctions appelées depuis le C. */

#include "texte.h"

#define SORTIE_STANDARD 1
#define TAILLE_DECIMAL 21 /* 20 chiffres au plus et l'octet nul */

/* Affiche « libellé : valeur » sur une ligne. */
static void afficher_valeur(const char *libelle, size_t valeur)
{
    char decimal[TAILLE_DECIMAL];

    entier_vers_decimal(valeur, decimal);
    ecrire_chaine(SORTIE_STANDARD, libelle);
    ecrire_chaine(SORTIE_STANDARD, " : ");
    ecrire_chaine(SORTIE_STANDARD, decimal);
    ecrire_chaine(SORTIE_STANDARD, "\n");
}

int main(void)
{
    char texte[] = "Le Lab 42\nassembleur et C\n";
    size_t taille = longueur(texte);

    ecrire_chaine(SORTIE_STANDARD, texte);
    afficher_valeur("octets", taille);
    afficher_valeur("lignes", compter_lignes(texte, taille));
    en_majuscules(texte, taille);
    ecrire_chaine(SORTIE_STANDARD, texte);
    return 0;
}
