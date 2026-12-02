// beklenen: G31
// check_rules.py --selftest fiksturu (G31, sahip kipi): sahip dosyada da baglama tam imza olmali; uzunlugu hedef tipe
// bagli olmayan (size_t) baglama dosyanin 1. satirinda raporlanir.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

extern fun c_memcpy{a:t0p}(dst: &a? >> a, src: ptr, n: size_t):<!wrt> ptr = "mac#memcpy"
