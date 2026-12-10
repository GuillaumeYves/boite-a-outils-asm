#!/usr/bin/env bash
# tests.sh : compare la sortie de chaque filtre à celle de son oracle
# (tr, wc, rev), contrôle les erreurs, et s'arrête au premier écart avec un
# code non nul. Les filtres sont lancés avec le préfixe RUN transmis par le
# Makefile (vide sur x86-64, qemu-x86_64 sur arm64).

set -u
RUN=${RUN:-}
TRAVAIL=$(mktemp -d)
trap 'rm -rf "$TRAVAIL"' EXIT
reussis=0

# Oracles : la sortie attendue pour chaque filtre.
oracle_majuscules() { tr a-z A-Z; }
# wc affiche lignes, mots, octets avec des espaces d'alignement : on remet « octets lignes mots ».
oracle_compte() { wc | awk '{ print $3, $1, $2 }'; }
oracle_inverse() { rev; }
# Le sujet impose un saut de ligne final même si la ligne n'en a pas ; rev n'en ajoute pas.
oracle_inverse_sans_saut() { rev; echo; }

reussir() { reussis=$((reussis + 1)); echo "ok : $1"; }

echouer() {
    echo "ÉCHEC : $1 (code de retour $2)"
    echo "--- attendu"; od -c "$TRAVAIL/attendu" | head -n 5
    echo "--- obtenu";  od -c "$TRAVAIL/obtenu" | head -n 5
    echo "--- erreurs"; cat "$TRAVAIL/erreurs"
    exit 1
}

# comparer NOM FILTRE ORACLE ENTREE : donne la même entrée au filtre par l'entrée
# standard, puis en argument ; les deux sorties doivent être celle de l'oracle.
comparer() {
    local nom=$1 filtre=$2 oracle=$3 code
    printf '%s' "$4" > "$TRAVAIL/entree"
    "$oracle" < "$TRAVAIL/entree" > "$TRAVAIL/attendu"

    $RUN ./"$filtre" < "$TRAVAIL/entree" > "$TRAVAIL/obtenu" 2> "$TRAVAIL/erreurs"
    code=$?
    if [ "$code" -ne 0 ] || [ -s "$TRAVAIL/erreurs" ] || ! cmp -s "$TRAVAIL/obtenu" "$TRAVAIL/attendu"; then
        echouer "$filtre : $nom, entrée standard" "$code"
    fi
    reussir "$filtre : $nom, entrée standard"

    $RUN ./"$filtre" "$TRAVAIL/entree" < /dev/null > "$TRAVAIL/obtenu" 2> "$TRAVAIL/erreurs"
    code=$?
    if [ "$code" -ne 0 ] || [ -s "$TRAVAIL/erreurs" ] || ! cmp -s "$TRAVAIL/obtenu" "$TRAVAIL/attendu"; then
        echouer "$filtre : $nom, fichier" "$code"
    fi
    reussir "$filtre : $nom, fichier"
}

# verifier_erreur NOM FILTRE CODE : contrôle un échec attendu : code 1, sortie
# standard vide, une seule ligne d'erreur qui commence par le nom du filtre.
verifier_erreur() {
    : > "$TRAVAIL/attendu"
    if [ "$3" -ne 1 ] || [ -s "$TRAVAIL/obtenu" ] ||
       [ "$(wc -l < "$TRAVAIL/erreurs")" -ne 1 ] || ! grep -q "^$2 : " "$TRAVAIL/erreurs"; then
        echouer "$2 : $1" "$3"
    fi
    reussir "$2 : $1"
}

# tester_erreurs FILTRE : joue les quatre situations d'erreur.
tester_erreurs() {
    local filtre=$1
    $RUN ./"$filtre" "$TRAVAIL/absent.txt" > "$TRAVAIL/obtenu" 2> "$TRAVAIL/erreurs"
    verifier_erreur "fichier inexistant" "$filtre" $?
    $RUN ./"$filtre" "$TRAVAIL" > "$TRAVAIL/obtenu" 2> "$TRAVAIL/erreurs"
    verifier_erreur "répertoire" "$filtre" $?
    $RUN ./"$filtre" un deux > "$TRAVAIL/obtenu" 2> "$TRAVAIL/erreurs"
    verifier_erreur "arguments en trop" "$filtre" $?
    : > "$TRAVAIL/obtenu"
    echo texte | $RUN ./"$filtre" > /dev/full 2> "$TRAVAIL/erreurs"
    verifier_erreur "/dev/full" "$filtre" $?
}

# Jeux d'essai fictifs et sans accents : les oracles ne sont fiables qu'en ASCII.
PLUSIEURS=$'premiere ligne\ndeuxieme ligne\n  troisieme\tligne  avec  espaces\n'
SYMBOLES=$'Le Lab 42 : @[`{ 0-9 !? (x) a_z\n'
# Plus de 4 096 octets : plusieurs blocs de lecture, avec des mots à cheval sur deux blocs.
GROS="$(yes 'une ligne de test, Lab 42 @[`{ fin' | head -n 1000)"$'\n'
# 256 caractères : la longueur maximale d'une ligne pour inverse.
LIGNE_LONGUE="$(printf 'ab%.0s' $(seq 128))"$'\n'

comparer "entrée vide"              majuscules oracle_majuscules ''
comparer "plusieurs lignes"         majuscules oracle_majuscules "$PLUSIEURS"
comparer "caractères non lettres"   majuscules oracle_majuscules "$SYMBOLES"
comparer "plus de 4 096 octets"     majuscules oracle_majuscules "$GROS"

comparer "entrée vide"              compte oracle_compte ''
comparer "plusieurs lignes"         compte oracle_compte "$PLUSIEURS"
comparer "caractères non lettres"   compte oracle_compte "$SYMBOLES"
comparer "plus de 4 096 octets"     compte oracle_compte "$GROS"

comparer "entrée vide"              inverse oracle_inverse ''
comparer "caractères non lettres"   inverse oracle_inverse "$SYMBOLES"
comparer "ligne vide"               inverse oracle_inverse $'\n'
comparer "ligne de 256 caractères"  inverse oracle_inverse "$LIGNE_LONGUE"
comparer "sans saut de ligne final" inverse oracle_inverse_sans_saut 'ligne sans fin'

for filtre in majuscules compte inverse; do
    tester_erreurs "$filtre"
done

echo "Tous les tests sont passés : $reussis cas réussis."
