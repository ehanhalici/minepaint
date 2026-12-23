// LD_PRELOAD: yalniz tests/wayland/e2e.py `socket_failed` senaryosu. socket(2) basarisiz olur (tanitici kalmadi).
#include <errno.h>
#include <sys/socket.h>

int socket(int domain, int type, int protocol) {
    (void)domain;
    (void)type;
    (void)protocol;
    errno = EMFILE;
    return -1;
}
