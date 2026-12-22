#!/bin/sh
# Install the zai-deploy CLI from GitHub Releases.
#
#   curl -fsSL https://raw.githubusercontent.com/yuanmingyi/zai-deploy/main/install.sh | sh
#
# Environment:
#   ZAI_DEPLOY_VERSION      release tag, e.g. v0.2.0 (default: latest release)
#   ZAI_DEPLOY_INSTALL_DIR  target directory (default: $HOME/.local/bin)
#
# Supported: macOS (arm64, x64) and Linux (arm64, x64, glibc).
set -eu

REPO="yuanmingyi/zai-deploy"
version="${ZAI_DEPLOY_VERSION:-}"
install_dir="${ZAI_DEPLOY_INSTALL_DIR:-$HOME/.local/bin}"
install_dir="${install_dir%/}"
[ -n "$install_dir" ] || install_dir=/

say() { printf 'zai-deploy install: %s\n' "$*" >&2; }
die() { say "error: $*"; exit 1; }

case "$(uname -s)" in
  Darwin) os=darwin ;;
  Linux) os=linux ;;
  *) die "unsupported OS $(uname -s); supported: macOS, Linux" ;;
esac
case "$(uname -m)" in
  arm64 | aarch64) arch=arm64 ;;
  x86_64 | amd64) arch=x64 ;;
  *) die "unsupported CPU $(uname -m); supported: arm64, x64" ;;
esac

if command -v curl >/dev/null 2>&1; then
  fetch() { curl -fsSL "$1" -o "$2"; }
  fetch_stdout() { curl -fsSL "$1"; }
elif command -v wget >/dev/null 2>&1; then
  fetch() { wget -q "$1" -O "$2"; }
  fetch_stdout() { wget -qO- "$1"; }
else
  die "curl or wget is required"
fi

if command -v sha256sum >/dev/null 2>&1; then
  sha256() { sha256sum "$1" | cut -d ' ' -f 1; }
elif command -v shasum >/dev/null 2>&1; then
  sha256() { shasum -a 256 "$1" | cut -d ' ' -f 1; }
else
  die "sha256sum or shasum is required to verify the download"
fi

if [ -z "$version" ]; then
  version=$(fetch_stdout "https://api.github.com/repos/$REPO/releases/latest" |
    sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)
  [ -n "$version" ] || die "could not find the latest release; set ZAI_DEPLOY_VERSION"
fi
case "$version" in
  v*) ;;
  *) version="v$version" ;;
esac

name="zai-deploy-${version#v}-$os-$arch"
base="https://github.com/$REPO/releases/download/$version"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

say "downloading $name.tar.gz ($version)"
fetch "$base/$name.tar.gz" "$tmp/$name.tar.gz" ||
  die "download failed: $base/$name.tar.gz"
fetch "$base/SHA256SUMS" "$tmp/SHA256SUMS" ||
  die "download failed: $base/SHA256SUMS"

expected=$(awk -v f="$name.tar.gz" '$2 == f { print $1 }' "$tmp/SHA256SUMS")
[ -n "$expected" ] || die "$name.tar.gz is not listed in SHA256SUMS"
actual=$(sha256 "$tmp/$name.tar.gz")
[ "$expected" = "$actual" ] || die "checksum mismatch for $name.tar.gz"
say "checksum verified"

tar -xzf "$tmp/$name.tar.gz" -C "$tmp"
mkdir -p "$install_dir"
target="$install_dir/zai-deploy"
cp "$tmp/$name/zai-deploy" "$target.tmp"
chmod 755 "$target.tmp"
mv -f "$target.tmp" "$target"
if [ "$os" = darwin ]; then
  xattr -d com.apple.quarantine "$target" 2>/dev/null || true
fi

"$target" version >/dev/null || die "installed binary does not run: $target"
say "installed $target ($version)"

found=$(command -v zai-deploy 2>/dev/null || true)
if [ -z "$found" ]; then
  say "$install_dir is not on PATH; add it, e.g.: export PATH=\"$install_dir:\$PATH\""
elif [ "$found" != "$target" ]; then
  say "warning: PATH resolves zai-deploy to $found, not $target"
  say "if that is an old npm install, remove it: npm uninstall -g zai-deploy"
fi
say "next: zai-deploy setup agent   (or: zai-deploy skills install --force)"
