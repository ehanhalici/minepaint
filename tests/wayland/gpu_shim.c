// LD_PRELOAD: yalniz tests/wayland/e2e.py `gpu_faults` senaryosu. GPU_FAULT=<islev>[:n]: o EGL/GBM islevinin n. ve sonraki cagrilari
// basarisiz doner; gercek islev cagrilmaz. eglMakeCurrent'in yalniz birakma bicimi (surface = yok) bozulur.
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>

static int fails(const char *name) {
    static int seen;
    const char *want = getenv("GPU_FAULT");
    size_t n = strlen(name);
    if (!want || strncmp(want, name, n) != 0 || (want[n] != 0 && want[n] != ':'))
        return 0;
    return ++seen >= (want[n] == ':' ? atoi(want + n + 1) : 1);
}

#define REAL(ret, name, args) ((ret(*) args)dlsym(RTLD_NEXT, #name))

unsigned eglInitialize(void *d, int *a, int *b) {
    return fails("eglInitialize") ? 0 : REAL(unsigned, eglInitialize, (void *, int *, int *))(d, a, b);
}
void *eglCreateContext(void *d, void *c, void *s, const int *a) {
    return fails("eglCreateContext") ? NULL : REAL(void *, eglCreateContext, (void *, void *, void *, const int *))(d, c, s, a);
}
void *eglCreatePlatformWindowSurface(void *d, void *c, void *w, const ptrdiff_t *a) {
    return fails("eglCreatePlatformWindowSurface") ? NULL
        : REAL(void *, eglCreatePlatformWindowSurface, (void *, void *, void *, const ptrdiff_t *))(d, c, w, a);
}
unsigned eglMakeCurrent(void *d, void *w, void *r, void *c) {
    if (w ? fails("eglMakeCurrent") : fails("eglReleaseCurrent"))
        return 0;
    return REAL(unsigned, eglMakeCurrent, (void *, void *, void *, void *))(d, w, r, c);
}
unsigned eglSwapBuffers(void *d, void *s) {
    return fails("eglSwapBuffers") ? 0 : REAL(unsigned, eglSwapBuffers, (void *, void *))(d, s);
}
void *gbm_create_device(int fd) {
    return fails("gbm_create_device") ? NULL : REAL(void *, gbm_create_device, (int))(fd);
}
void *gbm_surface_lock_front_buffer(void *s) {
    return fails("gbm_surface_lock_front_buffer") ? NULL : REAL(void *, gbm_surface_lock_front_buffer, (void *))(s);
}
int gbm_bo_get_fd(void *b) {
    return fails("gbm_bo_get_fd") ? -1 : REAL(int, gbm_bo_get_fd, (void *))(b);
}
int gbm_bo_get_plane_count(void *b) {
    return fails("gbm_bo_get_plane_count") ? 2 : REAL(int, gbm_bo_get_plane_count, (void *))(b);
}
