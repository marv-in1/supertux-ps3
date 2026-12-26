#!/usr/bin/env bash
# Build a PS3 homebrew PKG from the PPU executable in build-ps3.
# Run inside the PSL1GHT toolchain environment (or a container with the
# repository mounted at /build and the portlibs volume mounted at
# /usr/local/ps3dev/portlibs/ppu).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="${BUILD_DIR:-${ROOT_DIR}/build-ps3}"
PS3DEV="${PS3DEV:-/usr/local/ps3dev}"
PSL1GHT="${PSL1GHT:-${PS3DEV}}"
export PATH="${PS3DEV}/bin:${PS3DEV}/ppu/bin:${PATH}"

APPID="${APPID:-SUPERTUX1}"
TITLE="${TITLE:-SuperTux PS3}"
CONTENTID="${CONTENTID:-UP0001-${APPID}_00-0000000000000000}"
SFOXML="${SFOXML:-${PS3DEV}/bin/sfo.xml}"
ICON0="${ICON0:-${PS3DEV}/bin/ICON0.PNG}"
INCLUDE_DATA=1
SKIP_BUILD=0
FINALIZE_PKG="${FINALIZE_PKG:-1}"
JOBS="${JOBS:-2}"

usage() {
  cat <<'EOF'
Usage: ./build-pkg.sh [--skip-build] [--without-data] [--with-data]

Environment:
  BUILD_DIR       CMake build directory (default: ./build-ps3)
  APPID           PS3 application ID (default: SUPERTUX1)
  TITLE           XMB title (default: SuperTux PS3)
  CONTENTID       PKG content ID (default derived from APPID)
  PSL1GHT_SRC     PSL1GHT source tree used to build C sfo/pkg tools
  PKG_TOOL_DIR    Directory containing prebuilt C sfo and pkg tools
  FINALIZE_PKG    Run package_finalize on a .gnpdrm.pkg copy (default: 1)
  JOBS            Parallel CMake jobs (default: 2)

The default package includes data/. Use --without-data only for a structural
smoke test; such a package is not a playable SuperTux installation.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --skip-build) SKIP_BUILD=1 ;;
    --without-data) INCLUDE_DATA=0 ;;
    --with-data) INCLUDE_DATA=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

if [[ ${SKIP_BUILD} -eq 0 ]]; then
  command -v cmake >/dev/null 2>&1 || { echo "cmake not found" >&2; exit 1; }
  env -u LD_LIBRARY_PATH cmake --build "${BUILD_DIR}" -j"${JOBS}"
fi

ELF="${BUILD_DIR}/supertux2"
[[ -f "${ELF}" ]] || { echo "Missing PPU executable: ${ELF}" >&2; exit 1; }
for tool in powerpc64-ps3-elf-strip sprxlinker make_self_npdrm; do
  command -v "${tool}" >/dev/null 2>&1 || {
    echo "Required PS3 tool not found: ${tool}" >&2
    echo "Run this script inside the PSL1GHT toolchain environment." >&2
    exit 1
  }
done

WORK="${BUILD_DIR}/pkg"
PKG_ROOT="${WORK}/root"
PKG_FILE="${BUILD_DIR}/supertux-ps3.pkg"
rm -rf "${WORK}"
mkdir -p "${PKG_ROOT}/USRDIR"

# Prefer the C tools from PSL1GHT's sfo_pkg directory.  The Python tools in
# some container images have broken filename listing under Python 3.
PKG_BIN=""
SFO_BIN=""
if [[ -n ${PKG_TOOL_DIR:-} && -x ${PKG_TOOL_DIR}/pkg && -x ${PKG_TOOL_DIR}/sfo ]]; then
  PKG_BIN="${PKG_TOOL_DIR}/pkg"
  SFO_BIN="${PKG_TOOL_DIR}/sfo"
elif command -v pkg >/dev/null 2>&1 && command -v sfo >/dev/null 2>&1; then
  PKG_BIN="$(command -v pkg)"
  SFO_BIN="$(command -v sfo)"
elif [[ -n ${PSL1GHT_SRC:-} && -f ${PSL1GHT_SRC}/tools/sfo_pkg/pkg.c ]]; then
  mkdir -p "${WORK}/tools"
  ${HOST_CC:-gcc} -Wall -O2 "${PSL1GHT_SRC}/tools/sfo_pkg/sfo.c" \
    -o "${WORK}/tools/sfo"
  ${HOST_CC:-gcc} -Wall -O2 "${PSL1GHT_SRC}/tools/sfo_pkg/pkg.c" \
    "${PSL1GHT_SRC}/tools/sfo_pkg/sha1.c" -o "${WORK}/tools/pkg"
  PKG_BIN="${WORK}/tools/pkg"
  SFO_BIN="${WORK}/tools/sfo"
fi

# Strip debug data before SPRX linking and NPDRM SELF generation.
powerpc64-ps3-elf-strip "${ELF}" -o "${WORK}/supertux2.elf"
sprxlinker "${WORK}/supertux2.elf"
make_self_npdrm "${WORK}/supertux2.elf" "${PKG_ROOT}/USRDIR/EBOOT.BIN" "${CONTENTID}"
cp "${ICON0}" "${PKG_ROOT}/ICON0.PNG"

if [[ -n ${SFO_BIN} ]]; then
  "${SFO_BIN}" --title="${TITLE}" --appid="${APPID}" -f "${SFOXML}" \
    "${PKG_ROOT}/PARAM.SFO"
elif [[ -f ${PS3DEV}/bin/sfo.py ]]; then
  python3 "${PS3DEV}/bin/sfo.py" --title "${TITLE}" --appid "${APPID}" \
    -f "${SFOXML}" "${PKG_ROOT}/PARAM.SFO"
else
  echo "No SFO tool found; set PSL1GHT_SRC or PKG_TOOL_DIR." >&2
  exit 1
fi

if [[ ${INCLUDE_DATA} -eq 1 ]]; then
  [[ -d ${ROOT_DIR}/data ]] || { echo "Missing data directory" >&2; exit 1; }
  cp -a "${ROOT_DIR}/data" "${PKG_ROOT}/data"
else
  echo "WARNING: data/ is excluded; this is only a package structure test." >&2
fi

# The trailing slash is required by PSL1GHT's pkg.py path handling as well as
# the C implementation.
if [[ -n ${PKG_BIN} ]]; then
  "${PKG_BIN}" --contentid="${CONTENTID}" "${PKG_ROOT}/" "${PKG_FILE}"
  "${PKG_BIN}" --list "${PKG_FILE}" > "${WORK}/pkg-list.txt"
  grep -q 'USRDIR/EBOOT.BIN' "${WORK}/pkg-list.txt" || {
    echo "PKG verification did not find USRDIR/EBOOT.BIN" >&2
    cat "${WORK}/pkg-list.txt" >&2
    exit 1
  }
else
  python3 "${PS3DEV}/bin/pkg.py" --contentid "${CONTENTID}" \
    "${PKG_ROOT}/" "${PKG_FILE}"
  echo "WARNING: using Python pkg.py; install C pkg tools for reliable listing." >&2
fi

if [[ ${FINALIZE_PKG} -eq 1 ]]; then
  command -v package_finalize >/dev/null 2>&1 || {
    echo "package_finalize not found" >&2
    exit 1
  }
  cp "${PKG_FILE}" "${BUILD_DIR}/supertux-ps3.gnpdrm.pkg"
  package_finalize "${BUILD_DIR}/supertux-ps3.gnpdrm.pkg"
fi

cat <<EOF
Created: ${PKG_FILE}
EOF
if [[ ${FINALIZE_PKG} -eq 1 ]]; then
  echo "Finalized copy: ${BUILD_DIR}/supertux-ps3.gnpdrm.pkg"
fi
if [[ ${INCLUDE_DATA} -eq 0 ]]; then
  echo "This package has no game data and is not playable."
fi
