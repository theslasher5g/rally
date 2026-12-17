#!/usr/bin/env bash
# Downloads the addons that are not committed to the repo (GUT test framework, GodotSteam).
# Usage: tools/setup_addons.sh [gut|steam|all]
# GODOTSTEAM_URL must point at the GodotSteam GDExtension release zip for your Godot version
# (see https://godotsteam.com/ and https://github.com/godotsteam/godotsteam/releases).
set -euo pipefail
cd "$(dirname "$0")/.."
what="${1:-all}"
GUT_VERSION="${GUT_VERSION:-v9.4.0}"

install_gut() {
  local tmp; tmp="$(mktemp -d)"
  curl -fsSL "https://github.com/bitwes/Gut/archive/refs/tags/${GUT_VERSION}.zip" -o "$tmp/gut.zip"
  unzip -q "$tmp/gut.zip" -d "$tmp"
  mkdir -p addons
  rm -rf addons/gut
  cp -r "$tmp"/Gut-*/addons/gut addons/gut
  rm -rf "$tmp"
  echo "GUT ${GUT_VERSION} installed."
}

install_steam() {
  if [[ -z "${GODOTSTEAM_URL:-}" ]]; then
    echo "Set GODOTSTEAM_URL to the GodotSteam GDExtension zip (see script header)." >&2
    return 1
  fi
  local tmp; tmp="$(mktemp -d)"
  curl -fsSL "$GODOTSTEAM_URL" -o "$tmp/steam.zip"
  unzip -q "$tmp/steam.zip" -d "$tmp"
  mkdir -p addons
  rm -rf addons/godotsteam
  cp -r "$tmp"/*/addons/godotsteam addons/godotsteam 2>/dev/null || cp -r "$tmp"/addons/godotsteam addons/godotsteam
  rm -rf "$tmp"
  echo "GodotSteam installed. Put your App ID in steam_appid.txt (480 = Spacewar test app)."
}

case "$what" in
  gut) install_gut ;;
  steam) install_steam ;;
  all) install_gut; install_steam || echo "Skipping GodotSteam (optional for the editor)." ;;
  *) echo "Usage: $0 [gut|steam|all]"; exit 1 ;;
esac
