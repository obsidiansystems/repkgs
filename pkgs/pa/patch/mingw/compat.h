/* What patch uses of POSIX that mingw-w64 lacks and gnulib does not fill in, as patch uses it:
   no owners or groups, no fd-relative chmod, no symlinks, no SIGHUP or SIGCHLD. Read before
   everything else (-include).  */
#ifndef PATCH_MINGW_COMPAT_H
#define PATCH_MINGW_COMPAT_H
#include <sys/types.h>
#include <sys/stat.h>
#include <signal.h>

/* a file type no Windows file has; patch only needs it nonzero and distinct */
#ifndef S_IFLNK
# define S_IFLNK 0120000
#endif
/* signals Windows never delivers: patch only installs handlers for them */
#ifndef SIGHUP
# define SIGHUP 1
#endif
#ifndef SIGCHLD
# define SIGCHLD 17
#endif

static inline int getegid (void) { return 0; }
/* owners and modes are not carried over on Windows: success, as on a file system without them */
static inline int fchown (int fd, int uid, int gid) { (void) fd; (void) uid; (void) gid; return 0; }
static inline int fchmod (int fd, int mode) { (void) fd; (void) mode; return 0; }
#endif
