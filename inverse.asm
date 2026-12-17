; inverse.asm : filtre Unix qui lit, dans un fichier ou sur l'entrée standard, une
; ligne de 256 caractères au plus, terminée ou non par un saut de ligne, et
; l'écrit à l'envers suivie d'un saut de ligne. Une entrée vide n'écrit rien.

SYS_READ      equ 0             ; numéros des appels système
SYS_WRITE     equ 1
SYS_CLOSE     equ 3
SYS_EXIT      equ 60
LIGNE_MAX     equ 256           ; longueur maximale d'une ligne
TAILLE_TAMPON equ LIGNE_MAX + 1 ; la ligne et son saut de ligne

extern ouvrir_entree
extern ecrire_chaine

section .rodata
msg_usage     db "inverse : usage : inverse [FICHIER]", 10, 0
msg_ouverture db "inverse : impossible d'ouvrir le fichier", 10, 0
msg_lecture   db "inverse : impossible de lire l'entrée", 10, 0
msg_ecriture  db "inverse : impossible d'écrire le résultat", 10, 0

section .bss
tampon  resb TAILLE_TAMPON      ; ligne lue, inversée sur place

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
        mov     r13, rax                ; r13 = descripteur à lire
        ; r12 = nombre d'octets lus jusqu'ici.
        xor     r12d, r12d

.lire_suite:
        ; read(r13, tampon + r12, TAILLE_TAMPON - r12) : un tube peut livrer la ligne en plusieurs morceaux.
        mov     eax, SYS_READ
        mov     edi, r13d
        lea     rsi, [tampon + r12]     ; rsi = suite du tampon
        mov     edx, TAILLE_TAMPON
        sub     rdx, r12                ; rdx = place restante
        syscall
        test    rax, rax
        jl      .erreur_lecture         ; négatif : read a échoué
        je      .chercher_fin           ; 0 : fin de l'entrée
        mov     rbx, r12                ; rbx = début du nouveau morceau
        add     r12, rax                ; r12 = octets lus au total
.examiner:
        ; Cherche un saut de ligne dans le morceau qui vient d'arriver (au moins un octet).
        cmp     byte [tampon + rbx], 10
        je      .chercher_fin           ; ligne complète : inutile d'attendre la suite
        inc     rbx
        cmp     rbx, r12
        jb      .examiner
        cmp     r12, TAILLE_TAMPON
        jb      .lire_suite             ; tampon pas encore plein

.chercher_fin:
        test    r12, r12
        jz      .fin                    ; entrée vide : rien à écrire
        ; rbx = longueur de la ligne : position du premier saut de ligne, sinon r12.
        xor     ebx, ebx
.chercher:
        cmp     rbx, r12
        jae     .plafonner              ; pas de saut de ligne dans ce qui a été lu
        cmp     byte [tampon + rbx], 10
        je      .inverser
        inc     rbx
        jmp     .chercher
.plafonner:
        ; Sans saut de ligne, la ligne garde au plus LIGNE_MAX caractères.
        cmp     rbx, LIGNE_MAX
        jbe     .inverser
        mov     ebx, LIGNE_MAX

.inverser:
        ; Inversion sur place : rsi part du premier caractère, rdi du dernier ;
        ; on échange les deux octets puis on rapproche les pointeurs.
        mov     rsi, tampon
        lea     rdi, [tampon + rbx - 1]
.echanger:
        cmp     rsi, rdi
        jae     .ajouter_saut           ; pointeurs croisés : ligne inversée
        mov     al, [rsi]
        mov     dl, [rdi]
        mov     [rsi], dl
        mov     [rdi], al
        inc     rsi
        dec     rdi
        jmp     .echanger

.ajouter_saut:
        ; Un seul saut de ligne après la ligne inversée.
        mov     byte [tampon + rbx], 10
        ; r12 = nombre d'octets à écrire, rbx = octets déjà écrits.
        lea     r12, [rbx + 1]
        xor     ebx, ebx
.ecrire_reste:
        ; write peut écrire moins que demandé : on recommence avec le reste.
        mov     eax, SYS_WRITE
        mov     edi, 1                  ; sortie standard
        lea     rsi, [tampon + rbx]     ; rsi = premier octet pas encore écrit
        mov     rdx, r12
        sub     rdx, rbx                ; rdx = octets restants
        syscall
        test    rax, rax
        jle     .erreur_ecriture        ; rien n'a été écrit
        add     rbx, rax
        cmp     rbx, r12
        jb      .ecrire_reste

.fin:
        test    r13, r13
        jz      .sortie                 ; entrée standard : rien à fermer
        mov     eax, SYS_CLOSE
        mov     edi, r13d
        syscall
.sortie:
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
