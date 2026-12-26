#ifndef SUPERTUX_PS3_NEWLIB_COMPAT_H
#define SUPERTUX_PS3_NEWLIB_COMPAT_H

/*
 * The PS3 toolchain's newlib headers omit a few C99 declarations which
 * libstdc++ expects when _GLIBCXX_USE_C99_MATH_TR1 is enabled.  These
 * wrappers use compiler builtins and are force-included only for PS3 C++
 * sources.  A template for nexttoward avoids colliding with libstdc++'s own
 * overload when long double and double have the same representation.
 */
static inline long double log2l(long double x)
{
  return __builtin_log2l(x);
}

static inline long double logbl(long double x)
{
  return __builtin_logb(x);
}

template<typename T, typename U>
static inline long double nexttoward(T x, U y)
{
  return (long double)__builtin_nextafter((double)x, (double)y);
}

static inline float nexttowardf(float x, float y)
{
  return __builtin_nextafterf(x, y);
}

static inline long double nexttowardl(long double x, long double y)
{
  return (long double)__builtin_nextafter((double)x, (double)y);
}

#endif
