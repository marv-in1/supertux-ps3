#!/usr/bin/env bash
# Build the additional PPU port libraries used by the initial SuperTux PS3 build.
# Run setup-toolchain.sh first so that PS3DEV/PSL1GHT and the compiler are present.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
: "${PS3DEV:?Set PS3DEV to the PS3 development prefix}"
export PSL1GHT="${PSL1GHT:-${PS3DEV}}"
PREFIX="${PS3_PORTLIBS_PREFIX:-${PS3DEV}/portlibs/ppu}"
WORK="${PS3_PORTLIBS_WORKDIR:-${PS3DEV}/src/supertux-portlibs}"
JOBS="${JOBS:-2}"
CMAKE="${CMAKE:-cmake}"

CC="$(command -v powerpc64-ps3-elf-gcc)"
CXX="$(command -v powerpc64-ps3-elf-g++)"
AR="$(command -v powerpc64-ps3-elf-ar)"
RANLIB="$(command -v powerpc64-ps3-elf-ranlib)"
mkdir -p "${PREFIX}" "${WORK}"
export PKG_CONFIG_LIBDIR="${PREFIX}/lib/pkgconfig"
export PKG_CONFIG_PATH="${PREFIX}/lib/pkgconfig"

clone() {
  local name="$1" url="$2" revision="$3"
  if [[ ! -d "${WORK}/${name}/.git" ]]; then
    git clone "${url}" "${WORK}/${name}"
  fi
  # Keep the build reproducible and compatible with the saved patches.
  # Checkout fails rather than overwriting local changes in an existing tree.
  if [[ "$(git -C "${WORK}/${name}" rev-parse HEAD)" != "${revision}" ]]; then
    git -C "${WORK}/${name}" checkout --detach "${revision}"
  fi
}

apply_patch() {
  local src="$1" patch="$2"
  if git -C "${src}" apply --check "${patch}" >/dev/null 2>&1; then
    git -C "${src}" apply "${patch}"
  elif ! git -C "${src}" apply --reverse --check "${patch}" >/dev/null 2>&1; then
    echo "Patch does not apply cleanly: ${patch}" >&2
    return 1
  fi
}

build() {
  local src="$1" build_dir="$2"
  shift 2
  env -u LD_LIBRARY_PATH "${CMAKE}" -S "${src}" -B "${build_dir}" \
    -DCMAKE_SYSTEM_NAME=Generic \
    -DCMAKE_SYSTEM_PROCESSOR=powerpc64 \
    -DCMAKE_C_COMPILER="${CC}" \
    -DCMAKE_CXX_COMPILER="${CXX}" \
    -DCMAKE_AR="${AR}" \
    -DCMAKE_RANLIB="${RANLIB}" \
    -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
    -DCMAKE_INSTALL_PREFIX="${PREFIX}" \
    -DCMAKE_PREFIX_PATH="${PREFIX}" \
    -DCMAKE_FIND_ROOT_PATH="${PREFIX}" \
    "-DCMAKE_C_FLAGS=-D_GNU_SOURCE -I${PREFIX}/include -L${PREFIX}/lib" \
    -DCMAKE_EXE_LINKER_FLAGS="-L${PREFIX}/lib" \
    "$@"
  env -u LD_LIBRARY_PATH "${CMAKE}" --build "${build_dir}" -j"${JOBS}"
  env -u LD_LIBRARY_PATH "${CMAKE}" --install "${build_dir}"
}

clone physfs https://github.com/icculus/physfs.git 3fe80d8762eb8effa1883d487bda109a79dfb081
apply_patch "${WORK}/physfs" "${ROOT_DIR}/ps3/patches/physfs-pthread-emb.patch"
build "${WORK}/physfs" "${WORK}/build-physfs" \
  -DCMAKE_C_FLAGS="-D__unix__ -D_GNU_SOURCE -I${PREFIX}/include -I${PSL1GHT}/ppu/include -L${PREFIX}/lib" \
  -DPHYSFS_BUILD_STATIC=ON -DPHYSFS_BUILD_SHARED=OFF \
  -DPHYSFS_BUILD_TEST=OFF -DPHYSFS_BUILD_DOCS=OFF -DPHYSFS_PLATFORM_SDL3=OFF \
  -DPHYSFS_ARCHIVE_7Z=OFF -DPHYSFS_ARCHIVE_GRP=OFF -DPHYSFS_ARCHIVE_WAD=OFF \
  -DPHYSFS_ARCHIVE_CSM=OFF -DPHYSFS_ARCHIVE_HOG=OFF -DPHYSFS_ARCHIVE_MVL=OFF \
  -DPHYSFS_ARCHIVE_QPAK=OFF -DPHYSFS_ARCHIVE_ROFS=OFF -DPHYSFS_ARCHIVE_SLB=OFF \
  -DPHYSFS_ARCHIVE_ISO9660=OFF -DPHYSFS_ARCHIVE_VDF=OFF \
  -DPHYSFS_ARCHIVE_LECARCHIVES=OFF -DPHYSFS_ARCHIVE_POD=OFF

clone fmt https://github.com/fmtlib/fmt.git ec3aa082b5df5b3bf57add08f065d8a74fe75bc9
build "${WORK}/fmt" "${WORK}/build-fmt" \
  -DBUILD_SHARED_LIBS=OFF -DFMT_TEST=OFF -DFMT_DOC=OFF -DFMT_OS=OFF

clone glm https://github.com/g-truc/glm.git 6f14f4792a0cde5d0cf2c910506724d61cb95834
build "${WORK}/glm" "${WORK}/build-glm" \
  -DGLM_BUILD_LIBRARY=OFF -DGLM_BUILD_TESTS=OFF -DGLM_BUILD_INSTALL=ON

clone freetype https://github.com/freetype/freetype.git 7f8530a61d4619cccd20009ad41bcd578703d71f
build "${WORK}/freetype" "${WORK}/build-freetype" \
  -DCMAKE_C_FLAGS="-D__unix__ -D_GNU_SOURCE -I${PREFIX}/include -L${PREFIX}/lib" \
  -DBUILD_SHARED_LIBS=OFF -DFT_DISABLE_ZLIB=ON -DFT_DISABLE_BZIP2=ON \
  -DFT_DISABLE_PNG=ON -DFT_DISABLE_HARFBUZZ=ON -DFT_DISABLE_BROTLI=ON \
  -DFT_DISABLE_HVF=ON

clone SDL https://github.com/libsdl-org/SDL.git bf731bfdc4bd8d2332b28b5d250118559731e4e7
apply_patch "${WORK}/SDL" "${ROOT_DIR}/ps3/patches/sdl3-generic-ps3.patch"
build "${WORK}/SDL" "${WORK}/build-SDL" \
  "-DCMAKE_C_FLAGS=-DSDL_PLATFORM_PS3=1 -D_GNU_SOURCE -I${PREFIX}/include -L${PREFIX}/lib" \
  -DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TEST_LIBRARY=OFF \
  -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF -DSDL_INSTALL=ON -DSDL_INSTALL_DOCS=OFF \
  -DSDL_PTHREADS=ON -DSDL_PTHREADS_SEM=OFF -DSDL_OPENGL=OFF \
  -DSDL_OPENGLES=OFF -DSDL_HIDAPI=OFF -DSDL_LIBC=ON

clone SDL_image https://github.com/libsdl-org/SDL_image.git e165f97cfb02aa3ada8a24f8f9d9e034f578d097
build "${WORK}/SDL_image" "${WORK}/build-SDL_image" \
  "-DCMAKE_C_FLAGS=-DSDL_PLATFORM_PS3=1 -D_GNU_SOURCE -I${PREFIX}/include -L${PREFIX}/lib" \
  -DBUILD_SHARED_LIBS=OFF -DSDLIMAGE_VENDORED=OFF -DSDLIMAGE_SAMPLES=OFF \
  -DSDLIMAGE_TESTS=OFF -DSDLIMAGE_INSTALL=ON -DSDLIMAGE_DEPS_SHARED=OFF \
  -DSDLIMAGE_PNG_SHARED=OFF -DSDLIMAGE_JPG_SHARED=OFF -DSDLIMAGE_AVIF=OFF \
  -DSDLIMAGE_TIF=OFF -DSDLIMAGE_WEBP=OFF -DSDLIMAGE_SVG=OFF \
  -DSDLIMAGE_PNG=ON -DSDLIMAGE_JPG=ON -DSDLIMAGE_PNG_LIBPNG=OFF

clone SDL_ttf https://github.com/libsdl-org/SDL_ttf.git f743142d792c476d78f6a91092aff12e3625f068
build "${WORK}/SDL_ttf" "${WORK}/build-SDL_ttf" \
  "-DCMAKE_C_FLAGS=-DSDL_PLATFORM_PS3=1 -D_GNU_SOURCE -I${PREFIX}/include -L${PREFIX}/lib" \
  -DBUILD_SHARED_LIBS=OFF -DSDLTTF_VENDORED=OFF -DSDLTTF_SAMPLES=OFF \
  -DSDLTTF_INSTALL=ON -DSDLTTF_HARFBUZZ=OFF -DSDLTTF_PLUTOSVG=OFF

# SDL3_image's config includes this helper but does not install it itself.
cp "${PREFIX}/lib/cmake/SDL3_ttf/PkgConfigHelper.cmake" \
   "${PREFIX}/lib/cmake/SDL3_image/PkgConfigHelper.cmake"

echo "PPU port libraries installed in ${PREFIX}"
