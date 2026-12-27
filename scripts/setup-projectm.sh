#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

PROJECTM_VERSION="4.1.8"
PROJECTM_SHA256="f72135e8b8e5fd807f908537255b41ac7ba4830309265e830cb756535487239e"
TARBALL="vendor/libprojectM-${PROJECTM_VERSION}.tar.gz"
mkdir -p vendor

if [[ ! -d "vendor/libprojectM-${PROJECTM_VERSION}" ]]; then
  if [[ ! -f "$TARBALL" ]]; then
    echo "Downloading libprojectM v${PROJECTM_VERSION}..."
    curl -L -sS "https://github.com/projectM-visualizer/projectm/releases/download/v${PROJECTM_VERSION}/libprojectM-${PROJECTM_VERSION}.tar.gz" -o "$TARBALL"
  fi
  echo "Verifying SHA-256 checksum for ${TARBALL}..."
  echo "${PROJECTM_SHA256}  ${TARBALL}" | shasum -a 256 -c -
  tar -xzf "$TARBALL" -C vendor
fi

echo "Building libprojectM v${PROJECTM_VERSION} dynamic library (LGPL-2.1)..."
cmake -S "vendor/libprojectM-${PROJECTM_VERSION}" \
      -B vendor/projectm-build \
      -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_OSX_DEPLOYMENT_TARGET=14.2 \
      -DBUILD_SHARED_LIBS=ON \
      -DENABLE_PLAYLIST=OFF \
      -DENABLE_SYSTEM_PROJECTM_EVAL=OFF \
      -DENABLE_SDL_UI=OFF \
      -DBUILD_TESTING=OFF \
      -DCMAKE_MACOSX_RPATH=ON \
      -DCMAKE_INSTALL_NAME_DIR="@rpath" \
      -DCMAKE_INSTALL_PREFIX="$ROOT_DIR/vendor/projectm-install"

cmake --build vendor/projectm-build --parallel "$(sysctl -n hw.ncpu)"
cmake --install vendor/projectm-build

echo "libprojectM-4.dylib ready in vendor/projectm-install/lib/"
echo "Optional: run ./scripts/fetch-milkdrop-presets.sh to download community MilkDrop preset packs."
