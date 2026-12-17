; majuscules.asm : filtre Unix qui recopie un fichier, ou l'entrée standard, sur
; la sortie standard en convertissant les minuscules ASCII ('a' à 'z') en
; majuscules. Les autres octets sont recopiés tels quels.

SYS_READ      equ 0             ; numéros des appels système
SYS_WRITE     equ 1
SYS_CLOSE     equ 3
SYS_EXIT      equ 60
TAILLE_TAMPON equ 4096          ; taille d'un bloc lu

extern ouvrir_entree
extern en_majuscules
extern ecrire_chaine

section .rodata
msg_usage     db "majuscules : usage : majuscules [FICHIER]", 10, 0
msg_ouverture db "majuscules : impossible d'ouvrir le fichier", 10, 0
msg_lecture   db "majuscules : impossible de lire l'entrée", 10, 0
msg_ecriture  db "majuscules : impossible d'écrire le résultat", 10, 0

section .bss
tampon  resb TAILLE_TAMPON      ; bloc lu, converti sur place puis réécrit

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

.lire_bloc:
        ; read(r13, tampon, TAILLE_TAMPON)
        mov     eax, SYS_READ
        mov     edi, r13d
        mov     rsi, tampon
        mov     edx, TAILLE_TAMPON
        syscall
        test    rax, rax
        jl      .erreur_lecture         ; négatif : read a échoué
        je      .fin                    ; 0 : fin de l'entrée
        mov     r12, rax                ; r12 = octets du bloc, préservé par les appels

        mov     rdi, tampon
        mov     rsi, r12
        call    en_majuscules

        ; write peut écrire moins que demandé : rbx compte les octets déjà écrits.
        xor     ebx, ebx
.ecrire_reste:
        mov     eax, SYS_WRITE
        mov     edi, 1                  ; sortie standard
        lea     rsi, [tampon + rbx]     ; premier octet pas encore écrit
        mov     rdx, r12
        sub     rdx, rbx                ; octets restants
        syscall
        test    rax, rax
        jle     .erreur_ecriture        ; rien n'a été écrit
        add     rbx, rax
        cmp     rbx, r12
        jb      .ecrire_reste
        jmp     .lire_bloc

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
