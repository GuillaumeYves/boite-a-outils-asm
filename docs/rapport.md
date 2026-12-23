# Rapport : libtexte, de l'assembleur appelé depuis le C

- **Architecture du poste :** x86-64, exécution native (sans QEMU).
- **Assistant de code :** Utilisation de l'IA pour la gestion de documentation et commentaires, correction de fautes ainsi que revue de code lorsque demandée.

## 1. Environnement

| Élément      | Valeur                         | Commande                |
| -------------- | ------------------------------ | ----------------------- |
| Architecture   | x86_64                         | `uname -m`            |
| Processeur     | 13th Gen Intel Core i9-13900KF | `lscpu`               |
| Système       | Ubuntu 24.04 sous WSL2         | `cat /etc/os-release` |
| Compilateur    | gcc 13.3.0                     | `gcc --version`       |
| Assembleur     | NASM 2.16.01                   | `nasm -v`             |
| Désassembleur | GNU objdump 2.42               | `objdump --version`   |

WSL2 est une machine virtuelle légère : les instructions s'exécutent directement sur le processeur, mais Windows partage la machine.

Pour tout reproduire depuis la racine du dépôt :

```bash
make                  # filtres, libtexte.a et demo
make test             # tests des TP, puis tests_c
make desassemblage    # listings complets dans docs/
make mesures          # chrono-O0, chrono-O2 et matrice
nm libtexte.a | grep ' T '
```

## 2. Fonctions et convention d'appel

| Fonction                                | Argument 1                               | Argument 2                | Retour                                 |
| --------------------------------------- | ---------------------------------------- | ------------------------- | -------------------------------------- |
| `longueur(chaine)`                    | `rdi` : adresse                        |                           | `rax` : octets avant l'octet nul     |
| `ecrire_chaine(fd, chaine)`           | `edi` : descripteur (`int`, 32 bits) | `rsi` : adresse         | `rax` : octets écrits ou `-errno` |
| `entier_vers_decimal(valeur, tampon)` | `rdi` : valeur                         | `rsi` : adresse         | `rax` : nombre de chiffres           |
| `en_majuscules(tampon, n)`            | `rdi` : adresse                        | `rsi` : nombre d'octets | aucun (`void`)                       |
| `compter_lignes(tampon, n)`           | `rdi` : adresse                        | `rsi` : nombre d'octets | `rax` : nombre de lignes             |

- **Registres préservés :** seule `ecrire_chaine` en utilise, `rbx` et `r12`, plus `rbp` pour son cadre. Elle les empile au début et les dépile à la fin. Les quatre autres n'utilisent que des registres libres.
- **Alignement :** à l'entrée d'`ecrire_chaine`, l'adresse de retour occupe 8 octets de pile. Les trois `push` en ajoutent 24 : `rsp` est bien multiple de 16 au `call longueur`.
- **PIE :** `default rel` rend les adresses relatives à `rip`, et `.note.GNU-stack` déclare la pile non exécutable. `file demo` affiche `pie executable`.
- `lib.asm` exporte aussi `ouvrir_entree`, réservée aux filtres : elle n'est pas dans `texte.h`.

## 3. Désassemblage annoté

Les listings viennent de `objdump -d -M intel`. Les octets de code machine sont retirés ici pour laisser la place aux annotations ; les sorties complètes sont dans `docs/lib.txt`, `docs/reference-O0.txt` et `docs/reference-O2.txt`. Le signe `"` répète l'annotation précédente.

Le code C comparé :

```c
for (size_t i = 0; i < n; i++) {                     /* en_majuscules_c */
    if (tampon[i] >= 'a' && tampon[i] <= 'z')
        tampon[i] -= 'a' - 'A';
}

for (size_t i = 0; i < n; i++) {                     /* compter_lignes_c */
    if (tampon[i] == '\n')
        lignes++;
}
```

### en_majuscules, version NASM

```
<en_majuscules>:
   70:  xor ecx,ecx                                    ; i = 0 (rcx = indice i)
<en_majuscules.boucle>:
   72:  cmp rcx,rsi                                    ; compare i à n (rsi)
   75:  jae 8d <en_majuscules.fin>                     ; i >= n : fin de la boucle
   77:  movzx eax,BYTE PTR [rdi+rcx*1]                 ; al = tampon[i] (rdi = tampon)
   7b:  cmp al,0x61                                    ; compare à 'a' (0x61)
   7d:  jb 88 <en_majuscules.suivant>                  ; tampon[i] < 'a' : octet suivant
   7f:  cmp al,0x7a                                    ; compare à 'z' (0x7a)
   81:  ja 88 <en_majuscules.suivant>                  ; tampon[i] > 'z' : octet suivant
   83:  sub al,0x20                                    ; al -= 32 : majuscule
   85:  mov BYTE PTR [rdi+rcx*1],al                    ; tampon[i] = al
<en_majuscules.suivant>:
   88:  inc rcx                                        ; i++
   8b:  jmp 72 <en_majuscules.boucle>                  ; retour au test de la boucle
<en_majuscules.fin>:
   8d:  ret                                            ; return
```

### en_majuscules_c, GCC -O0

```
<en_majuscules_c>:
    0:  endbr64                                        ; cible de saut autorisée (protection CET)
    4:  push rbp                                       ; prologue : sauvegarde rbp
    5:  mov rbp,rsp                                    ; prologue : rbp = base du cadre
    8:  mov QWORD PTR [rbp-0x18],rdi                   ; range tampon en [rbp-0x18]
    c:  mov QWORD PTR [rbp-0x20],rsi                   ; range n en [rbp-0x20]
   10:  mov QWORD PTR [rbp-0x8],0x0                    ; i = 0, en [rbp-0x8]
   18:  jmp 63 <en_majuscules_c+0x63>                  ; va au test de la boucle
   1a:  mov rdx,QWORD PTR [rbp-0x18]                   ; recharge tampon (rdx), puis i (rax)
   1e:  mov rax,QWORD PTR [rbp-0x8]                    ; "
   22:  add rax,rdx                                    ; rax = adresse de tampon[i]
   25:  movzx eax,BYTE PTR [rax]                       ; al = tampon[i]
   28:  cmp al,0x60                                    ; tampon[i] >= 'a' : comparé à 'a' - 1 (0x60)
   2a:  jle 5e <en_majuscules_c+0x5e>                  ; non : octet suivant (saut signé, char est signé)
   2c:  mov rdx,QWORD PTR [rbp-0x18]                   ; recharge tampon (rdx), puis i (rax)
   30:  mov rax,QWORD PTR [rbp-0x8]                    ; "
   34:  add rax,rdx                                    ; rax = adresse de tampon[i]
   37:  movzx eax,BYTE PTR [rax]                       ; al = tampon[i]
   3a:  cmp al,0x7a                                    ; tampon[i] <= 'z' : comparé à 'z' (0x7a)
   3c:  jg 5e <en_majuscules_c+0x5e>                   ; non : octet suivant
   3e:  mov rdx,QWORD PTR [rbp-0x18]                   ; recharge tampon (rdx), puis i (rax)
   42:  mov rax,QWORD PTR [rbp-0x8]                    ; "
   46:  add rax,rdx                                    ; rax = adresse de tampon[i]
   49:  movzx eax,BYTE PTR [rax]                       ; al = tampon[i]
   4c:  lea ecx,[rax-0x20]                             ; ecx = tampon[i] - 32
   4f:  mov rdx,QWORD PTR [rbp-0x18]                   ; recharge tampon (rdx), puis i (rax)
   53:  mov rax,QWORD PTR [rbp-0x8]                    ; "
   57:  add rax,rdx                                    ; rax = adresse de tampon[i]
   5a:  mov edx,ecx                                    ; dl = valeur convertie (edx = ecx)
   5c:  mov BYTE PTR [rax],dl                          ; tampon[i] = dl
   5e:  add QWORD PTR [rbp-0x8],0x1                    ; i++, directement en mémoire
   63:  mov rax,QWORD PTR [rbp-0x8]                    ; recharge i
   67:  cmp rax,QWORD PTR [rbp-0x20]                   ; test i < n
   6b:  jb 1a <en_majuscules_c+0x1a>                   ; oui : nouveau tour
   6d:  nop                                            ; aucun effet (fin du for)
   6e:  nop                                            ; aucun effet (fonction void)
   6f:  pop rbp                                        ; épilogue : restaure rbp
   70:  ret                                            ; return
```

### en_majuscules_c, GCC -O2

```
<en_majuscules_c>:
    0:  endbr64                                        ; cible de saut autorisée (protection CET)
    4:  test rsi,rsi                                   ; n == 0 ?
    7:  je 29 <en_majuscules_c+0x29>                   ; oui : rien à faire
    9:  add rsi,rdi                                    ; rsi = tampon + n : adresse de fin
    c:  nop DWORD PTR [rax+0x0]                        ; aucun effet : aligne la boucle sur 16 octets
   10:  movzx eax,BYTE PTR [rdi]                       ; al = tampon[i] (rdi = adresse de tampon[i])
   13:  lea edx,[rax-0x61]                             ; dl = tampon[i] - 'a'
   16:  cmp dl,0x19                                    ; comparé à 25 ('z' - 'a')
   19:  ja 20 <en_majuscules_c+0x20>                   ; plus grand, sans signe : pas une minuscule
   1b:  sub eax,0x20                                   ; tampon[i] - 32
   1e:  mov BYTE PTR [rdi],al                          ; tampon[i] = al
   20:  add rdi,0x1                                    ; i++ : adresse suivante
   24:  cmp rdi,rsi                                    ; adresse de fin atteinte ?
   27:  jne 10 <en_majuscules_c+0x10>                  ; non : nouveau tour
   29:  ret                                            ; return
   2a:  nop WORD PTR [rax+rax*1+0x0]                   ; aucun effet : aligne la fonction suivante
```

### compter_lignes, version NASM

```
<compter_lignes>:
   8e:  xor eax,eax                                    ; lignes = 0 (rax = lignes, futur retour)
   90:  xor ecx,ecx                                    ; i = 0 (rcx = indice i)
<compter_lignes.boucle>:
   92:  cmp rcx,rsi                                    ; compare i à n (rsi)
   95:  jae a5 <compter_lignes.fin>                    ; i >= n : fin de la boucle
   97:  cmp BYTE PTR [rdi+rcx*1],0xa                   ; compare tampon[i] à '\n' (10)
   9b:  jne a0 <compter_lignes.suivant>                ; différent : on saute l'incrément
   9d:  inc rax                                        ; lignes++
<compter_lignes.suivant>:
   a0:  inc rcx                                        ; i++
   a3:  jmp 92 <compter_lignes.boucle>                 ; retour au test de la boucle
<compter_lignes.fin>:
   a5:  ret                                            ; return lignes (déjà dans rax)
```

### compter_lignes_c, GCC -O0

```
<compter_lignes_c>:
   71:  endbr64                                        ; cible de saut autorisée (protection CET)
   75:  push rbp                                       ; prologue : sauvegarde rbp
   76:  mov rbp,rsp                                    ; prologue : rbp = base du cadre
   79:  mov QWORD PTR [rbp-0x18],rdi                   ; range tampon en [rbp-0x18]
   7d:  mov QWORD PTR [rbp-0x20],rsi                   ; range n en [rbp-0x20]
   81:  mov QWORD PTR [rbp-0x10],0x0                   ; lignes = 0, en [rbp-0x10]
   89:  mov QWORD PTR [rbp-0x8],0x0                    ; i = 0, en [rbp-0x8]
   91:  jmp af <compter_lignes_c+0x3e>                 ; va au test de la boucle
   93:  mov rdx,QWORD PTR [rbp-0x18]                   ; recharge tampon (rdx), puis i (rax)
   97:  mov rax,QWORD PTR [rbp-0x8]                    ; "
   9b:  add rax,rdx                                    ; rax = adresse de tampon[i]
   9e:  movzx eax,BYTE PTR [rax]                       ; al = tampon[i]
   a1:  cmp al,0xa                                     ; compare tampon[i] à '\n' (10)
   a3:  jne aa <compter_lignes_c+0x39>                 ; différent : on saute l'incrément
   a5:  add QWORD PTR [rbp-0x10],0x1                   ; lignes++, directement en mémoire
   aa:  add QWORD PTR [rbp-0x8],0x1                    ; i++, directement en mémoire
   af:  mov rax,QWORD PTR [rbp-0x8]                    ; recharge i
   b3:  cmp rax,QWORD PTR [rbp-0x20]                   ; test i < n
   b7:  jb 93 <compter_lignes_c+0x22>                  ; oui : nouveau tour
   b9:  mov rax,QWORD PTR [rbp-0x10]                   ; valeur de retour : rax = lignes
   bd:  pop rbp                                        ; épilogue : restaure rbp
   be:  ret                                            ; return lignes
```

### compter_lignes_c, GCC -O2

```
<compter_lignes_c>:
   30:  endbr64                                        ; cible de saut autorisée (protection CET)
   34:  test rsi,rsi                                   ; n == 0 ?
   37:  je 58 <compter_lignes_c+0x28>                  ; oui : va renvoyer 0
   39:  add rsi,rdi                                    ; rsi = tampon + n : adresse de fin
   3c:  xor eax,eax                                    ; lignes = 0 (rax)
   3e:  xchg ax,ax                                     ; aucun effet : aligne la boucle sur 16 octets
   40:  xor edx,edx                                    ; edx = 0, pour recevoir le résultat du test
   42:  cmp BYTE PTR [rdi],0xa                         ; compare tampon[i] à '\n' (10)
   45:  sete dl                                        ; dl = 1 si égal, 0 sinon
   48:  add rdi,0x1                                    ; i++ : adresse suivante
   4c:  add rax,rdx                                    ; lignes += 0 ou 1
   4f:  cmp rsi,rdi                                    ; adresse de fin atteinte ?
   52:  jne 40 <compter_lignes_c+0x10>                 ; non : nouveau tour
   54:  ret                                            ; return lignes
   55:  nop DWORD PTR [rax]                            ; aucun effet : remplissage
   58:  xor eax,eax                                    ; n nul : lignes = 0
   5a:  ret                                            ; return lignes
```

### Différences entre -O0 et -O2

1. **Emplacement des variables.** En `-O0`, `tampon`, `n`, `i` et `lignes` sont dans la pile et rechargés à chaque usage (`mov rax,QWORD PTR [rbp-0x8]`). En `-O2`, tout reste dans les registres et il n'y a plus de cadre de pile.
2. **Calcul de l'adresse.** En `-O0`, l'adresse de `tampon[i]` est recalculée à chaque accès (`add rax,rdx`), jusqu'à quatre fois par tour dans `en_majuscules_c`. En `-O2`, l'indice a disparu : `rdi` avance d'un octet (`add rdi,0x1`) jusqu'à l'adresse de fin gardée dans `rsi`.
3. **Intervalle des minuscules.** En `-O0`, deux comparaisons et deux sauts (`cmp al,0x60` et `jle`, `cmp al,0x7a` et `jg`). En `-O2`, une soustraction et une seule comparaison sans signe : `lea edx,[rax-0x61]`, `cmp dl,0x19`, `ja`. Un octet plus petit que `'a'` donne un résultat négatif, donc un très grand nombre sans signe, rejeté lui aussi.
4. **Comptage des lignes.** En `-O0`, un saut évite l'incrément (`jne`, puis `add QWORD PTR [rbp-0x10],0x1`). En `-O2`, plus de saut : `sete dl` vaut 1 ou 0, et `add rax,rdx` l'ajoute toujours.

### Différences entre la version NASM et -O2

1. **Forme de la boucle.** La version NASM teste en haut et revient par `jmp` : deux instructions de saut par tour pour la seule boucle (`jae` et `jmp`). GCC teste `n == 0` une fois avant la boucle, puis garde un seul saut en bas (`cmp rdi,rsi`, `jne`).
2. **Intervalle des minuscules.** La version NASM fait deux comparaisons (`cmp al,0x61` et `jb`, `cmp al,0x7a` et `ja`), GCC une seule.
3. **Comptage des lignes.** La version NASM saute par-dessus `inc rax` avec `jne`, GCC utilise `sete` et `add`.

## 4. Chronométrage

**Protocole.** `make mesures` lance `chrono-O0` et `chrono-O2` : 16 Mio de texte pseudo-aléatoire, toujours le même (graine fixe), `clock_gettime(CLOCK_MONOTONIC, ...)`, sept essais, médiane. Le tampon est rempli de nouveau avant chaque essai de `en_majuscules`, hors de la zone chronométrée. Sur 64 caractères de l'alphabet utilisé, 42 sont des minuscules, 16 des majuscules, 5 des espaces et 1 un saut de ligne.

| Fonction           | NASM     | GCC -O0  | GCC -O2  |
| ------------------ | -------- | -------- | -------- |
| `en_majuscules`  | 68,33 ms | 93,58 ms | 71,67 ms |
| `compter_lignes` | 10,72 ms | 16,88 ms | 5,83 ms  |

La colonne NASM vient de `chrono-O2` ; `chrono-O0` donne 68,20 ms et 10,63 ms pour les mêmes fonctions.

**Explication.**

En `-O0`, les deux fonctions sont les plus lentes : chaque tour recharge `tampon` et `i` depuis la pile
(`mov rdx,[rbp-0x18]`, `mov rax,[rbp-0x8]`) et incrémente `i` en mémoire. Le processeur doit chercher,
décoder et exécuter plus d'instructions par octet, et chaque tour attend la valeur de `i` écrite au précédent.
Pour `compter_lignes`, `-O2` met environ 1,8 fois moins de temps que la version NASM. Il ne fait pourtant pas
moins d'instructions : 7 par tour, contre 6 sans saut de ligne pour la version NASM. La différence est dans les
sauts : un seul par tour en `-O2` (`jne`), car `sete` et `add` remplacent le test, contre trois en NASM
(`jae`, `jne`, `jmp`), dont deux presque toujours pris. Un saut pris oblige à chercher la suite ailleurs.
Pour `en_majuscules`, les versions NASM et `-O2` sont proches : 5 % d'écart, trop peu pour désigner un gagnant.
La fonction est aussi bien plus lente que `compter_lignes`. Notre explication est la prédiction de branchement :
le texte est pseudo-aléatoire, donc le processeur devine mal si l'octet est une minuscule (`jb` et `ja` en NASM,
`ja` en `-O2`). À chaque erreur, il vide le pipeline et recommence. Dans `compter_lignes`, la réponse est
presque toujours « pas un saut de ligne », donc facile à deviner. La comparaison unique de GCC ne suffit pas
à gagner du temps, car elle garde un saut tout aussi difficile à prévoir.

**Réponse à la question de l'équipe.** Ici, écrire l'assembleur à la main ne bat pas `-O2` : égalité sur une fonction, défaite sur l'autre.

**Ce que ces chiffres ne permettent pas de conclure.**

- Une seule machine, un seul compilateur : un autre processeur ou une autre version de GCC peut changer l'ordre.
- Les mesures contiennent du bruit (autres programmes, fréquence variable, WSL2) : la médiane le réduit, sans le supprimer.
- Le rôle de la prédiction de branchement est déduit du code et du texte utilisé. Il n'est pas mesuré directement : `perf` n'est pas disponible. Un texte réel, plus régulier, donnerait d'autres temps.
- Sur un poste arm64, les mêmes programmes passent par QEMU : leurs temps décrivent l'émulateur, pas un processeur x86-64.

## 5. Localité mémoire

`matrice.c` somme une matrice de 4 096 × 4 096 `int` (64 Mio), par lignes puis par colonnes. Le programme est compilé par `gcc -O2` natif et lancé trois fois par `make mesures`.

| Essai | Par lignes | Par colonnes | Rapport |
| ----- | ---------- | ------------ | ------- |
| 1     | 5,06 ms    | 207,35 ms    | 41,0    |
| 2     | 4,78 ms    | 203,96 ms    | 42,7    |
| 3     | 4,86 ms    | 206,40 ms    | 42,4    |

Les deux sommes sont égales : le travail est le même, seul l'ordre des accès change.

`getconf LEVEL1_DCACHE_LINESIZE` affiche `64`, et `lscpu -C` :

```
NAME ONE-SIZE ALL-SIZE WAYS TYPE        LEVEL  SETS PHY-LINE COHERENCY-SIZE
L1d       48K     768K   12 Data            1    64        1             64
L1i       32K     512K    8 Instruction     1    64        1             64
L2         2M      32M   16 Unified         2  2048        1             64
L3        36M      36M   12 Unified         3 49152        1             64
```

- **Ligne de cache.** La mémoire est chargée par lignes de 64 octets, soit 16 `int`. Par lignes, un chargement sert aux 16 cases suivantes : c'est la localité spatiale. L'accès est régulier, donc le processeur charge aussi les lignes suivantes à l'avance.
- **Par colonnes.** Deux cases lues à la suite sont séparées de 16 384 octets. Chaque accès touche une autre ligne de cache, dont un seul `int` sur 16 est utilisé.
- **Les lignes chargées ne restent pas.** Le cache L1 a 64 ensembles de lignes de 64 octets, il se répète donc tous les 4 096 octets. Comme 16 384 est un multiple de 4 096, toutes les cases d'une colonne visent le même ensemble, qui n'a que 12 places. Les 4 096 lignes d'une colonne s'y chassent entre elles avant de resservir pour la colonne suivante.
- **TLB.** Le TLB garde les dernières traductions d'adresses virtuelles. Avec des pages de 4 Kio, chaque case d'une colonne est dans une autre page : 4 096 pages par colonne, trop pour les premiers niveaux du TLB. Par lignes, une page sert à 1 024 cases.
- **Limite.** Une partie de l'écart vient du SIMD : par lignes, GCC additionne plusieurs cases à la fois (instructions `paddq` visibles avec `objdump -d -M intel matrice`). Le rapport d'environ 42 ne mesure donc pas les caches seuls.

## 6. Option AArch64

`arm/compter_lignes.s` réécrit `compter_lignes` pour ARM 64 bits, en syntaxe GNU et selon la convention AAPCS64. `arm/test_compter_lignes.c` vérifie le résultat.

Sur un poste x86-64, avec le compilateur croisé (gcc 13.3.0) et QEMU (8.2.2) :

```bash
aarch64-linux-gnu-gcc -Wall -Wextra arm/test_compter_lignes.c arm/compter_lignes.s -o arm/test_compter_lignes
qemu-aarch64 -L /usr/aarch64-linux-gnu arm/test_compter_lignes
```

```
ok : n nul (0)
ok : aucune ligne (0)
ok : lignes vides et fin (3)
ok : rien après n (1)
```

Sur un poste arm64, les mêmes fichiers se compilent avec `gcc` et s'exécutent sans QEMU.

|                         | Version x86-64                                                 | Version AArch64                                                                   |
| ----------------------- | -------------------------------------------------------------- | --------------------------------------------------------------------------------- |
| Registres               | arguments `rdi`, `rsi`, retour `rax`                     | arguments `x0`, `x1`, retour `x0`                                           |
| Lecture en mémoire     | `cmp byte [rdi + rcx], 10` lit et compare en une instruction | `ldrb` charge l'octet (et avance l'adresse), puis `cmp` compare des registres |
| Comptage                | `jne` saute l'incrément                                     | `cinc` ajoute 1 selon les drapeaux, sans saut                                   |
| Retour                  | `ret` dépile l'adresse de retour                            | `ret` saute à l'adresse gardée dans `x30`                                   |
| Taille des instructions | variable, de 1 à 4 octets dans cette fonction                 | toujours 4 octets                                                                 |

## 7. Un GPU serait-il utile ?

`en_majuscules` a un bon parallélisme de données : chaque octet se convertit sans regarder les autres,
donc des milliers de threads pourraient se partager le texte. `compter_lignes` s'y prête aussi, mais il
faut ensuite additionner les résultats de tous les threads. Le problème est le transfert : il faut copier
le fichier de la RAM vers la mémoire du GPU, puis recopier le résultat pour `en_majuscules`. Or le calcul
est minuscule : une comparaison et une soustraction par octet. À titre d'ordre de grandeur, un bus de
16 Go/s copie 50 Mo en environ 3 ms, alors que notre `compter_lignes_c` en `-O2` les traiterait en moins
de 20 ms sur un seul cœur. Le processeur a aussi ses instructions SIMD : avec AVX2, une instruction traite
32 octets à la fois, sans aucune copie. Pour quelques dizaines de mégaoctets, le GPU n'apporterait donc
sans doute rien face à une version SIMD. Il devient rentable quand chaque donnée copiée sert à beaucoup
de calculs, comme le produit de grandes matrices, ou quand les données sont déjà dans sa mémoire.
