#!/usr/bin/env bash
# tests.sh : compare la sortie de chaque filtre à celle de son oracle
# (tr, wc, rev) et s'arrête au premier écart avec un code non nul.
# Les filtres sont lancés avec le préfixe RUN transmis par le Makefile
# (vide sur x86-64, qemu-x86_64 sur arm64).

set -u
RUN=${RUN:-}
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
passed=0

# Oracles : la sortie attendue pour chaque filtre.
oracle_upper() { tr a-z A-Z; }
# wc affiche lignes, mots, octets avec des espaces d'alignement : on remet « octets lignes mots ».
oracle_count() { wc | awk '{ print $3, $1, $2 }'; }
oracle_reverse() { rev; }
# Le sujet impose un saut de ligne final même si la ligne n'en a pas ; rev n'en ajoute pas.
oracle_reverse_newline() { rev; echo; }

# run_case NOM FILTRE ORACLE ENTREE : lance le filtre et l'oracle sur la même entrée,
# compare les deux sorties et le code de retour du filtre.
run_case() {
    local name=$1 filter=$2 oracle=$3
    printf '%s' "$4" > "$WORK/input"
    $RUN ./"$filter" < "$WORK/input" > "$WORK/got"
    local status=$?
    "$oracle" < "$WORK/input" > "$WORK/expected"
    if [ "$status" -ne 0 ] || ! cmp -s "$WORK/got" "$WORK/expected"; then
        echo "ÉCHEC : $name (code de retour $status)"
        echo "--- attendu"; od -c "$WORK/expected" | head -n 5
        echo "--- obtenu";  od -c "$WORK/got" | head -n 5
        exit 1
    fi
    passed=$((passed + 1))
    echo "ok : $name"
}

# Jeux d'essai fictifs et sans accents : les oracles ne sont fiables qu'en ASCII.
MULTI=$'premiere ligne\ndeuxieme ligne\n  troisieme\tligne  avec  espaces\n'
SYMBOLS=$'Le Lab 42 : @[`{ 0-9 !? (x) a_z\n'
# Plus de 4 096 octets : plusieurs blocs de lecture, avec des mots à cheval sur deux blocs.
BIG="$(yes 'une ligne de test, Lab 42 @[`{ fin' | head -n 1000)"$'\n'
# 256 caractères : la longueur maximale d'une ligne pour inverse.
LONG_LINE="$(printf 'ab%.0s' $(seq 128))"$'\n'

run_case "majuscules : entrée vide"            majuscules oracle_upper ''
run_case "majuscules : plusieurs lignes"       majuscules oracle_upper "$MULTI"
run_case "majuscules : caractères non lettres" majuscules oracle_upper "$SYMBOLS"
run_case "majuscules : plus de 4 096 octets"   majuscules oracle_upper "$BIG"

run_case "compte : entrée vide"                compte oracle_count ''
run_case "compte : plusieurs lignes"           compte oracle_count "$MULTI"
run_case "compte : caractères non lettres"     compte oracle_count "$SYMBOLS"
run_case "compte : plus de 4 096 octets"       compte oracle_count "$BIG"

run_case "inverse : entrée vide"               inverse oracle_reverse ''
run_case "inverse : caractères non lettres"    inverse oracle_reverse "$SYMBOLS"
run_case "inverse : ligne vide"                inverse oracle_reverse $'\n'
run_case "inverse : ligne de 256 caractères"   inverse oracle_reverse "$LONG_LINE"
run_case "inverse : sans saut de ligne final"  inverse oracle_reverse_newline 'ligne sans fin'

echo "Tous les tests sont passés : $passed cas réussis."
