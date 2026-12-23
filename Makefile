# Makefile : construit les filtres et la bibliothèque, lance les tests,
# le désassemblage et les mesures.

# Choix des outils x86-64 et du lanceur selon la machine.
ARCH := $(shell uname -m)
ifeq ($(ARCH),x86_64)
LD := ld
CC := gcc
AR := ar
OBJDUMP := objdump
RUN :=
else
LD := x86_64-linux-gnu-ld
CC := x86_64-linux-gnu-gcc
AR := x86_64-linux-gnu-ar
OBJDUMP := x86_64-linux-gnu-objdump
RUN := qemu-x86_64 -L /usr/x86_64-linux-gnu
endif
# matrice mesure la mémoire de la machine : toujours le compilateur natif.
CC_NATIF := gcc
CFLAGS := -Wall -Wextra -O2

PROGRAMMES := majuscules compte inverse
LISTINGS := docs/lib.txt docs/reference-O0.txt docs/reference-O2.txt

all: $(PROGRAMMES) libtexte.a demo

# Assemblage avec les informations de débogage pour GDB.
%.o: %.asm
	nasm -f elf64 -g -F dwarf $< -o $@

%.o: %.c
	$(CC) $(CFLAGS) -c $< -o $@

# Le même source C, sans optimisation puis en -O2.
reference-%.o: reference.c reference.h
	$(CC) -Wall -Wextra -$* -c $< -o $@

main.o tests_c.o: texte.h
chrono.o: texte.h reference.h

# Édition de liens statique, sans bibliothèque C : chaque programme est lié
# avec lib.o, assemblé une seule fois.
%: %.o lib.o
	$(LD) $^ -o $@

libtexte.a: lib.o
	$(AR) rcs $@ $^

# Programmes C : la bibliothèque se place après les objets qui l'utilisent.
demo: main.o libtexte.a
	$(CC) $< -L. -ltexte -o $@

tests_c: tests_c.o libtexte.a
	$(CC) $< -L. -ltexte -o $@

chrono-%: chrono.o reference-%.o libtexte.a
	$(CC) chrono.o reference-$*.o -L. -ltexte -o $@

matrice: matrice.c
	$(CC_NATIF) $(CFLAGS) $< -o $@

# Teste la bibliothèque, puis les filtres, puis les fonctions vues du C.
test: all test_lib tests_c
	$(RUN) ./test_lib
	RUN="$(RUN)" bash tests.sh
	$(RUN) ./tests_c

desassemblage: $(LISTINGS)

docs/%.txt: %.o
	$(OBJDUMP) -d -M intel $< > $@

# Objets de GCC cités ici : comme lib.o, make les refait s'ils manquent.
docs/reference-O0.txt: reference-O0.o
docs/reference-O2.txt: reference-O2.o

mesures: chrono-O0 chrono-O2 matrice
	$(RUN) ./chrono-O0
	$(RUN) ./chrono-O2
	./matrice
	./matrice
	./matrice

clean:
	rm -f *.o *.a $(PROGRAMMES) test_lib demo tests_c chrono-O0 chrono-O2 matrice

.PHONY: all test desassemblage mesures clean
.PRECIOUS: %.o
