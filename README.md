# boite-a-outils-asm

Boîte à outils texte écrite en assembleur x86-64 avec NASM : trois filtres sans aucune dépendance, pas même la bibliothèque C, et une bibliothèque statique, `libtexte.a`, que l'on peut appeler depuis le C. Chaque outil est un filtre Unix : il lit un fichier ou l'entrée standard, transforme le texte et écrit sur la sortie standard, en n'utilisant que les appels système `open`, `read`, `write`, `close` et `exit`. Le code commun est regroupé dans une bibliothèque, `lib.asm`.

| Filtre | Rôle | Oracle de test |
|---|---|---|
| `majuscules` | convertit les minuscules ASCII (`a` à `z`) en majuscules, recopie les autres octets | `tr a-z A-Z` |
| `compte` | affiche le nombre d'octets, de lignes et de mots sur une ligne | `wc`, remis dans l'ordre |
| `inverse` | écrit une ligne de 256 caractères au plus à l'envers, suivie d'un saut de ligne | `rev` |

## Structure

```
.
├── lib.asm          bibliothèque de fonctions communes
├── majuscules.asm   filtre majuscules
├── compte.asm       filtre compte
├── inverse.asm      filtre inverse
├── test_lib.asm     tests de la bibliothèque
├── tests.sh         tests des filtres contre les oracles
├── texte.h          prototypes C de libtexte.a
├── main.c           démonstration en C (demo)
├── tests_c.c        tests des fonctions contre la libc
├── reference.c, .h  deux fonctions réécrites en C, pour comparaison
├── chrono.c         temps des versions NASM et C
├── matrice.c        effet de la localité mémoire
├── arm/             compter_lignes pour ARM 64 bits et son test
├── docs/            rapport et listings désassemblés
├── Makefile         construction, tests, désassemblage, mesures, nettoyage
└── README.md
```

Chaque filtre choisit son entrée avec `ouvrir_entree`, la lit par blocs avec `read` jusqu'à la fin, la traite avec les fonctions de la bibliothèque, puis écrit le résultat et sort avec le code 0.

## Bibliothèque

Les fonctions de `lib.asm` suivent la convention System V AMD64 : arguments dans `rdi` et `rsi`, retour dans `rax`, registres `rbx`, `rbp` et `r12` à `r15` rendus intacts.

| Fonction | `rdi` | `rsi` | Retour dans `rax` | Registres modifiés |
|---|---|---|---|---|
| `longueur(chaine)` | adresse de la chaîne | | octets avant l'octet nul | `rax` |
| `ecrire_chaine(fd, chaine)` | descripteur (`edi`) | adresse de la chaîne | octets écrits ou `-errno` | `rax`, `rcx`, `rdx`, `rsi`, `rdi`, `r11` |
| `entier_vers_decimal(valeur, tampon)` | entier non signé | tampon d'au moins 21 octets | nombre de chiffres écrits | `rax`, `rcx`, `rdx`, `r8`, `r9` |
| `en_majuscules(tampon, n)` | adresse du tampon | nombre d'octets | aucun, conversion sur place | `rax`, `rcx` |
| `compter_lignes(tampon, n)` | adresse du tampon | nombre d'octets | nombre de sauts de ligne | `rax`, `rcx` |
| `ouvrir_entree(argc, argv)` | `argc` | adresse de `argv[0]` | 0 sans argument, sinon descripteur ou `-errno` | `rax`, `rcx`, `rsi`, `rdi`, `r11` |

### Appel depuis le C

`libtexte.a` contient `lib.o`, et `texte.h` déclare les cinq premières fonctions du tableau. `ouvrir_entree` reste réservée aux filtres. La bibliothèque se place après le fichier qui l'utilise :

```bash
gcc main.c -L. -ltexte -o demo
```

```
$ ./demo
Le Lab 42
assembleur et C
octets : 26
lignes : 2
LE LAB 42
ASSEMBLEUR ET C
```

## Rapport

[`docs/rapport.md`](docs/rapport.md) compare la version NASM au code produit par GCC en `-O0` et en `-O2` : listings annotés, temps d'exécution, localité mémoire.

## Installation des outils

Sur un poste x86-64 (`uname -m` affiche `x86_64`), tout est natif :

```bash
sudo apt update && sudo apt install -y nasm gcc make gdb strace binutils
```

Sur un poste arm64 (`aarch64`), on assemble quand même, on lie avec un éditeur de liens croisé et on exécute avec l'émulateur QEMU :

```bash
sudo apt update && sudo apt install -y nasm make gcc gdb-multiarch qemu-user \
  binutils-x86-64-linux-gnu gcc-x86-64-linux-gnu libc6-dev-amd64-cross
```

## Construction

```bash
make                  # filtres, libtexte.a et demo
make desassemblage    # écrit les listings dans docs/
make mesures          # lance chrono-O0, chrono-O2 et matrice
make clean            # supprime les objets, l'archive et les exécutables
```

Chaque source est assemblée par `nasm -f elf64 -g -F dwarf` (format objet Linux 64 bits, informations de débogage pour GDB), puis liée par `ld`. Le Makefile choisit les outils selon `uname -m` : `ld`, `gcc`, `ar` et `objdump` sur x86-64, leurs versions `x86_64-linux-gnu-` sur arm64. Seul `matrice` est toujours compilé par le `gcc` natif, car il mesure la mémoire de la machine. `lib.o` est assemblé une seule fois et lié à chaque filtre. Un filtre est un exécutable lié statiquement :

```
$ file majuscules
majuscules: ELF 64-bit LSB executable, x86-64, version 1 (SYSV), statically linked, with debug_info, not stripped
```

## Tests

```bash
make test
```

`make test` construit tout, puis lance trois programmes :

- `test_lib` appelle chaque fonction de la bibliothèque et contrôle les résultats et les six registres préservés : 21 vérifications. Il sort avec le numéro de la première en échec.
- `tests.sh` joue 38 cas : les sorties sont comparées octet par octet à celles des oracles, par l'entrée standard puis avec un fichier en argument, entrée vide et entrée de 35 000 octets comprises. Les erreurs sont aussi contrôlées : fichier inexistant, répertoire, arguments en trop et `/dev/full`. Le script s'arrête au premier écart avec le code 1.
- `tests_c` fait 20 vérifications depuis le C : les résultats sont comparés à ceux de la libc (`strlen`, `toupper`, `snprintf`, `memchr`), cas limites compris. Il sort avec le code 1 si l'une échoue.

```
test_lib : toutes les fonctions répondent
...
ok : inverse : /dev/full
Tous les tests sont passés : 38 cas réussis.
...
tests_c : toutes les vérifications sont passées
```

Les filtres sont lancés avec le préfixe `RUN` transmis par le Makefile : vide sur x86-64, `qemu-x86_64 -L /usr/x86_64-linux-gnu` sur arm64. Les jeux d'essai sont fictifs et sans accents : `wc` et `rev` ne sont fiables qu'en ASCII.

## Utilisation

```bash
$ echo "Le Lab 42" | ./majuscules
LE LAB 42

$ printf 'un deux trois\n' | ./compte
14 1 3

$ echo "bonjour" | ./inverse
ruojnob
```

Un filtre accepte aussi un fichier en argument :

```bash
$ printf 'un deux trois\nquatre\n' > notes.txt
$ ./compte notes.txt
21 2 4
```

En cas d'erreur, le filtre écrit un message sur la sortie d'erreur et sort avec le code 1 :

| Situation | Message de `compte` |
|---|---|
| plus d'un argument | `compte : usage : compte [FICHIER]` |
| fichier inexistant ou interdit | `compte : impossible d'ouvrir le fichier` |
| répertoire en argument | `compte : impossible de lire l'entrée` |
| sortie pleine (`/dev/full`) | `compte : impossible d'écrire le résultat` |

Sur un poste arm64, préfixez chaque commande par `qemu-x86_64`, par exemple `echo "Le Lab 42" | qemu-x86_64 ./majuscules`.

## Écarts assumés avec le sujet et les oracles

- **`compte` ne traite que l'espace, la tabulation et le saut de ligne comme séparateurs de mots**, selon la définition du sujet. `wc` traite aussi la tabulation verticale, le saut de page et le retour chariot : les deux sorties sont identiques sur un texte qui ne contient pas ces trois caractères.
- **`inverse` ajoute un saut de ligne final même si la ligne lue n'en avait pas**, comme l'impose le sujet ; `rev` n'en ajoute pas. Le test de ce cas compare à la sortie de `rev` suivie d'un saut de ligne.

## Traces des appels système

Traces obtenues avec `strace` sur un poste x86-64. Sur un poste arm64, utilisez `qemu-x86_64 -strace ./compte notes.txt`. La ligne `execve`, qui lance le programme, est omise.

Fichier lu avec succès, `strace ./compte notes.txt` :

```
open("notes.txt", O_RDONLY)             = 3
read(3, "un deux trois\nquatre\n", 4096) = 21
read(3, "", 4096)                       = 0
close(3)                                = 0
write(1, "21 2 4\n", 7)                 = 7
exit(0)                                 = ?
```

1. `open` : `ouvrir_entree` ouvre le fichier en lecture. Le noyau donne le descripteur 3, car 0, 1 et 2 sont déjà pris.
2. `read` : le filtre demande 4 096 octets et en reçoit 21, tout le fichier.
3. `read` : le retour 0 signale la fin du fichier.
4. `close` : le descripteur 3 est fermé.
5. `write` : `ecrire_chaine` écrit les 7 octets du résultat sur la sortie standard.
6. `exit` : code 0. Le `?` indique que cet appel ne revient jamais.

Fichier inexistant, `strace ./compte absent.txt` :

```
open("absent.txt", O_RDONLY)            = -1 ENOENT (No such file or directory)
write(2, "compte : impossible d'ouvrir le "..., 40) = 40
exit(1)                                 = ?
```

1. `open` : échec. Dans le programme, `rax` vaut -2 (`-ENOENT`) ; `strace` l'affiche sous la forme `-1 ENOENT`. Le saut signé `jl` mène au message d'erreur.
2. `write` : le message part sur le descripteur 2, la sortie d'erreur. Rien n'est écrit sur la sortie standard.
3. `exit` : code 1.

## Session GDB commentée

Session enregistrée sur la version du TP 1 (commit `0974a52`) : les numéros de ligne et les étiquettes sont ceux de cette version.

Session réelle sur `majuscules`, avec l'entrée `Le Lab 42` lue depuis un fichier. Sur un poste arm64, lancez `qemu-x86_64 -g 1234 ./majuscules < entree.txt &`, puis `gdb-multiarch ./majuscules` et `target remote :1234` à la place de `run`.

```
$ printf 'Le Lab 42\n' > /tmp/entree.txt
$ gdb -q ./majuscules
```

On pose un point d'arrêt sur le point d'entrée et on lance le programme avec son entrée redirigée.

```
(gdb) break _start
Breakpoint 1 at 0x401000: file majuscules.asm, line 17.
(gdb) run < /tmp/entree.txt

Breakpoint 1, _start () at majuscules.asm:17
17	        xor     eax, eax                ; rax = 0 : numéro de read
```

Quatre `stepi` exécutent une instruction chacun et préparent les arguments de `read` ; GDB affiche toujours la prochaine instruction à exécuter.

```
(gdb) stepi
18	        xor     edi, edi                ; rdi = 0 : entrée standard
(gdb) stepi
19	        mov     rsi, tampon             ; rsi = adresse du tampon
(gdb) stepi
20	        mov     edx, BUFFER_SIZE        ; rdx = nombre maximal d'octets
(gdb) stepi
21	        syscall
```

Juste avant `syscall`, les registres contiennent l'appel `read(0, tampon, 4096)` : numéro 0 dans `rax`, entrée standard dans `rdi`, adresse du tampon dans `rsi`, taille 0x1000 = 4 096 dans `rdx`.

```
(gdb) info registers rax rdi rsi rdx
rax            0x0                 0
rdi            0x0                 0
rsi            0x402000            4202496
rdx            0x1000              4096
```

Un point d'arrêt après l'appel montre son résultat : `rax` vaut 10, le nombre d'octets lus, et le tampon contient le texte encore en minuscules.

```
(gdb) break 26
Breakpoint 2 at 0x40101a: file majuscules.asm, line 26.
(gdb) continue

Breakpoint 2, _start () at majuscules.asm:26
26	        mov     r12, rax
(gdb) info registers rax
rax            0xa                 10
(gdb) x/s &tampon
0x402000 <tampon>:	"Le Lab 42\n"
```

Un troisième point d'arrêt, au début de la boucle d'écriture, montre le tampon après la conversion sur place : seules les minuscules ont changé.

```
(gdb) break 50
Breakpoint 3 at 0x40104a: file majuscules.asm, line 50.
(gdb) continue

Breakpoint 3, _start.write_rest () at majuscules.asm:50
50	        lea     rsi, [tampon + rbx]     ; rsi = premier octet pas encore écrit
(gdb) x/s &tampon
0x402000 <tampon>:	"LE LAB 42\n"
```

Les mêmes octets en hexadécimal : 0x4c (`L`), 0x45 (`E`, qui était 0x65), 0x20 (espace), les chiffres 0x34 et 0x32 inchangés, et le saut de ligne 0x0a.

```
(gdb) x/10xb &tampon
0x402000 <tampon>:	0x4c	0x45	0x20	0x4c	0x41	0x42	0x20	0x34
0x402008:	0x32	0x0a
```

`r12` garde les 10 octets du bloc à écrire et `rbx`, remis à zéro, compte les octets déjà écrits.

```
(gdb) info registers r12 rbx
r12            0xa                 10
rbx            0x0                 0
```

En continuant, le bloc est écrit puis le programme revient lire le bloc suivant : il retombe sur le point d'arrêt 1, ce qui montre la boucle de lecture.

```
(gdb) continue
LE LAB 42

Breakpoint 1, _start () at majuscules.asm:17
17	        xor     eax, eax                ; rax = 0 : numéro de read
```

Cinq instructions plus loin, après le deuxième `read`, `rax` vaut 0 : c'est la fin de l'entrée.

```
(gdb) stepi 5
22	        test    rax, rax
(gdb) info registers rax
rax            0x0                 0
```

On supprime les points d'arrêt et on laisse le programme se terminer par `exit(0)`.

```
(gdb) delete
(gdb) continue
[Inferior 1 (process 974058) exited normally]
```
