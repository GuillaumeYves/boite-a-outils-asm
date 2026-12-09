# boite-a-outils-asm

Boîte à outils texte écrite entièrement en assembleur x86-64 avec NASM, sans aucune dépendance, pas même la bibliothèque C. Chaque outil est un filtre Unix : il lit l'entrée standard, transforme le texte et écrit sur la sortie standard, en n'utilisant que les appels système `read`, `write` et `exit`.

| Filtre | Rôle | Oracle de test |
|---|---|---|
| `majuscules` | convertit les minuscules ASCII (`a` à `z`) en majuscules, recopie les autres octets | `tr a-z A-Z` |
| `compte` | affiche le nombre d'octets, de lignes et de mots sur une ligne | `wc`, remis dans l'ordre |
| `inverse` | écrit une ligne de 256 caractères au plus à l'envers, suivie d'un saut de ligne | `rev` |

## Structure

```
.
├── majuscules.asm   filtre majuscules
├── compte.asm       filtre compte
├── inverse.asm      filtre inverse
├── tests.sh         tests automatisés contre les oracles
├── Makefile         construction, tests, nettoyage
└── README.md
```

Chaque programme est écrit d'un seul tenant à partir de `_start`. Il lit l'entrée par blocs avec `read` jusqu'à la fin de l'entrée, puis écrit son résultat avec `write` en bouclant tant que tout n'est pas écrit, et se termine par `exit` avec le code 0.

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
make          # assemble et lie majuscules, compte et inverse
make clean    # supprime les fichiers objets et les exécutables
```

Chaque source est assemblée par `nasm -f elf64 -g -F dwarf` (format objet Linux 64 bits, informations de débogage pour GDB), puis liée par `ld`. Le Makefile choisit l'éditeur de liens selon `uname -m` : `ld` sur x86-64, `x86_64-linux-gnu-ld` sur arm64. Le résultat est un exécutable lié statiquement :

```
$ file majuscules
majuscules: ELF 64-bit LSB executable, x86-64, version 1 (SYSV), statically linked, with debug_info, not stripped
```

## Tests

```bash
make test
```

`make test` construit les filtres puis lance `tests.sh`, qui joue 13 cas et compare chaque sortie, octet par octet, à celle de l'oracle : entrée vide, texte de plusieurs lignes, caractères qui ne sont pas des lettres, entrée de 35 000 octets pour `majuscules` et `compte`, ligne vide, ligne de 256 caractères et ligne sans saut de ligne final pour `inverse`. Le script s'arrête au premier écart, affiche le cas fautif avec les sorties attendue et obtenue, et sort avec le code 1.

```
ok : majuscules : entrée vide
...
ok : inverse : sans saut de ligne final
Tous les tests sont passés : 13 cas réussis.
```

Les filtres sont lancés avec le préfixe `RUN` transmis par le Makefile : vide sur x86-64, `qemu-x86_64` sur arm64. Les jeux d'essai sont fictifs et sans accents : `wc` et `rev` ne sont fiables qu'en ASCII.

## Utilisation

```bash
$ echo "Le Lab 42" | ./majuscules
LE LAB 42

$ printf 'un deux trois\n' | ./compte
14 1 3

$ echo "bonjour" | ./inverse
ruojnob
```

Sur un poste arm64, préfixez chaque commande par `qemu-x86_64`, par exemple `echo "Le Lab 42" | qemu-x86_64 ./majuscules`.

## Écarts assumés avec le sujet et les oracles

- **`compte` affiche `14 1 3` pour `printf 'un deux trois\n'`, et non `15 1 3`.** La chaîne compte 14 octets (2 + 1 + 4 + 1 + 5 + 1) et `wc -c` donne aussi 14 : la sortie suit l'oracle.
- **`compte` ne traite que l'espace, la tabulation et le saut de ligne comme séparateurs de mots**, selon la définition du sujet. `wc` traite aussi la tabulation verticale, le saut de page et le retour chariot : les deux sorties sont identiques sur un texte qui ne contient pas ces trois caractères.
- **`inverse` ajoute un saut de ligne final même si la ligne lue n'en avait pas**, comme l'impose le sujet ; `rev` n'en ajoute pas. Le test de ce cas compare à la sortie de `rev` suivie d'un saut de ligne.

## Session GDB commentée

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
