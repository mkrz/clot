#!/bin/sh
# Formats the code of Blood itself with and without the line scanner and compares the results.
# Both have to be equal, and formatting them again must change nothing.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
# Git Bash has paths of its own, which other programs on Windows can't read.
if command -v cygpath >/dev/null; then work=$(cygpath -m "$work"); fi
trap 'rm -rf "${work:?}"' EXIT
git -c core.autocrlf=false clone -q --depth 1 --branch v0.0.25 https://github.com/anomalyco/blood.git "$work/blood"
find "$work/blood" -name '*.blood' >"$work/list"
blood build clot.bench.agree.main --release -o target/agree
target/agree "$work/list"
