; compte.asm : filtre Unix qui lit tout un fichier, ou l'entrée standard, puis
; affiche sur une ligne le nombre d'octets, de lignes et de mots, séparés par un
; espace. Un mot est une suite de caractères autres que l'espace, la tabulation
; et le saut de ligne.

SYS_READ      equ 0             ; numéros des appels système
SYS_CLOSE     equ 3
SYS_EXIT      equ 60
TAILLE_TAMPON equ 4096          ; taille d'un bloc lu
TAILLE_SORTIE equ 64            ; 3 nombres de 20 chiffres au plus, 3 séparateurs, 1 octet nul
OCTETS        equ 0             ; indices dans le tableau compteurs
LIGNES        equ 1
MOTS          equ 2
NB_COMPTEURS  equ 3

extern ouvrir_entree
extern compter_lignes
extern entier_vers_decimal
extern ecrire_chaine

section .rodata
msg_usage     db "compte : usage : compte [FICHIER]", 10, 0
msg_ouverture db "compte : impossible d'ouvrir le fichier", 10, 0
msg_lecture   db "compte : impossible de lire l'entrée", 10, 0
msg_ecriture  db "compte : impossible d'écrire le résultat", 10, 0

section .data
compteurs dq 0, 0, 0            ; octets, lignes, mots

section .bss
tampon  resb TAILLE_TAMPON      ; bloc lu
sortie  resb TAILLE_SORTIE      ; ligne de résultat

section .text
global _start

_start:
        mov     rdi, [rsp]              ; rdi = argc
        lea     rsi, [rsp + 8]          ; rsi = adresse de argv[0]
        cmp     rdi, 2
        ja      .erreur_usage           ; plus d'un argument
        call    ouvrir_entree
        test    rax, rax
        jl      .erreur_ouverture       ; négatif : open a échoué
        mov     r14, rax                ; r14 = descripteur à lire
        ; r13 = 1 si le dernier octet lu fait partie d'un mot, 0 sinon. Il survit d'un
        ; bloc à l'autre : un mot coupé entre deux blocs n'est compté qu'une fois.
        xor     r13d, r13d

.lire_bloc:
        ; read(r14, tampon, TAILLE_TAMPON)
        mov     eax, SYS_READ
        mov     edi, r14d
        mov     rsi, tampon
        mov     edx, TAILLE_TAMPON
        syscall
        test    rax, rax
        jl      .erreur_lecture         ; négatif : read a échoué
        je      .fermer                 ; 0 : fin de l'entrée
        mov     r12, rax                ; r12 = octets du bloc, préservé par les appels
        add     [compteurs + OCTETS*8], r12

        mov     rdi, tampon
        mov     rsi, r12
        call    compter_lignes
        add     [compteurs + LIGNES*8], rax

        ; Compte les mots : rbx = indice de l'octet courant.
        xor     ebx, ebx
.examiner:
        movzx   eax, byte [tampon + rbx]
        cmp     al, ' '
        je      .separateur
        cmp     al, 9                   ; tabulation
        je      .separateur
        cmp     al, 10                  ; saut de ligne
        je      .separateur
        ; Un mot commence seulement si l'octet précédent n'était pas dans un mot.
        test    r13, r13
        jnz     .suivant
        inc     qword [compteurs + MOTS*8]
        mov     r13d, 1
        jmp     .suivant
.separateur:
        xor     r13d, r13d              ; hors d'un mot
.suivant:
        inc     rbx
        cmp     rbx, r12
        jb      .examiner
        jmp     .lire_bloc

.fermer:
        test    r14, r14
        jz      .afficher               ; entrée standard : rien à fermer
        mov     eax, SYS_CLOSE
        mov     edi, r14d
        syscall

.afficher:
        ; rbx = indice du compteur, r12 = prochaine place libre dans sortie.
        xor     ebx, ebx
        mov     r12, sortie
.nombre:
        mov     rdi, [compteurs + rbx*8]
        mov     rsi, r12
        call    entier_vers_decimal
        add     r12, rax                ; avance du nombre de chiffres
        mov     byte [r12], ' '         ; remplace l'octet nul
        inc     r12
        inc     rbx
        cmp     rbx, NB_COMPTEURS
        jb      .nombre
        mov     byte [r12 - 1], 10      ; le dernier espace devient un saut de ligne
        mov     byte [r12], 0

        mov     edi, 1                  ; sortie standard
        mov     rsi, sortie
        call    ecrire_chaine
        sub     r12, sortie             ; r12 = longueur de la ligne
        cmp     rax, r12
        jl      .erreur_ecriture        ; erreur (négatif) ou ligne incomplète

        mov     eax, SYS_EXIT
        xor     edi, edi                ; code 0 : succès
        syscall

; Erreurs : choisit le message, l'écrit sur le descripteur 2, sort avec le code 1.
.erreur_usage:
        mov     rsi, msg_usage
        jmp     .echec
.erreur_ouverture:
        mov     rsi, msg_ouverture
        jmp     .echec
.erreur_lecture:
        mov     rsi, msg_lecture
        jmp     .echec
.erreur_ecriture:
        mov     rsi, msg_ecriture
.echec:
        mov     edi, 2                  ; sortie d'erreur
        call    ecrire_chaine
        mov     eax, SYS_EXIT
        mov     edi, 1
        syscall

; Pile non exécutable : sans cette section, l'éditeur de liens avertit.
section .note.GNU-stack noalloc noexec nowrite progbits
