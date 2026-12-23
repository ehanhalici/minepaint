// G09/G27: tek guvenilen okuma baglamasi c_memcpy'nin (win_x11/xlib_copy.dats) uzunlugu hedef tipe statik baglidir
// (`n: size_t(sizeof(a))`): double hedefine int boyu kadar kopya istemek tip hatasidir.
// modul: win
// beklenen: unsolved constraint: .*S2Esizeof
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "win_x11/xlib_copy.dats"

fn bad(src: ptr): ptr = let
    var d: double
    val q = c_memcpy{double}(d, src, sizeof<int>)
in
    q
end
