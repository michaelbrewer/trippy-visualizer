#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

PACK="${1:-original}"
PRESETS_DIR="$ROOT_DIR/Resources/Presets"
mkdir -p "$PRESETS_DIR"

download_original() {
  echo "Downloading MilkDrop Original preset pack (~550 presets)..."
  local tmp="/tmp/milkdrop-original.tar.gz"
  curl -L -sS "https://github.com/projectM-visualizer/presets-milkdrop-original/archive/refs/heads/master.tar.gz" -o "$tmp"
  mkdir -p "$PRESETS_DIR/Milkdrop-Original"
  tar -xzf "$tmp" --strip-components=2 -C "$PRESETS_DIR/Milkdrop-Original" "presets-milkdrop-original-master/Milkdrop-Original" 2>/dev/null \
    || tar -xzf "$tmp" --strip-components=1 -C "$PRESETS_DIR"
  rm -f "$tmp"
  echo "Installed $(find "$PRESETS_DIR/Milkdrop-Original" -name '*.milk' | wc -l | tr -d ' ') presets into $PRESETS_DIR/Milkdrop-Original"
}

download_cream() {
  echo "Downloading Cream of the Crop preset pack (~9,800 curated presets, ~25 MB)..."
  local tmp="/tmp/milkdrop-cream.tar.gz"
  curl -L -sS "https://github.com/projectM-visualizer/presets-cream-of-the-crop/archive/refs/heads/master.tar.gz" -o "$tmp"
  mkdir -p "$PRESETS_DIR/Milkdrop-Original/Cream-of-the-Crop"
  tar -xzf "$tmp" --strip-components=1 -C "$PRESETS_DIR/Milkdrop-Original/Cream-of-the-Crop"
  rm -f "$tmp"
  echo "Installed Cream of the Crop into $PRESETS_DIR/Milkdrop-Original/Cream-of-the-Crop"
}

download_textures() {
  echo "Downloading MilkDrop texture pack..."
  local tmp="/tmp/milkdrop-textures.tar.gz"
  curl -L -sS "https://github.com/projectM-visualizer/presets-milkdrop-texture-pack/archive/refs/heads/master.tar.gz" -o "$tmp"
  mkdir -p "$PRESETS_DIR/Milkdrop-Textures"
  tar -xzf "$tmp" --strip-components=1 -C "$PRESETS_DIR/Milkdrop-Textures"
  rm -f "$tmp"
  echo "Installed MilkDrop textures into $PRESETS_DIR/Milkdrop-Textures"
}

case "$PACK" in
  original)
    download_original
    ;;
  cream)
    download_cream
    ;;
  textures)
    download_textures
    ;;
  all)
    download_original
    download_textures
    ;;
  *)
    echo "Usage: $0 [original|cream|textures|all]"
    exit 1
    ;;
esac

echo "Rebuild TrippyVisualizer.app with ./scripts/build-app.sh to bundle these locally, or load any folder in-app via Cmd+O."
