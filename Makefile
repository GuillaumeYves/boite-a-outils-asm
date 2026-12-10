# Makefile : assemble, lie et teste les trois filtres.

# Choix de l'éditeur de liens et du lanceur selon la machine.
ARCH := $(shell uname -m)
ifeq ($(ARCH),x86_64)
LD := ld
RUN :=
else
LD := x86_64-linux-gnu-ld
RUN := qemu-x86_64
endif

PROGRAMMES := majuscules compte inverse

all: $(PROGRAMMES)

# Assemblage avec les informations de débogage pour GDB.
%.o: %.asm
	nasm -f elf64 -g -F dwarf $< -o $@

# Édition de liens statique, sans bibliothèque C : chaque programme est lié
# avec lib.o, assemblé une seule fois.
%: %.o lib.o
	$(LD) $^ -o $@

# Teste d'abord la bibliothèque, puis les filtres, avec le préfixe RUN.
test: all test_lib
	$(RUN) ./test_lib
	RUN="$(RUN)" bash tests.sh

clean:
	rm -f *.o $(PROGRAMMES) test_lib

.PHONY: all test clean
.PRECIOUS: %.o
