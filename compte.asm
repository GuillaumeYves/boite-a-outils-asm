; compte.asm : filtre Unix qui lit toute l'entrée standard puis affiche sur une
; ligne le nombre d'octets, de lignes et de mots, séparés par un espace.
; Un mot est une suite de caractères autres que l'espace, la tabulation et le
; saut de ligne.

BUFFER_SIZE equ 4096            ; taille d'un bloc lu
OUTPUT_SIZE equ 64              ; 3 nombres de 20 chiffres au plus, 2 espaces, 1 saut de ligne
COUNT_BYTES equ 0               ; indices dans le tableau counts
COUNT_LINES equ 1
COUNT_WORDS equ 2

section .data
counts  dq 0, 0, 0              ; octets, lignes, mots

section .bss
tampon  resb BUFFER_SIZE        ; bloc lu
output  resb OUTPUT_SIZE        ; ligne de résultat, remplie par la fin

section .text
global _start

_start:
        ; r13 = 1 si le dernier octet lu fait partie d'un mot, 0 sinon.
        ; Il survit d'un bloc à l'autre : un mot coupé entre deux blocs n'est compté qu'une fois.
        xor     r13d, r13d

.read_block:
        ; read(0, tampon, BUFFER_SIZE) : rax reçoit le nombre d'octets lus.
        xor     eax, eax                ; rax = 0 : numéro de read
        xor     edi, edi                ; rdi = 0 : entrée standard
        mov     rsi, tampon             ; rsi = adresse du tampon
        mov     edx, BUFFER_SIZE        ; rdx = nombre maximal d'octets
        syscall
        test    rax, rax
        jle     .print                  ; 0 : fin de l'entrée ; négatif : erreur (traitée au TP 2)

        ; r12 = nombre d'octets du bloc, hors de rax, rcx et r11 que syscall écrase.
        mov     r12, rax
        add     [counts + COUNT_BYTES*8], r12 ; chaque octet lu compte
        ; rbx = indice de l'octet courant dans le tampon.
        xor     ebx, ebx

.scan:
        movzx   eax, byte [tampon + rbx] ; al = octet courant, reste de rax à zéro
        cmp     al, 10
        jne     .not_newline
        inc     qword [counts + COUNT_LINES*8] ; un saut de ligne termine une ligne
        jmp     .separator
.not_newline:
        cmp     al, ' '
        je      .separator
        cmp     al, 9                   ; tabulation
        je      .separator
        ; Octet de mot : un nouveau mot commence seulement si le précédent n'en était pas un.
        test    r13, r13
        jnz     .next
        inc     qword [counts + COUNT_WORDS*8]
        mov     r13d, 1
        jmp     .next
.separator:
        xor     r13d, r13d              ; hors d'un mot
.next:
        inc     rbx
        cmp     rbx, r12
        jb      .scan                   ; tant que rbx < octets lus
        jmp     .read_block             ; bloc suivant

.print:
        ; Remplit output par la fin : saut de ligne, puis mots, lignes et octets.
        ; rsi = premier caractère déjà écrit, il recule à chaque caractère ajouté.
        lea     rsi, [output + OUTPUT_SIZE - 1]
        mov     byte [rsi], 10
        ; rcx = diviseur : aucun syscall dans cette boucle, il n'est pas écrasé.
        mov     ecx, 10
        ; r8 = indice du compteur à convertir, de COUNT_WORDS à COUNT_BYTES.
        mov     r8d, COUNT_WORDS
.number:
        mov     rax, [counts + r8*8]    ; rax = nombre à convertir
.digit:
        ; Divisions successives par 10 : chaque reste est un chiffre, unités d'abord.
        xor     edx, edx                ; rdx:rax = rax
        div     rcx                     ; rax = quotient, rdx = chiffre des unités
        add     dl, '0'                 ; chiffre -> caractère
        dec     rsi
        mov     [rsi], dl
        test    rax, rax
        jnz     .digit                  ; au moins un tour : 0 s'affiche 0
        test    r8, r8
        jz      .write                  ; le nombre d'octets est le premier : terminé
        dec     rsi
        mov     byte [rsi], ' '         ; séparateur avant le nombre suivant
        dec     r8
        jmp     .number

.write:
        ; r14 = début du texte, r12 = sa longueur, rbx = octets déjà écrits.
        mov     r14, rsi
        lea     r12, [output + OUTPUT_SIZE]
        sub     r12, rsi
        xor     ebx, ebx
.write_rest:
        ; write peut écrire moins que demandé : on recommence avec le reste.
        mov     eax, 1                  ; rax = 1 : numéro de write
        mov     edi, 1                  ; rdi = 1 : sortie standard
        lea     rsi, [r14 + rbx]        ; rsi = premier octet pas encore écrit
        mov     rdx, r12
        sub     rdx, rbx                ; rdx = octets restants
        syscall
        test    rax, rax
        jle     .exit                   ; erreur d'écriture (traitée au TP 2)
        add     rbx, rax
        cmp     rbx, r12
        jb      .write_rest

.exit:
        ; exit(0)
        mov     eax, 60                 ; rax = 60 : numéro de exit
        xor     edi, edi                ; rdi = 0 : code de retour
        syscall
