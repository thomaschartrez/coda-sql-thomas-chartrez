#!/usr/bin/env bash
# =====================================================================
# Automatic checks of the "Cinémas de Dijon" project.
# Runs against a PostgreSQL server reachable with the usual PG* variables
# (inside the postgres:18 container started by verifier.sh, or locally).
#
#   verif.sh <repository directory> [csv file]
#
# Prints a Markdown report. Automatic score out of 10; the other 10
# points are graded by a human (see the grading grid in README.md).
# =====================================================================
set -u
REPO="${1:?usage: verif.sh <repository directory> [csv file]}"
CSV="${2:-}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DB="verif_$$_$RANDOM"
# The reference answers (references.sql) are only in the teacher's copy.
# Without them (student template), Q1-Q5 and two business cases are checked
# for shape only; their points are given at grading time.
COMPLET=0; [ -s "$HERE/references.sql" ] && COMPLET=1
WORK="$(mktemp -d)"
trap 'psql -X -q -d postgres -c "DROP DATABASE IF EXISTS $DB" >/dev/null 2>&1; rm -rf "$WORK"' EXIT

PSQL=(psql -X -q -v ON_ERROR_STOP=1 -d "$DB")
q() { "${PSQL[@]}" -tA -c "$1" 2>/dev/null; }          # one value, errors hidden

score=0
declare -a LIGNES
ligne() { LIGNES+=("| $1 | $2 | $3 |"); }               # check, result, points
ok()  { echo "OK"; }

psql -X -q -d postgres -c "CREATE DATABASE $DB" >/dev/null || { echo "Cannot create the check database"; exit 2; }

# ---------------------------------------------------------------------
# 0. Required files
# ---------------------------------------------------------------------
manquants=()
for f in README.md docs/description.md docs/diagramme.md docs/ia.md schema.sql seed.sql queries.sql tests.sql; do
    [ -s "$REPO/$f" ] || manquants+=("$f")
done
if [ ${#manquants[@]} -eq 0 ]; then
    ligne "Fichiers obligatoires présents" "OK" "-"
else
    ligne "Fichiers obligatoires présents" "manquants : ${manquants[*]}" "-"
fi

# ---------------------------------------------------------------------
# 1-2. schema.sql then seed.sql, stop on the first error
# ---------------------------------------------------------------------
schema_ok=0; seed_ok=0
if [ -s "$REPO/schema.sql" ] && "${PSQL[@]}" -f "$REPO/schema.sql" >"$WORK/schema.log" 2>&1; then
    schema_ok=1; score=$((score + 1)); ligne "schema.sql s'exécute sans erreur" "OK" "1/1"
else
    err=$(grep -m1 -E "ERROR|No such file" "$WORK/schema.log" 2>/dev/null | cut -c1-160)
    ligne "schema.sql s'exécute sans erreur" "ÉCHEC ${err:-fichier absent}" "0/1"
fi
if [ $schema_ok -eq 1 ] && [ -s "$REPO/seed.sql" ] && "${PSQL[@]}" -f "$REPO/seed.sql" >"$WORK/seed.log" 2>&1; then
    seed_ok=1; score=$((score + 1)); ligne "seed.sql s'exécute sans erreur" "OK" "1/1"
else
    err=$(grep -m1 -E "ERROR|No such file" "$WORK/seed.log" 2>/dev/null | cut -c1-160)
    ligne "seed.sql s'exécute sans erreur" "ÉCHEC ${err:-non exécuté}" "0/1"
fi

"${PSQL[@]}" -f "$HERE/outils.sql" >/dev/null 2>&1

# ---------------------------------------------------------------------
# 3. Contract: the three views and their columns
# ---------------------------------------------------------------------
contrat=$(q "SELECT verif.contrat()")
if [ "$contrat" = "OK" ]; then
    ligne "Vues du contrat (v_cinema, v_film, v_seance)" "OK" "-"
else
    ligne "Vues du contrat (v_cinema, v_film, v_seance)" "${contrat:-schéma non chargé}" "-"
fi

# ---------------------------------------------------------------------
# 4. Constraints declared in the schema
# ---------------------------------------------------------------------
res=$(q "SELECT verif.contraintes()")
if [[ "$res" == OK* ]]; then
    score=$((score + 1)); ligne "Contraintes : PK partout, >= 3 FK, >= 3 CHECK, >= 2 UNIQUE" "$res" "1/1"
else
    ligne "Contraintes : PK partout, >= 3 FK, >= 3 CHECK, >= 2 UNIQUE" "${res:-schéma non chargé}" "0/1"
fi

# ---------------------------------------------------------------------
# 5. Counter-examples from tests.sql
#    -- @refuse <label>   block that must be refused by a constraint
#    -- @accepte <label>  block that must be accepted
# ---------------------------------------------------------------------
nb_ref=0; ok_ref=0; nb_acc=0; ok_acc=0; details=""
if [ $seed_ok -eq 1 ] && [ -s "$REPO/tests.sql" ]; then
    awk -v dir="$WORK" '
        /^--[ \t]*@(refuse|accepte)/ { n++; f = sprintf("%s/t%03d", dir, n);
            print $0 > (f ".tag"); close(f ".tag"); next }
        n > 0 { print >> (f ".sql") }' "$REPO/tests.sql"
    for tag in "$WORK"/t*.tag; do
        [ -e "$tag" ] || break
        base="${tag%.tag}"; [ -s "$base.sql" ] || continue
        sql=$(sed -e 's/[[:space:]]*;[[:space:]]*$//' "$base.sql")
        label=$(sed -E 's/^--[ \t]*@(refuse|accepte)[ \t]*//' "$tag" | cut -c1-60)
        if grep -q "@refuse" "$tag"; then
            nb_ref=$((nb_ref + 1))
            r=$(q "SELECT verif.rejete(\$verif\$$sql\$verif\$)")
            [ "$r" = "refusé" ] && ok_ref=$((ok_ref + 1)) || details="$details refuse:'$label'"
        else
            nb_acc=$((nb_acc + 1))
            r=$(q "SELECT verif.accepte(\$verif\$$sql\$verif\$)")
            [ "$r" = "accepté" ] && ok_acc=$((ok_acc + 1)) || details="$details accepte:'$label'"
        fi
    done
fi
txt="$ok_ref/$nb_ref refusés, $ok_acc/$nb_acc acceptés"
if [ $nb_ref -ge 6 ] && [ $ok_ref -eq $nb_ref ] && [ $ok_acc -eq $nb_acc ]; then
    score=$((score + 1)); ligne "tests.sql : >= 6 contre-exemples refusés, exemples valides acceptés" "$txt" "1/1"
else
    ligne "tests.sql : >= 6 contre-exemples refusés, exemples valides acceptés" "$txt${details:+ ; en défaut :$details}" "0/1"
fi

# ---------------------------------------------------------------------
# 6. Business cases covered by the data (seed)
# ---------------------------------------------------------------------
if [ "$contrat" = "OK" ] && [ $seed_ok -eq 1 ]; then
    [ $COMPLET -eq 1 ] && "${PSQL[@]}" -f "$HERE/references.sql" >"$WORK/ref.log" 2>&1
    couverture=$(q "SELECT verif.couverture()")
    nb_cas=${couverture%%/*}
    if [ $COMPLET -eq 0 ]; then
        ligne "Cas métier présents dans le seed (>= 8 sur 10)" "${couverture:-non calculé}" "à la correction"
    elif [ "${nb_cas:-0}" -ge 8 ] 2>/dev/null; then
        score=$((score + 1)); ligne "Cas métier présents dans le seed (>= 8 sur 10)" "$couverture" "1/1"
    else
        ligne "Cas métier présents dans le seed (>= 8 sur 10)" "${couverture:-non calculé}" "0/1"
    fi
else
    ligne "Cas métier présents dans le seed (>= 8 sur 10)" "non calculé (vues ou seed en échec)" "$([ $COMPLET -eq 1 ] && echo 0/1 || echo 'à la correction')"
fi

# ---------------------------------------------------------------------
# 7. Queries Q1 to Q5, compared with the reference computed on the views
# ---------------------------------------------------------------------
if [ -s "$REPO/queries.sql" ]; then
    awk -v dir="$WORK" '
        match($0, /^--[ \t]*Q[1-5]([^0-9]|$)/) { n = substr($0, RSTART, RLENGTH);
            gsub(/[^1-5]/, "", n); f = dir "/q" n ".sql"; printf "" > f; next }
        f != "" { print >> f }' "$REPO/queries.sql"
fi
PTS0="0/1"; [ $COMPLET -eq 1 ] || PTS0="à la correction"
for n in 1 2 3 4 5; do
    lib="Q$n $(q "SELECT libelle FROM verif.question WHERE n = $n")"
    if [ ! -s "$WORK/q$n.sql" ]; then
        ligne "$lib" "absente (marqueur -- Q$n introuvable)" "$PTS0"; continue
    fi
    body=$(sed -e 's/--.*$//' "$WORK/q$n.sql" | tr '\n' ' ' | sed -e 's/[[:space:]]*;[[:space:]]*$//')
    if [ $seed_ok -ne 1 ] || [ "$contrat" != "OK" ]; then
        ligne "$lib" "non vérifiée (schéma, seed ou vues en échec)" "$PTS0"; continue
    fi
    if ! "${PSQL[@]}" -c "CREATE TABLE verif.etu_q$n AS $body" >"$WORK/q$n.log" 2>&1; then
        ligne "$lib" "ERREUR $(grep -m1 ERROR "$WORK/q$n.log" | cut -c1-140)" "$PTS0"; continue
    fi
    if [ $COMPLET -eq 0 ]; then
        ligne "$lib" "$(q "SELECT verif.forme($n)") ; résultat vérifié à la correction" "à la correction"
        continue
    fi
    r=$(q "SELECT verif.comparer($n)")
    if [ "$r" = "OK" ]; then
        score=$((score + 1)); ligne "$lib" "OK" "1/1"
    else
        ligne "$lib" "$r" "0/1"
    fi
done

# ---------------------------------------------------------------------
# Report
# ---------------------------------------------------------------------
echo "# Vérification automatique - $(basename "$(cd "$REPO" && pwd)")"
echo
echo "PostgreSQL : $(q 'SHOW server_version')"
echo
echo "| Vérification | Résultat | Points |"
echo "|---|---|---|"
printf '%s\n' "${LIGNES[@]}"
echo
if [ $COMPLET -eq 1 ]; then
    echo "**Score automatique : $score / 10** (les 10 autres points sont évalués par l'enseignant)"
else
    echo "**Score provisoire : $score / 4.** Les 6 autres points automatiques (cas métier, Q1 à Q5) sont calculés à la correction, sur vos données ; les 10 points enseignant aussi."
fi
if [ -n "$CSV" ]; then
    echo "$(basename "$(cd "$REPO" && pwd)");$score" >> "$CSV"
fi
