#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

version=v0.5.1
case "$(uname -s)-$(uname -m)" in
  Darwin-arm64)
    asset=sculta-macos-aarch64.tar.gz
    sha256=2b716db7aa8a5c8d9ea62dedef3061edc72f3fa901c6db7712acef8a886c61db
    ;;
  Linux-x86_64)
    asset=sculta-linux-x86_64-musl.tar.gz
    sha256=21dab1a66b001a521b266c1b82877d50501f5e684f0ff15185d5ae989104d10d
    ;;
  *)
    echo "Sculta build requires Apple Silicon or Linux x86_64." >&2
    exit 1
    ;;
esac

cache="${XDG_CACHE_HOME:-$HOME/.cache}/unseeing/sculta/$version"
mkdir -p "$cache" game/models
work=$(mktemp -d "$cache/build.XXXXXXXX")
trap 'rm -rf "$work"' EXIT

archive="$cache/$asset"
if [[ ! -f "$archive" ]]; then
  archive="$work/$asset"
  curl -fsSL --retry 3 "https://github.com/wrong-nebula/sculta/releases/download/$version/$asset" -o "$archive"
fi
printf '%s  %s\n' "$sha256" "$archive" | shasum -a 256 -c -
tar -xzf "$archive" -C "$work" sculta
if [[ "$archive" == "$work/$asset" ]]; then
  mv "$archive" "$cache/$asset"
fi

"$work/sculta" eval --smooth 180 --out game/models/cat.glb models/cat.sculta
