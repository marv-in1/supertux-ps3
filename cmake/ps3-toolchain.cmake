# CMake toolchain for the Cell PPU used by PSL1GHT.
# Invoke CMake with -DCMAKE_TOOLCHAIN_FILE=cmake/ps3-toolchain.cmake.

set(CMAKE_SYSTEM_NAME Generic)
set(CMAKE_SYSTEM_PROCESSOR powerpc64)
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)

set(CMAKE_C_COMPILER powerpc64-ps3-elf-gcc)
set(CMAKE_CXX_COMPILER powerpc64-ps3-elf-g++)
set(CMAKE_AR powerpc64-ps3-elf-ar)
set(CMAKE_RANLIB powerpc64-ps3-elf-ranlib)
set(CMAKE_STRIP powerpc64-ps3-elf-strip)

# Do not accidentally use host programs or host libraries during cross builds.
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)

if(DEFINED ENV{PS3DEV})
  list(APPEND CMAKE_FIND_ROOT_PATH "$ENV{PS3DEV}/portlibs/ppu" "$ENV{PS3DEV}/ppu")
endif()
if(DEFINED ENV{PSL1GHT})
  list(APPEND CMAKE_FIND_ROOT_PATH "$ENV{PSL1GHT}/ppu")
endif()

# Keep the platform switch visible to the rest of the build. Desktop builds are
# unchanged unless this toolchain file is explicitly selected.
set(SUPERTUX_PS3 ON CACHE BOOL "Build for PS3/PPU with PSL1GHT" FORCE)
add_compile_definitions(__PS3__)
