#!/usr/bin/env bash
# Build RSXGL for the Cell PPU and install it into the reusable portlibs volume.
# The pinned revision is the first RSXGL snapshot verified with this port.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RSXGL_REVISION="${RSXGL_REVISION:-835ecd3b39b0fc96bd09a31b5fe1e93c090bf5f3}"
CONTAINER_IMAGE="${CONTAINER_IMAGE:-docker.io/hldtux/ps3dev-sdl2:latest}"
PORTLIBS_VOLUME="${PORTLIBS_VOLUME:-supertux-ps3-portlibs}"
JOBS="${JOBS:-2}"
PROBE_OUTPUT="${PROBE_OUTPUT:-${ROOT_DIR}/build-ps3/rsxgl-probe.elf}"

if command -v podman >/dev/null 2>&1; then
  CONTAINER_CMD=(podman)
elif command -v docker >/dev/null 2>&1; then
  CONTAINER_CMD=(docker)
else
  echo "Neither podman nor docker is installed." >&2
  exit 1
fi

WORK_DIR="$(mktemp -d /tmp/supertux-rsxgl.XXXXXX)"
trap 'rm -rf "${WORK_DIR}"' EXIT

git clone --quiet https://github.com/gzorin/RSXGL.git "${WORK_DIR}/src"
git -C "${WORK_DIR}/src" checkout --quiet "${RSXGL_REVISION}"
cp "${ROOT_DIR}/ps3/rsxgl_probe.cpp" "${WORK_DIR}/rsxgl_probe.cpp"

# RSXGL's bundled Mesa release still uses Python 2 for its build-time generators.
# Bullseye provides Python 2; the older libxml2 Python binding is the one used by
# the upstream RSXGL CI workflow.  The container is disposable, so no host Python
# or system packages are changed.
"${CONTAINER_CMD[@]}" run --rm \
  -v "${WORK_DIR}:/work" \
  -v "${PORTLIBS_VOLUME}:/usr/local/ps3dev/portlibs/ppu" \
  -e JOBS="${JOBS}" \
  --entrypoint /bin/bash "${CONTAINER_IMAGE}" -lc '
    set -e
    printf "deb [trusted=yes] http://deb.debian.org/debian bullseye main\n" \
      > /etc/apt/sources.list.d/bullseye.list
    apt-get update -qq
    apt-get install -y -qq \
      python2 python2.7 libpython2.7 rsync xxd xutils-dev autotools-dev \
      autoconf automake libtool pkg-config wget
    cd /tmp
    wget -q https://archive.debian.org/debian/pool/main/libx/libxml2/python-libxml2_2.9.4+dfsg1-7+deb10u4_amd64.deb
    dpkg -i --force-depends ./python-libxml2_2.9.4+dfsg1-7+deb10u4_amd64.deb \
      >/tmp/rsxgl-dpkg.log 2>&1 || true
    python2 -c "import libxml2"

    cd /work/src
    unset HOST PREFIX AR AS CXXFILT LD NM OBJCOPY OBJDUMP RANLIB READELF \
      STRINGS STRIP GCC CPP CXX CC ACLOCAL_PATH PKG_CONFIG_LIBDIR
    export PS3DEV=/usr/local/ps3dev
    export PSL1GHT=/usr/local/ps3dev
    export PYTHON=/usr/bin/python2
    autoreconf -fiv
    ./configure --disable-samples \
      --prefix=/usr/local/ps3dev \
      --with-ppu-prefix=/usr/local/ps3dev/ppu
    make -j"${JOBS}"

    PREFIX=/usr/local/ps3dev/portlibs/ppu
    mkdir -p "${PREFIX}/include/EGL" "${PREFIX}/include/GL3" \
      "${PREFIX}/include/KHR" "${PREFIX}/lib"
    cp include/EGL/egl.h include/EGL/eglext.h include/EGL/eglplatform.h \
      "${PREFIX}/include/EGL/"
    cp include/GL3/gl3.h "${PREFIX}/include/GL3/"
    cp include/KHR/khrplatform.h "${PREFIX}/include/KHR/"
    cp src/library/GL3/rsxgl.h src/library/GL3/gl3ext.h \
      src/library/GL3/rsxgl3ext.h src/library/GL3/rsxgl_compatibility.h \
      "${PREFIX}/include/GL3/"
    cp src/library/libGL.a src/library/libEGL.a "${PREFIX}/lib/"

    /usr/local/ps3dev/ppu/bin/powerpc64-ps3-elf-g++ \
      -std=gnu++17 -I"${PREFIX}/include" -I/usr/local/ps3dev/ppu/include \
      /work/rsxgl_probe.cpp \
      -L"${PREFIX}/lib" -L/usr/local/ps3dev/ppu/lib \
      -lEGL -lGL -lrsx -lgcm_sys -lnet -lio -lsysutil -lsysmodule -lrt -llv2 \
      -o /work/rsxgl-probe.elf
  '

mkdir -p "$(dirname "${PROBE_OUTPUT}")"
cp "${WORK_DIR}/rsxgl-probe.elf" "${PROBE_OUTPUT}"
printf 'RSXGL revision: %s\n' "${RSXGL_REVISION}"
printf 'Installed libraries and headers in volume: %s\n' "${PORTLIBS_VOLUME}"
printf 'Created PPU capability probe: %s\n' "${PROBE_OUTPUT}"
