// check_rules.py --selftest fiksturu (G31): Xlib bellegini okuyan memcpy baglamasi yalniz src/win_x11/xlib_copy.dats'ta;
// baska dosyada memcpy baglamak ya da c_memcpy adini kullanmak raporlanmali (`beklenen: KURAL`).
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

// sahip disinda ikinci bir memcpy baglamasi (uzunluk tipe bagli olsa bile)
extern fun my_copy{a:t0p}(dst: &a? >> a, src: ptr, n: size_t(sizeof(a))): ptr = "mac#memcpy" // beklenen: G31

extern fun c_memcpy{a:t0p}(dst: &a? >> a, src: ptr, n: size_t(sizeof(a))):<!wrt> ptr // beklenen: G31

fn peek(src: ptr): int = let
    var x: int
    val q = c_memcpy{int}(x, src, sizeof<int>) // beklenen: G31
in
    if q = addr@(x) then x else 0
end
