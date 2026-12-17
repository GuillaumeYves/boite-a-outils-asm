/* texte.h : prototypes C des fonctions de libtexte.a, écrites dans lib.asm. */

#ifndef TEXTE_H
#define TEXTE_H

#include <stddef.h>

/* Compte les octets de la chaîne avant l'octet nul. */
size_t longueur(const char *chaine);

/* Écrit la chaîne sur le descripteur fd par un seul appel à write.
   Renvoie le nombre d'octets écrits, ou -errno : la variable errno n'est pas modifiée. */
long ecrire_chaine(int fd, const char *chaine);

/* Écrit la valeur en décimal dans le tampon, suivie d'un octet nul.
   Le tampon fait au moins 21 octets. Renvoie le nombre de chiffres. */
size_t entier_vers_decimal(unsigned long valeur, char *tampon);

/* Convertit sur place les minuscules ASCII (a à z) des n premiers octets. */
void en_majuscules(char *tampon, size_t n);

/* Compte les sauts de ligne parmi les n premiers octets. */
size_t compter_lignes(const char *tampon, size_t n);

#endif
