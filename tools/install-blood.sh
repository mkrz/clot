#!/bin/sh
# Installs the Blood version that package.blood names, for CI. Blood's own installer checks the
# checksum of what it downloads; the installer itself is pinned to a commit.
set -eu
cd "$(dirname "$0")/.."
commit=427981f4d5a53da52eaa1f70b75170bd23c2de46
version=$(sed -n 's/^ *toolchain: "\(.*\)"$/\1/p' package.blood)
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT
curl -fsSL "https://raw.githubusercontent.com/anomalyco/blood/$commit/tools/install/install.sh" -o "$work/install.sh"
sh "$work/install.sh" --root "$HOME/.blood" --version "$version"
echo "$HOME/.blood/bin" >>"${GITHUB_PATH:-/dev/null}"
