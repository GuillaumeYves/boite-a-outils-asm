; majuscules.asm : filtre Unix qui recopie l'entrée standard sur la sortie
; standard en convertissant les minuscules ASCII ('a' à 'z') en majuscules.
; Les autres octets sont recopiés tels quels.

BUFFER_SIZE equ 4096            ; taille d'un bloc lu
CASE_OFFSET equ 'a' - 'A'       ; écart entre minuscule et majuscule : 32

section .bss
tampon  resb BUFFER_SIZE        ; bloc lu, converti sur place puis réécrit

section .text
global _start

_start:
.read_block:
        ; read(0, tampon, BUFFER_SIZE) : rax reçoit le nombre d'octets lus.
        xor     eax, eax                ; rax = 0 : numéro de read
        xor     edi, edi                ; rdi = 0 : entrée standard
        mov     rsi, tampon             ; rsi = adresse du tampon
        mov     edx, BUFFER_SIZE        ; rdx = nombre maximal d'octets
        syscall
        test    rax, rax
        jle     .exit                   ; 0 : fin de l'entrée ; négatif : erreur (traitée au TP 2)

        ; r12 = nombre d'octets du bloc, hors de rax, rcx et r11 que syscall écrase.
        mov     r12, rax
        ; rbx = indice de l'octet courant dans le tampon.
        xor     ebx, ebx

.convert:
        ; Un octet entre 'a' et 'z' (comparaison non signée) devient majuscule.
        movzx   eax, byte [tampon + rbx] ; al = octet courant, reste de rax à zéro
        cmp     al, 'a'
        jb      .next                   ; avant 'a' : inchangé
        cmp     al, 'z'
        ja      .next                   ; après 'z' : inchangé
        sub     al, CASE_OFFSET         ; 'a' (97) devient 'A' (65)
        mov     [tampon + rbx], al
.next:
        inc     rbx
        cmp     rbx, r12
        jb      .convert                ; tant que rbx < octets lus

        ; write(1, tampon, r12) : réécrit le bloc converti.
        mov     eax, 1                  ; rax = 1 : numéro de write
        mov     edi, 1                  ; rdi = 1 : sortie standard
        mov     rsi, tampon             ; rsi = adresse du bloc
        mov     rdx, r12                ; rdx = taille du bloc
        syscall
        jmp     .read_block             ; bloc suivant

.exit:
        ; exit(0)
        mov     eax, 60                 ; rax = 60 : numéro de exit
        xor     edi, edi                ; rdi = 0 : code de retour
        syscall
