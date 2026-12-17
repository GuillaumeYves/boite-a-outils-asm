# Makefile : construit les filtres et la bibliothèque, lance les tests.

# Choix des outils x86-64 et du lanceur selon la machine.
ARCH := $(shell uname -m)
ifeq ($(ARCH),x86_64)
LD := ld
AR := ar
RUN :=
else
LD := x86_64-linux-gnu-ld
AR := x86_64-linux-gnu-ar
RUN := qemu-x86_64
endif

PROGRAMMES := majuscules compte inverse

all: $(PROGRAMMES) libtexte.a

# Assemblage avec les informations de débogage pour GDB.
%.o: %.asm
	nasm -f elf64 -g -F dwarf $< -o $@

# Édition de liens statique, sans bibliothèque C : chaque programme est lié
# avec lib.o, assemblé une seule fois.
%: %.o lib.o
	$(LD) $^ -o $@

libtexte.a: lib.o
	$(AR) rcs $@ $^

# Teste d'abord la bibliothèque, puis les filtres, avec le préfixe RUN.
test: all test_lib
	$(RUN) ./test_lib
	RUN="$(RUN)" bash tests.sh

clean:
	rm -f *.o *.a $(PROGRAMMES) test_lib

.PHONY: all test clean
.PRECIOUS: %.o
