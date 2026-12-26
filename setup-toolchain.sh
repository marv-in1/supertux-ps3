#!/usr/bin/env bash
# Setup the PS3/PPU cross toolchain without changing the host compiler.
#
# Local build (official ps3toolchain + PSL1GHT + ps3libraries):
#   ./setup-toolchain.sh
#
# Container build (useful for a quick cross-compile experiment):
#   ./setup-toolchain.sh --container
#
# PS3DEV and PSL1GHT can be overridden through the environment.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export PS3DEV="${PS3DEV:-${HOME}/ps3dev}"
export PSL1GHT="${PSL1GHT:-${PS3DEV}}"
export PATH="${PS3DEV}/bin:${PS3DEV}/ppu/bin:${PS3DEV}/spu/bin:${PATH}"

usage() {
  echo "Usage: $0 [--container]" >&2
  echo "  --container  pull and use a prebuilt PS3 development container" >&2
  exit 2
}

if [[ $# -gt 1 ]]; then
  usage
fi

if command -v powerpc64-ps3-elf-gcc >/dev/null 2>&1; then
  echo "PS3 compiler found: $(command -v powerpc64-ps3-elf-gcc)"
  echo "PS3DEV=${PS3DEV}"
  echo "PSL1GHT=${PSL1GHT}"
  exit 0
fi

if [[ ${1:-} == "--container" ]]; then
  if command -v podman >/dev/null 2>&1; then
    CONTAINER_CMD=podman
  elif command -v docker >/dev/null 2>&1; then
    CONTAINER_CMD=docker
  else
    echo "Neither podman nor docker is installed." >&2
    exit 1
  fi

  IMAGE="${PS3_TOOLCHAIN_IMAGE:-docker.io/hldtux/ps3dev-sdl2:latest}"
  echo "Pulling ${IMAGE} ..."
  "${CONTAINER_CMD}" pull --platform linux/amd64 "${IMAGE}"
  cat <<EOF

Container toolchain is ready. Start a cross-compile shell with:
  ${CONTAINER_CMD} run --rm --platform linux/amd64 \\
    -v "${ROOT_DIR}:/build" -w /build \\
    "${IMAGE}" bash

The image provides powerpc64-ps3-elf tools and SDL2 portlibs. The current
SuperTux master uses SDL3; SDL3 and the remaining PS3 ports must be supplied
separately before a complete game build is possible.
EOF
  exit 0
fi

if [[ ${1:-} == "--help" || ${1:-} == "-h" ]]; then
  usage
fi

# Official source build. The upstream script checks the host dependencies and
# builds binutils/GCC/newlib, PSL1GHT and the PS3 port libraries in order.
for tool in git make gcc g++ autoconf automake libtool bison flex wget; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "Missing host build dependency: ${tool}" >&2
    echo "See https://github.com/ps3dev/ps3toolchain#linux for the package list." >&2
    exit 1
  fi
done

TOOLCHAIN_DIR="${PS3TOOLCHAIN_DIR:-${PS3DEV}/src/ps3toolchain}"
mkdir -p "${PS3DEV}" "${PS3DEV}/portlibs/ppu" "${PSL1GHT}"
if [[ ! -d "${TOOLCHAIN_DIR}/.git" ]]; then
  git clone https://github.com/ps3dev/ps3toolchain.git "${TOOLCHAIN_DIR}"
else
  git -C "${TOOLCHAIN_DIR}" pull --ff-only
fi

(
  cd "${TOOLCHAIN_DIR}"
  ./toolchain.sh
)

if ! command -v powerpc64-ps3-elf-gcc >/dev/null 2>&1; then
  echo "The toolchain finished but powerpc64-ps3-elf-gcc was not found in PATH." >&2
  exit 1
fi

echo "PS3 toolchain installed under ${PS3DEV}."
