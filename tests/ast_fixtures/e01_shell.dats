// AST fikstur (E01, kabuk sinifi): selftest bu dosyayi gecici olarak kabuk kumesine ekler (canvas/ui/gl kabugu).
// Izinli: :<>, :<!wrt> ve G/C kumesi :<!exn,!ref,!wrt>; annotasyonsuz (tum etkiler) ve `ntm` iceren hicbir etki yok.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

extern fun e01s_ext_none(x: int): int // beklenen: E01@MISSED
extern fun e01s_ext_pure(x: int):<> int
extern fun e01s_ext_wrt(x: &int):<!wrt> void
extern fun e01s_ext_io(x: int):<!exn,!ref,!wrt> int
extern fun e01s_ext_ntm(x: int):<!ntm> int // beklenen: E01@MISSED
extern fun e01s_ext_all(x: int):<!exn,!ref,!wrt,!ntm> int // beklenen: E01@MISSED
extern fun e01s_ext_exn(x: int):<!exn> int // beklenen: E01@MISSED

fn e01s_fn_none(x: int): int = x // beklenen: E01@MISSED

fn e01s_fn_io(x: int):<!exn,!ref,!wrt> int = x

fn e01s_fn_ntm(x: int):<!ntm> int = x // beklenen: E01@MISSED

fun e01s_rec{n:nat} .<n>. (x: int(n)):<!exn,!ref,!wrt> int = if x > 0 then e01s_rec(x - 1) else 0

fn e01s_outer(x: int):<!exn,!ref,!wrt> int = let
    fn e01s_local_none(y: int): int = y // beklenen: E01@MISSED
    fn e01s_local_io(y: int):<!exn,!ref,!wrt> int = y
in
    e01s_local_io(x)
end
