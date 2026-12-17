; lib.asm : fonctions communes aux filtres, conformes à la convention
; System V AMD64 (arguments dans rdi, rsi, rdx, retour dans rax ; rbx, rbp
; et r12 à r15 rendus intacts ; rsp multiple de 16 à chaque call).

SYS_WRITE   equ 1
SYS_OPEN    equ 2
O_RDONLY    equ 0
ECART_CASSE equ 'a' - 'A'       ; écart entre minuscule et majuscule : 32

default rel                     ; adresses relatives à rip, exigées par un exécutable PIE

section .text
global longueur
global ecrire_chaine
global entier_vers_decimal
global en_majuscules
global compter_lignes
global ouvrir_entree

; longueur(chaine)
; Rôle : compte les octets d'une chaîne terminée par un octet nul.
; Entrée : rdi = adresse de la chaîne.
; Retour : rax = nombre d'octets avant l'octet nul.
; Registres modifiés : rax.
longueur:
        xor     eax, eax                ; rax sert d'indice et de résultat
.suivant:
        cmp     byte [rdi + rax], 0
        je      .fin
        inc     rax
        jmp     .suivant
.fin:
        ret

; ecrire_chaine(fd, chaine)
; Rôle : écrit une chaîne terminée par un octet nul sur un descripteur.
; Entrées : edi = descripteur, rsi = adresse de la chaîne.
; Retour : rax = retour de write, octets écrits ou -errno.
; Registres modifiés : rax, rcx, rdx, rsi, rdi, r11.
ecrire_chaine:
        push    rbp                     ; prologue : rsp redevient multiple de 16
        mov     rbp, rsp
        push    rbx                     ; deux registres préservés pour garder
        push    r12                     ; les arguments au-delà du call
        mov     ebx, edi                ; rbx = descripteur
        mov     r12, rsi                ; r12 = adresse de la chaîne
        mov     rdi, rsi
        call    longueur                ; rsp multiple de 16 : 8 + 3 push de 8
        mov     rdx, rax                ; write(fd, chaine, longueur)
        mov     eax, SYS_WRITE
        mov     edi, ebx
        mov     rsi, r12
        syscall
        pop     r12                     ; restaurés dans l'ordre inverse
        pop     rbx
        pop     rbp
        ret

; entier_vers_decimal(valeur, tampon)
; Rôle : écrit un entier non signé en décimal, suivi d'un octet nul.
; Entrées : rdi = valeur, rsi = tampon d'au moins 21 octets (20 chiffres et le nul).
; Retour : rax = nombre de chiffres écrits.
; Registres modifiés : rax, rcx, rdx, r8, r9.
entier_vers_decimal:
        mov     ecx, 10                 ; rcx = diviseur
        ; Premier passage : compte les chiffres pour savoir où finit le texte.
        mov     rax, rdi
        xor     r8d, r8d                ; r8 = nombre de chiffres
.compter:
        xor     edx, edx                ; rdx:rax = rax
        div     rcx
        inc     r8
        test    rax, rax
        jnz     .compter                  ; au moins un tour : 0 donne un chiffre
        ; Second passage : remplit le tampon par la fin, unités d'abord.
        lea     r9, [rsi + r8]          ; r9 = juste après le dernier chiffre
        mov     byte [r9], 0
        mov     rax, rdi
.remplir:
        xor     edx, edx
        div     rcx                     ; rax = quotient, rdx = chiffre des unités
        add     dl, '0'                 ; chiffre -> caractère
        dec     r9
        mov     [r9], dl
        test    rax, rax
        jnz     .remplir
        mov     rax, r8
        ret

; en_majuscules(tampon, n)
; Rôle : convertit sur place les minuscules ASCII ('a' à 'z') en majuscules.
; Entrées : rdi = adresse du tampon, rsi = nombre d'octets.
; Retour : aucun.
; Registres modifiés : rax, rcx.
en_majuscules:
        xor     ecx, ecx                ; rcx = indice de l'octet courant
.boucle:
        cmp     rcx, rsi
        jae     .fin                   ; n = 0 : rien à faire
        movzx   eax, byte [rdi + rcx]
        cmp     al, 'a'                 ; comparaisons non signées
        jb      .suivant
        cmp     al, 'z'
        ja      .suivant
        sub     al, ECART_CASSE
        mov     [rdi + rcx], al
.suivant:
        inc     rcx
        jmp     .boucle
.fin:
        ret

; compter_lignes(tampon, n)
; Rôle : compte les sauts de ligne d'un tampon.
; Entrées : rdi = adresse du tampon, rsi = nombre d'octets.
; Retour : rax = nombre d'octets valant 10.
; Registres modifiés : rax, rcx.
compter_lignes:
        xor     eax, eax                ; rax = sauts de ligne trouvés
        xor     ecx, ecx                ; rcx = indice de l'octet courant
.boucle:
        cmp     rcx, rsi
        jae     .fin
        cmp     byte [rdi + rcx], 10
        jne     .suivant
        inc     rax
.suivant:
        inc     rcx
        jmp     .boucle
.fin:
        ret

; ouvrir_entree(argc, argv)
; Rôle : choisit le descripteur à lire, l'entrée standard ou le fichier argv[1].
; Entrées : rdi = argc, rsi = adresse de argv[0].
; Retour : rax = 0 sans argument, sinon retour de open(argv[1], O_RDONLY),
;          descripteur ou -errno.
; Registres modifiés : rax, rcx, rsi, rdi, r11.
ouvrir_entree:
        xor     eax, eax                ; 0 : descripteur de l'entrée standard
        cmp     rdi, 2
        jb      .fin                   ; argc < 2 : pas de fichier en argument
        mov     rdi, [rsi + 8]          ; rdi = argv[1]
        mov     esi, O_RDONLY
        mov     eax, SYS_OPEN
        syscall
.fin:
        ret

; Pile non exécutable : sans cette section, l'éditeur de liens avertit.
section .note.GNU-stack noalloc noexec nowrite progbits
