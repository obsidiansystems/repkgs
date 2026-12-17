/* getrlimit for mingw-w64, which has no <sys/resource.h>: unknown, so patch keeps its default
   number of cached directory descriptors */
#ifndef PATCH_MINGW_SYS_RESOURCE_H
#define PATCH_MINGW_SYS_RESOURCE_H
#include <errno.h>
typedef unsigned long rlim_t;
struct rlimit { rlim_t rlim_cur, rlim_max; };
#define RLIMIT_NOFILE 7
#define RLIM_INFINITY ((rlim_t) -1)
static inline int getrlimit (int resource, struct rlimit *rl)
{
  (void) resource; (void) rl;
  errno = ENOSYS;
  return -1;
}
#endif
