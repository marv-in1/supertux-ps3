// Initial PS3/PPU compatibility stubs for the headless cross-build.
//
// The ps3toolchain newlib image contains headers for more POSIX functions than
// its libc implements.  These definitions make that limitation explicit and
// provide small, deterministic fallbacks for the initial compile/link test.
// They are not a replacement for a native PS3 OS integration layer.

#include <cerrno>
#include <cstdint>
#include <cstdio>
#include <cstring>

#include <pwd.h>
#include <signal.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <sys/types.h>
#include <unistd.h>

namespace {

std::uint64_t ps3_microseconds()
{
  timeval tv{};
  gettimeofday(&tv, nullptr);
  return static_cast<std::uint64_t>(tv.tv_sec) * 1000000ULL +
         static_cast<std::uint64_t>(tv.tv_usec);
}

int ps3_unsupported()
{
  errno = ENOSYS;
  return -1;
}

} // namespace

extern "C" {

// stdio and single-threaded fallback locking.
void flockfile(FILE*)
{
}

void funlockfile(FILE*)
{
}

int fdatasync(int)
{
  return 0;
}

int fchmod(int, mode_t)
{
  return 0;
}

// PhysFS' POSIX backend asks for a home directory through these functions.
uid_t getuid()
{
  return 0;
}

struct passwd* getpwuid(uid_t)
{
  static char name[] = "ps3";
  static char password[] = "";
  static char directory[] = "/dev_hdd0/tmp";
  static char shell[] = "";
  static passwd entry{};
  entry.pw_name = name;
  entry.pw_passwd = password;
  entry.pw_uid = 0;
  entry.pw_gid = 0;
  entry.pw_comment = nullptr;
  entry.pw_gecos = nullptr;
  entry.pw_dir = directory;
  entry.pw_shell = shell;
  return &entry;
}

int getpagesize()
{
  return 4096;
}

long sysconf(int name)
{
#ifdef _SC_PAGESIZE
  if (name == _SC_PAGESIZE) return 4096;
#endif
#ifdef _SC_OPEN_MAX
  if (name == _SC_OPEN_MAX) return 1024;
#endif
#ifdef _SC_NPROCESSORS_ONLN
  if (name == _SC_NPROCESSORS_ONLN) return 1;
#endif
#ifdef _SC_CLK_TCK
  if (name == _SC_CLK_TCK) return 1000000;
#endif
  errno = EINVAL;
  return -1;
}

long pathconf(const char*, int name)
{
#ifdef _PC_NAME_MAX
  if (name == _PC_NAME_MAX) return 255;
#endif
#ifdef _PC_PATH_MAX
  if (name == _PC_PATH_MAX) return 4096;
#endif
#ifdef _PC_PIPE_BUF
  if (name == _PC_PIPE_BUF) return 512;
#endif
  errno = EINVAL;
  return -1;
}

int lstat(const char* path, struct stat* buffer)
{
  return stat(path, buffer);
}

ssize_t readlink(const char*, char*, size_t)
{
  return ps3_unsupported();
}

int symlink(const char*, const char*)
{
  return ps3_unsupported();
}

int pthread_sigmask(int, const sigset_t*, sigset_t* oldset)
{
  // The initial port is single-threaded; preserve a valid empty old set.
  if (oldset) *oldset = 0;
  return 0;
}

// SDL3's generic Unix timer backend is not available in this newlib image.
// Use the portable gettimeofday fallback until a native PPU timer is added.
std::uint64_t SDL_GetPerformanceCounter()
{
  return ps3_microseconds();
}

std::uint64_t SDL_GetPerformanceFrequency()
{
  return 1000000ULL;
}

void SDL_SYS_DelayNS(std::uint64_t ns)
{
  const std::uint64_t start = ps3_microseconds();
  const std::uint64_t delay_us = ns / 1000ULL;
  while (ps3_microseconds() - start < delay_us) {
    // Busy-wait is intentional for this small headless compatibility stub.
  }
}

} // extern "C"
