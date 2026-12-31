#!/bin/sh
# Installs clot: downloads the binary for this system, checks it and puts it into a folder.
#
#   CLOT_VERSION=0.1.0   install this version instead of the latest one
#   CLOT_DIR=~/bin       install here instead of ~/.local/bin
set -eu

repo=mkrz/clot
dir=${CLOT_DIR:-"$HOME/.local/bin"}
case $dir in
    /*) ;;
    *) dir=$PWD/$dir ;;
esac
while [ "$dir" != "${dir%/}" ]; do dir=${dir%/}; done

die() {
    echo "clot: $1" >&2
    exit 1
}

case "$(uname -s) $(uname -m)" in
    "Linux x86_64")
        target=linux-x86_64
        grep -qw avx2 /proc/cpuinfo || die "this CPU has no AVX2, which the binary needs; build clot from source instead"
        ;;
    "Linux aarch64" | "Linux arm64") target=linux-arm64 ;;
    "Darwin arm64") target=macos-arm64 ;;
    *) die "there is no binary for $(uname -sm); build clot from source instead" ;;
esac

if [ -n "${CLOT_VERSION:-}" ]; then
    base=https://github.com/$repo/releases/download/v${CLOT_VERSION#v}
else
    base=https://github.com/$repo/releases/latest/download
fi

work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
archive=clot-$target.tar.gz
curl -fsSL "$base/$archive" -o "$work/$archive" || die "can't download $base/$archive"
curl -fsSL "$base/SHA256SUMS.txt" -o "$work/SHA256SUMS.txt" || die "can't download the checksums"

cd "$work"
awk -v name="$archive" '$2 == name { print; found = 1 } END { exit !found }' SHA256SUMS.txt >expected.txt || die "there is no checksum for $archive"
if command -v sha256sum >/dev/null; then
    sha256sum -c expected.txt >/dev/null || die "the checksum of $archive is wrong"
else
    shasum -a 256 -c expected.txt >/dev/null || die "the checksum of $archive is wrong"
fi
tar -xzf "$archive" clot 2>/dev/null || tar -xzf "$archive" ./clot

mkdir -p "$dir/"
# A rename, so a clot that is running right now keeps working.
[ ! -d "$dir/clot" ] || die "$dir/clot is a folder"
cp clot "$dir/.clot.new"
chmod 755 "$dir/.clot.new"
# An empty file runs too, so what it says counts and not only that it runs.
version=$("$dir/.clot.new" --version 2>/dev/null) || version=
case $version in
    "clot "[0-9]*) ;;
    *)
        rm -f "$dir/.clot.new"
        die "the downloaded clot doesn't run on this system"
        ;;
esac
mv "$dir/.clot.new" "$dir/clot"
echo "installed $version to $dir/clot"
case ":$PATH:" in
    *":$dir:"*) ;;
    *) echo "add it to your PATH: export PATH=\"$dir:\$PATH\"" ;;
esac
