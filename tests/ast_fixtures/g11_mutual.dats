// AST fikstur (G11): ayri bildirilmis fonksiyonlar arasi karsilikli ozyineleme.
// probe_even/probe_odd: extern + implement, metrik yazilamaz (ATS2 `extern fun` metrik almaz) -> rapor.
// probe_top_a/probe_top_b: ayni `and` grubu, metrikli -> temiz (gruplari R5/G11 regex denetler).
// probe_cyc_a (ayri fun) -> probe_cyc_b (extern + implement) -> probe_cyc_a: ikisi de raporlanir.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

extern fun probe_even(n: int): bool
extern fun probe_odd(n: int): bool

implement probe_even(n) = if n <= 0 then true else probe_odd(n - 1) // beklenen: G11x@MISSED
implement probe_odd(n) = if n <= 0 then false else probe_even(n - 1) // beklenen: G11x@MISSED

fun probe_top_a{n:nat} .<n, 0>. (n: int(n)): int = if n <= 0 then 0 else probe_top_b(n - 1)
and probe_top_b{n:nat} .<n, 1>. (n: int(n)): int = probe_top_a(n)

extern fun probe_cyc_b(n: int): int
fun probe_cyc_a(n: int): int = if n <= 0 then 0 else probe_cyc_b(n - 1) // beklenen: G11x@MISSED
implement probe_cyc_b(n) = probe_cyc_a(n) // beklenen: G11x@MISSED

// ayni grup (tek uye), metriksiz oz cagri: regex R5'in de gordugu durum -> G11 gate=seen
fun probe_self(n: int): int = if n <= 0 then 0 else probe_self(n - 1) // beklenen: G11@seen

// kendini cagiran implement: R5 yalniz fun/fnx'e bakar -> G11x gate=MISSED
extern fun probe_impl_self(n: int): int
implement probe_impl_self(n) = if n <= 0 then 0 else probe_impl_self(n - 1) // beklenen: G11x@MISSED
