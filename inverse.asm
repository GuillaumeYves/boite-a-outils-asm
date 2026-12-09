; inverse.asm : filtre Unix qui lit une ligne de 256 caractères au plus,
; terminée ou non par un saut de ligne, et l'écrit à l'envers suivie d'un
; saut de ligne. Une entrée vide n'écrit rien.

MAX_LINE    equ 256             ; longueur maximale d'une ligne
BUFFER_SIZE equ MAX_LINE + 1    ; la ligne et son saut de ligne

section .bss
tampon  resb BUFFER_SIZE        ; ligne lue, inversée sur place

section .text
global _start

_start:
        ; r12 = nombre d'octets lus jusqu'ici.
        xor     r12d, r12d

.read_more:
        ; read(0, tampon + r12, BUFFER_SIZE - r12) : un tube peut livrer la ligne en plusieurs morceaux.
        xor     eax, eax                ; rax = 0 : numéro de read
        xor     edi, edi                ; rdi = 0 : entrée standard
        lea     rsi, [tampon + r12]     ; rsi = suite du tampon
        mov     edx, BUFFER_SIZE
        sub     rdx, r12                ; rdx = place restante
        syscall
        test    rax, rax
        jle     .find_end               ; 0 : fin de l'entrée ; négatif : erreur (traitée au TP 2)
        mov     rbx, r12                ; rbx = début du nouveau morceau
        add     r12, rax                ; r12 = octets lus au total
.scan_new:
        ; Cherche un saut de ligne dans le morceau qui vient d'arriver (au moins un octet).
        cmp     byte [tampon + rbx], 10
        je      .find_end               ; ligne complète : inutile d'attendre la suite
        inc     rbx
        cmp     rbx, r12
        jb      .scan_new
        cmp     r12, BUFFER_SIZE
        jb      .read_more              ; tampon pas encore plein

.find_end:
        test    r12, r12
        jz      .exit                   ; entrée vide : rien à écrire
        ; rbx = longueur de la ligne : position du premier saut de ligne, sinon r12.
        xor     ebx, ebx
.find_loop:
        cmp     rbx, r12
        jae     .clamp                  ; pas de saut de ligne dans ce qui a été lu
        cmp     byte [tampon + rbx], 10
        je      .reverse
        inc     rbx
        jmp     .find_loop
.clamp:
        ; Sans saut de ligne, la ligne garde au plus MAX_LINE caractères.
        cmp     rbx, MAX_LINE
        jbe     .reverse
        mov     ebx, MAX_LINE

.reverse:
        ; Inversion sur place : rsi part du premier caractère, rdi du dernier ;
        ; on échange les deux octets puis on rapproche les pointeurs.
        mov     rsi, tampon
        lea     rdi, [tampon + rbx - 1]
.swap:
        cmp     rsi, rdi
        jae     .add_newline            ; pointeurs croisés : ligne inversée
        mov     al, [rsi]
        mov     dl, [rdi]
        mov     [rsi], dl
        mov     [rdi], al
        inc     rsi
        dec     rdi
        jmp     .swap

.add_newline:
        ; Un seul saut de ligne après la ligne inversée.
        mov     byte [tampon + rbx], 10
        ; r12 = nombre d'octets à écrire, rbx = octets déjà écrits.
        lea     r12, [rbx + 1]
        xor     ebx, ebx
.write_rest:
        ; write peut écrire moins que demandé : on recommence avec le reste.
        mov     eax, 1                  ; rax = 1 : numéro de write
        mov     edi, 1                  ; rdi = 1 : sortie standard
        lea     rsi, [tampon + rbx]     ; rsi = premier octet pas encore écrit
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
