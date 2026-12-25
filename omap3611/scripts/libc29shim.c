/* Unversioned LD_PRELOAD shim for the Cybook Odyssey HD FrontLight (glibc 2.8).
 * Exports pipe2() and epoll_create1() (kernel 2.6.32 has both syscalls:
 * __NR_pipe2=359, __NR_epoll_create1=357).  The KOReader ELFs must first have
 * their GLIBC_2.9 version requirement retargeted to GLIBC_2.8 (see
 * omap3611/scripts/patch_elf_glibc28.py); a *versioned* shim does NOT satisfy glibc's
 * verneed check, an unversioned one does.
 *
 * Build in the koreader/kobookeen docker image:
 *   PATH=/opt/x-tools/arm-bookeen-linux-gnueabi/bin:$PATH \
 *     arm-bookeen-linux-gnueabi-gcc -shared -fPIC -O2 -o libc29shim.so libc29shim.c
 * Install as libs/libc29shim.so and LD_PRELOAD it in koreader.sh.
 */
#include <unistd.h>
#include <sys/syscall.h>

#ifndef SYS_pipe2
#define SYS_pipe2 359
#endif
#ifndef SYS_epoll_create1
#define SYS_epoll_create1 357
#endif

int pipe2(int pipefd[2], int flags)
{
    return syscall(SYS_pipe2, pipefd, flags);
}

int epoll_create1(int flags)
{
    return syscall(SYS_epoll_create1, flags);
}
