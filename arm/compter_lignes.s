// compter_lignes.s : compter_lignes pour ARM 64 bits, syntaxe GNU, convention AAPCS64.

        .text
        .global compter_lignes
        .type   compter_lignes, %function

// compter_lignes(tampon, n)
// Entrées : x0 = adresse du tampon, x1 = nombre d'octets.
// Retour : x0 = nombre d'octets valant 10.
// Registres modifiés : x0, x1, x2, x3 (tous libres). x30 reste intact : aucun appel.
compter_lignes:
        mov     x2, x0                  // x2 = adresse de l'octet courant
        add     x1, x0, x1              // x1 = adresse juste après le dernier octet
        mov     x0, #0                  // x0 = sauts de ligne trouvés
.Lboucle:
        cmp     x2, x1
        b.hs    .Lfin                   // n = 0 : rien à lire
        ldrb    w3, [x2], #1            // charge l'octet, puis avance x2 de 1
        cmp     w3, #10
        cinc    x0, x0, eq              // +1 si l'octet vaut 10, sans saut
        b       .Lboucle
.Lfin:
        ret                             // saute à l'adresse gardée dans x30

        .size   compter_lignes, . - compter_lignes
        .section .note.GNU-stack, "", %progbits
