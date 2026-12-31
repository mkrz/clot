#!/bin/bash
# Measures clot on a folder of Blood code, on one core and on all of them.
#
#   tools/bench.sh CLOT FOLDER [ROUNDS]
#
# The runs take turns, so other load on the machine hits them alike. Prints the median wall time in
# milliseconds. Works on copies in a temp folder next to FOLDER; FOLDER itself never changes.
set -eu
clot=$1 folder=$2 rounds=${3:-5}
work=$(mktemp -d "${folder%/}.bench-XXXXXX")
trap 'rm -rf "${work:?}"' EXIT
mkdir "$work/raw" "$work/clot"
(cd "$folder" && find . -name '*.blood' -print0 | tar --null -T - -cf -) | tar -xf - -C "$work/raw"
cp -r "$work/raw/." "$work/clot"
"$clot" "$work/clot" >/dev/null || :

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
    measure raw-one "$clot" --threads 1 --check "$work/raw"
    measure raw-all "$clot" --check "$work/raw"
    measure done-one "$clot" --threads 1 --check "$work/clot"
    measure done-all "$clot" --check "$work/clot"
    fresh; measure write-one "$clot" --threads 1 "$work/write"
    fresh; measure write-all "$clot" "$work/write"
done
for row in raw:'check unformatted' done:'check formatted' write:'format and write'; do
    key=${row%%:*}
    printf '%-18s one core %8s ms   all cores %7s ms\n' "${row#*:}" "$(median "$key-one")" "$(median "$key-all")"
done
