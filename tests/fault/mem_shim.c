/* tests/fault/mem_shim.c
 * LD_PRELOAD bellek hatasi enjeksiyonu (scripts/fault_tests.sh, CPU arka ucunun gercek ikilisi): calloc, yalniz
 * uygulamanin kosarken istedigi bloklarda (dort baytlik piksel dizileri) ve yalniz ilgili dosya VARKEN NULL doner; betik
 * dosyayi uygulama kosarken kurup kaldirir.
 *   MP_MEM_DIR=<dizin>  <dizin>/tile: 1024 x 1024 piksellik diziler (tile, geri al parcasi) basarisiz;
 *                       <dizin>/image: obur buyuk dort baytlik diziler (pencere goruntusu) basarisiz.
 * Her istek <dizin>/log dosyasina `call|inject tile|image` satiri olarak yazilir. */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

void *__libc_calloc(size_t n, size_t sz); /* glibc: dlsym kendisi calloc cagirir */

void *calloc(size_t n, size_t sz) {
  const char *dir;
  if (sz == 4 && n >= 200000 && (dir = getenv("MP_MEM_DIR"))) {
    const char *kind = n == 1048576 ? "tile" : "image";
    char path[512], line[32];
    snprintf(path, sizeof path, "%s/%s", dir, kind);
    int fail = access(path, F_OK) == 0, len = snprintf(line, sizeof line, "%s %s\n", fail ? "inject" : "call", kind);
    snprintf(path, sizeof path, "%s/log", dir);
    int fd = open(path, O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC, 0644);
    if (fd >= 0) {
      if (write(fd, line, (size_t)len) < 0) { /* gunluk en iyi caba */ }
      close(fd);
    }
    if (fail) { errno = ENOMEM; return NULL; }
  }
  return __libc_calloc(n, sz);
}
