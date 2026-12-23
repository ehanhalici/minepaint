// LD_PRELOAD: yalniz tests/wayland/e2e.py. WL_FAULT=fstat: fstat(2) basarisiz olur (dosyanin boyu olculemez); degilse socket(2)
// basarisiz olur (tanitici kalmadi).
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <stdlib.h>
#include <sys/socket.h>
#include <sys/stat.h>

static int no_size(void) { return getenv("WL_FAULT") != NULL; }

int socket(int domain, int type, int protocol) {
    if (no_size()) return ((int (*)(int, int, int))dlsym(RTLD_NEXT, "socket"))(domain, type, protocol);
    errno = EMFILE;
    return -1;
}

int fstat(int fd, struct stat *st) {
    if (!no_size()) return ((int (*)(int, struct stat *))dlsym(RTLD_NEXT, "fstat"))(fd, st);
    st->st_size = 1 << 20;   // yazilmis gorunse de basarisiz cagrinin boyu kullanilmaz
    errno = EIO;
    return -1;
}
