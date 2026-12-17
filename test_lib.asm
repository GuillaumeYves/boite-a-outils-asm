; test_lib.asm : teste les fonctions de lib.asm. Sort avec le code 0, ou avec le
; numéro de la première vérification en échec.

SYS_EXIT   equ 60
REPERE_RBX equ 0x11111111       ; valeurs repères des six registres préservés
REPERE_RBP equ 0x22222222
REPERE_R12 equ 0x33333333
REPERE_R13 equ 0x44444444
REPERE_R14 equ 0x55555555
REPERE_R15 equ 0x66666666

extern longueur
extern ecrire_chaine
extern entier_vers_decimal
extern en_majuscules
extern compter_lignes
extern ouvrir_entree

; verifier NUMERO, OBTENU, ATTENDU : sort avec NUMERO si les valeurs diffèrent.
%macro verifier 3
        cmp     %2, %3
        mov     edi, %1                 ; mov ne modifie pas les drapeaux de cmp
        jne     echec
%endmacro

; verifier_texte NUMERO, OBTENU, ATTENDU : même chose avec deux chaînes.
%macro verifier_texte 3
        mov     rdi, %2
        mov     rsi, %3
        call    identiques
        verifier %1, rax, 1
%endmacro

section .rodata
vide       db 0
quatre     db "@az{", 0
lignes     db "a", 10, 10, "b", 10
attendu_0  db "0", 0
attendu_3  db "427", 0
attendu_20 db "18446744073709551615", 0
attendu_maj db "@AZ{", 0
absent     db "fichier-absent.txt", 0
message    db "test_lib : toutes les fonctions répondent", 10, 0
LONGUEUR_MESSAGE equ $ - message - 1

section .data
texte      db "@az{", 0         ; converti sur place par en_majuscules
intact     db "abc", 0
arguments  dq vide, absent, 0   ; faux argv : programme, fichier absent

section .bss
tampon     resb 21

section .text
global _start

_start:
        mov     ebx, REPERE_RBX
        mov     ebp, REPERE_RBP
        mov     r12d, REPERE_R12
        mov     r13d, REPERE_R13
        mov     r14d, REPERE_R14
        mov     r15d, REPERE_R15

        ; longueur
        mov     rdi, vide
        call    longueur
        verifier 1, rax, 0
        mov     rdi, quatre
        call    longueur
        verifier 2, rax, 4

        ; entier_vers_decimal : 0, une valeur courante, le plus grand entier
        xor     edi, edi
        mov     rsi, tampon
        call    entier_vers_decimal
        verifier 3, rax, 1
        verifier_texte 4, tampon, attendu_0
        mov     edi, 427
        mov     rsi, tampon
        call    entier_vers_decimal
        verifier 5, rax, 3
        verifier_texte 6, tampon, attendu_3
        mov     rdi, -1                 ; non signé : 2^64 - 1
        mov     rsi, tampon
        call    entier_vers_decimal
        verifier 7, rax, 20
        verifier_texte 8, tampon, attendu_20

        ; en_majuscules : les voisins de 'a' et 'z' ne changent pas ; n = 0 ne change rien
        mov     rdi, texte
        mov     esi, 4
        call    en_majuscules
        verifier_texte 9, texte, attendu_maj
        mov     rdi, intact
        xor     esi, esi
        call    en_majuscules
        verifier 10, byte [intact], 'a'

        ; compter_lignes
        mov     rdi, lignes
        xor     esi, esi
        call    compter_lignes
        verifier 11, rax, 0
        mov     rdi, lignes
        mov     esi, 5
        call    compter_lignes
        verifier 12, rax, 3

        ; ouvrir_entree : sans argument, puis avec un fichier absent
        mov     edi, 1
        mov     rsi, arguments
        call    ouvrir_entree
        verifier 13, rax, 0
        mov     edi, 2
        mov     rsi, arguments
        call    ouvrir_entree
        verifier 14, rax, -2            ; -ENOENT

        ; ecrire_chaine
        mov     edi, 1
        mov     rsi, message
        call    ecrire_chaine
        verifier 15, rax, LONGUEUR_MESSAGE

        ; Les six registres préservés doivent être intacts.
        verifier 16, rbx, REPERE_RBX
        verifier 17, rbp, REPERE_RBP
        verifier 18, r12, REPERE_R12
        verifier 19, r13, REPERE_R13
        verifier 20, r14, REPERE_R14
        verifier 21, r15, REPERE_R15

        xor     edi, edi                ; tout est juste : code 0
; echec : edi contient déjà le code de sortie.
echec:
        mov     eax, SYS_EXIT
        syscall

; identiques(a, b)
; Rôle : compare deux chaînes terminées par un octet nul.
; Entrées : rdi et rsi = adresses des chaînes.
; Retour : rax = 1 si elles sont identiques, 0 sinon.
; Registres modifiés : rax, rcx, rdx.
identiques:
        xor     eax, eax
        xor     ecx, ecx                ; rcx = indice
.boucle:
        mov     dl, [rdi + rcx]
        cmp     dl, [rsi + rcx]
        jne     .fin                    ; différence : rax reste à 0
        inc     rcx
        test    dl, dl
        jnz     .boucle
        inc     eax                     ; octet nul atteint des deux côtés
.fin:
        ret

; Pile non exécutable : sans cette section, l'éditeur de liens avertit.
section .note.GNU-stack noalloc noexec nowrite progbits
