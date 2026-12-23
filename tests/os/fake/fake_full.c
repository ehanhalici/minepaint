/* tests/os/fake/fake_full.c: sozlesme programi icin dolu disk (OS_TEST=full): eski dosya var, yeni bayt sigmaz. */
#include "fake_fs.h"
#include <stdlib.h>
#include <string.h>
__attribute__((constructor)) static void full_disk(void) {
  const char *m = getenv("OS_TEST");
  if (!m || strcmp(m, "full") != 0) return;
  fk_store("C:\\Users\\x\\AppData\\Roaming\\MinePaint\\session.conf", "eski\n");
  fk_capacity = 0;
}
