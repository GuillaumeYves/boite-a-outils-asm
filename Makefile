# Makefile : construit les filtres et la bibliothèque, lance les tests.

# Choix des outils x86-64 et du lanceur selon la machine.
ARCH := $(shell uname -m)
ifeq ($(ARCH),x86_64)
LD := ld
CC := gcc
AR := ar
RUN :=
else
LD := x86_64-linux-gnu-ld
CC := x86_64-linux-gnu-gcc
AR := x86_64-linux-gnu-ar
RUN := qemu-x86_64 -L /usr/x86_64-linux-gnu
endif
CFLAGS := -Wall -Wextra -O2

PROGRAMMES := majuscules compte inverse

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

# Teste la bibliothèque, puis les filtres, puis les fonctions vues du C.
test: all test_lib tests_c
	$(RUN) ./test_lib
	RUN="$(RUN)" bash tests.sh
	$(RUN) ./tests_c

clean:
	rm -f *.o *.a $(PROGRAMMES) test_lib demo tests_c

.PHONY: all test clean
.PRECIOUS: %.o
