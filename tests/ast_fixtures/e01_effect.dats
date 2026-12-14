// AST fikstur (E01): etki annotasyonu zorunlu dosya (selftest bu dosyayi gecici olarak saf kumeye ekler).
// Izinli: :<> ve :<!wrt>; prfn/prfun ve implement annotasyon tasimaz.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

extern fun e01_ext_none(x: int): int // beklenen: E01@MISSED
extern fun e01_ext_pure(x: int):<> int
extern fun e01_ext_io(x: int):<!exn,!ref,!wrt> int // beklenen: E01@MISSED
extern fun{} e01_tmpl_none(x: int): int // beklenen: E01@MISSED
extern fun{} e01_tmpl_pure(x: int):<> int
extern fun e01_c_bind(x: float):<> float = "mac#expf" // beklenen: G16@seen

implement e01_ext_pure(x) = x

fn e01_fn_none(x: int): int = x // beklenen: E01@MISSED

fn e01_fn_pure(x: int):<> int = x

fn e01_fn_wrt(x: &int):<!wrt> void = x := 1

fn e01_fn_ntm(x: int):<!ntm> int = x // beklenen: E01@MISSED

fn
e01_multiline
  {n:nat}
(
  x: int(n)
):<!wrt> int = x

fun e01_rec{n:nat} .<n>. (x: int(n)):<> int = if x > 0 then e01_rec(x - 1) else 0

fn e01_outer(x: int):<> int = let
    fn e01_local_none(y: int): int = y // beklenen: E01@MISSED
    fn e01_local_pure(y: int):<> int = y
in
    e01_local_pure(x)
end

prfn e01_prf(): void = ()
