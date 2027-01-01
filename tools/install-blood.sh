#!/bin/sh
# Installs the Blood version that package.blood names, for CI. Blood's own installer checks the
# checksum of what it downloads; the installer itself is pinned to a commit.
set -eu
cd "$(dirname "$0")/.."
commit=427981f4d5a53da52eaa1f70b75170bd23c2de46
version=$(sed -n 's/^ *toolchain: "\(.*\)"$/\1/p' package.blood)
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
installers=https://raw.githubusercontent.com/anomalyco/blood/$commit/tools/install
case $(uname -s) in
    MINGW* | MSYS*)
        curl -fsSL "$installers/install.ps1" -o "$work/install.ps1"
        root=$(cygpath -w "$HOME/.blood")
        powershell -ExecutionPolicy Bypass -File "$(cygpath -w "$work/install.ps1")" -Version "$version" -InstallRoot "$root" -NoPathUpdate
        bin=$root\\bin
        ;;
    *)
        curl -fsSL "$installers/install.sh" -o "$work/install.sh"
        sh "$work/install.sh" --root "$HOME/.blood" --version "$version"
        bin=$HOME/.blood/bin
        ;;
esac
echo "$bin" >>"${GITHUB_PATH:-/dev/null}"
