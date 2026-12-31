#!/bin/bash
# Compares clot with another formatter over a folder of Blood code. The other one has to take
# `--check PATH` and `PATH`, as clot does.
#
#   tools/bench.sh CLOT OTHER FOLDER [ROUNDS]
#
# Both tools take turns, so other load on the machine hits them alike. Prints the median wall time
# in milliseconds. Works on copies in a temp folder next to FOLDER; FOLDER itself never changes.
set -eu
clot=$1 other=$2 folder=$3 rounds=${4:-5}
work=$(mktemp -d "${folder%/}.bench-XXXXXX")
trap 'rm -rf "${work:?}"' EXIT
mkdir "$work/raw" "$work/clot" "$work/other"
(cd "$folder" && find . -name '*.blood' -print0 | tar --null -T - -cf -) | tar -xf - -C "$work/raw"
cp -r "$work/raw/." "$work/clot"
cp -r "$work/raw/." "$work/other"
"$clot" "$work/clot" >/dev/null || :
"$other" "$work/other" >/dev/null 2>&1 || :

# measure NAME COMMAND...: appends the time of one run to a file per name
measure() {
    name=$1
    shift
    local start=${EPOCHREALTIME/[.,]/}
    "$@" >/dev/null 2>&1 || :
    local end=${EPOCHREALTIME/[.,]/}
    echo $((end - start)) >>"$work/$name.times"
}
median() { sort -n "$work/$1.times" | awk '{a[NR]=$1} END {printf "%.1f", a[int((NR+1)/2)]/1000}'; }
fresh() { rm -rf "${work:?}/write"; cp -r "$work/raw" "$work/write"; }

round=0
while [ "$round" -lt "$rounds" ]; do
    round=$((round + 1))
    measure raw-other "$other" --check "$work/raw"
    measure raw-one "$clot" --threads 1 --check "$work/raw"
    measure raw-all "$clot" --check "$work/raw"
    measure done-other "$other" --check "$work/other"
    measure done-one "$clot" --threads 1 --check "$work/clot"
    measure done-all "$clot" --check "$work/clot"
    fresh; measure write-other "$other" "$work/write"
    fresh; measure write-one "$clot" --threads 1 "$work/write"
    fresh; measure write-all "$clot" "$work/write"
done
for row in raw:'check unformatted' done:'check formatted' write:'format and write'; do
    key=${row%%:*}
    f=$(median "$key-other") o=$(median "$key-one") a=$(median "$key-all")
    awk -v n="${row#*:}" -v f="$f" -v o="$o" -v a="$a" 'BEGIN {
        printf "%-18s other %9.1f ms   clot, one core %8.1f ms (%.1fx)   clot, all cores %7.1f ms (%.1fx)\n", n, f, o, f/o, a, f/a }'
done
