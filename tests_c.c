/* tests_c.c : compare les fonctions de libtexte à la libc.
   Affiche une ligne par vérification, sort avec le code 1 si l'une échoue. */

#include <ctype.h>
#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#include "texte.h"

#define TAILLE_DECIMAL 21
#define NB_OCTETS 256 /* toutes les valeurs possibles d'un octet */

static int echecs = 0;

static void verifier(const char *nom, int juste)
{
    printf("%s : %s\n", juste ? "ok" : "ÉCHEC", nom);
    if (!juste)
        echecs++;
}

/* Oracle : strlen. */
static void tester_longueur(const char *nom, const char *chaine)
{
    verifier(nom, longueur(chaine) == strlen(chaine));
}

/* Oracle : snprintf avec %lu. Le tampon est rempli de '#' avant l'appel,
   pour qu'un octet nul final oublié se voie. */
static void tester_decimal(const char *nom, unsigned long valeur)
{
    char obtenu[TAILLE_DECIMAL + 1];
    char attendu[TAILLE_DECIMAL];
    int chiffres = snprintf(attendu, sizeof attendu, "%lu", valeur);

    memset(obtenu, '#', TAILLE_DECIMAL);
    obtenu[TAILLE_DECIMAL] = '\0';
    size_t retour = entier_vers_decimal(valeur, obtenu);
    verifier(nom, retour == (size_t)chiffres && strcmp(obtenu, attendu) == 0);
}

/* Oracle : toupper, dans la locale C. Seuls les n premiers octets sont convertis,
   mais toute la taille est comparée : rien ne doit changer au-delà de n. */
static void tester_majuscules(const char *nom, const char *texte, size_t taille, size_t n)
{
    char obtenu[NB_OCTETS];
    char attendu[NB_OCTETS];

    memcpy(obtenu, texte, taille);
    memcpy(attendu, texte, taille);
    for (size_t i = 0; i < n; i++)
        attendu[i] = (char)toupper((unsigned char)attendu[i]);
    en_majuscules(obtenu, n);
    verifier(nom, memcmp(obtenu, attendu, taille) == 0);
}

/* Oracle : memchr, appelé jusqu'au dernier saut de ligne. */
static void tester_lignes(const char *nom, const char *texte, size_t n)
{
    size_t attendu = 0;
    const char *fin = texte + n;
    const char *p = texte;

    while (p < fin && (p = memchr(p, '\n', (size_t)(fin - p))) != NULL) {
        attendu++;
        p++;
    }
    verifier(nom, compter_lignes(texte, n) == attendu);
}

/* Écrit dans un tube, puis relit et compare avec la chaîne d'origine. */
static void tester_ecriture(const char *nom, const char *chaine)
{
    int tube[2];
    char relu[NB_OCTETS];
    size_t taille = strlen(chaine);

    if (pipe(tube) != 0) {
        verifier(nom, 0);
        return;
    }
    long ecrits = ecrire_chaine(tube[1], chaine);
    close(tube[1]);
    ssize_t lus = read(tube[0], relu, sizeof relu);
    close(tube[0]);
    verifier(nom, ecrits == (long)taille && lus == (ssize_t)taille &&
                      memcmp(relu, chaine, taille) == 0);
}

int main(void)
{
    char octets[NB_OCTETS];
    for (int i = 0; i < NB_OCTETS; i++)
        octets[i] = (char)i;

    tester_longueur("longueur : chaîne vide", "");
    tester_longueur("longueur : un caractère", "a");
    tester_longueur("longueur : texte avec accents", "Le Lab 42, été compris\n");

    tester_decimal("entier_vers_decimal : 0", 0);
    tester_decimal("entier_vers_decimal : 9", 9);
    tester_decimal("entier_vers_decimal : 10", 10);
    tester_decimal("entier_vers_decimal : 427", 427);
    tester_decimal("entier_vers_decimal : ULONG_MAX", ULONG_MAX);

    tester_majuscules("en_majuscules : voisins @ [ ` {", "@[`{AZaz", 8, 8);
    tester_majuscules("en_majuscules : les 256 octets", octets, NB_OCTETS, NB_OCTETS);
    tester_majuscules("en_majuscules : n nul", "abc", 3, 0);
    tester_majuscules("en_majuscules : rien après n", "abcdef", 6, 3);

    tester_lignes("compter_lignes : n nul", "\n\n", 0);
    tester_lignes("compter_lignes : aucune ligne", "abc", 3);
    tester_lignes("compter_lignes : lignes vides et fin", "a\n\nb\n", 5);
    tester_lignes("compter_lignes : rien après n", "a\nb\n", 3);
    tester_lignes("compter_lignes : les 256 octets", octets, NB_OCTETS);

    tester_ecriture("ecrire_chaine : texte relu dans un tube", "Le Lab 42\n");
    verifier("ecrire_chaine : chaîne vide", ecrire_chaine(STDOUT_FILENO, "") == 0);
    verifier("ecrire_chaine : descripteur invalide", ecrire_chaine(-1, "a") == -EBADF);

    if (echecs > 0) {
        printf("tests_c : %d vérification(s) en échec\n", echecs);
        return 1;
    }
    puts("tests_c : toutes les vérifications sont passées");
    return 0;
}
