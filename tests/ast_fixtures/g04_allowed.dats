// AST fikstur (G04, G04_ALLOWED): check_ast.py --selftest bu dosyayi gecici olarak izinli sayar (src/sys/airlock.hats'in
// rolu): g1ofg0 bulgu vermemeli. g04_g1ofg0.dats ayni yapiyi izinsiz dosyada G04 olarak bekler.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fn probe_g04_allowed(x: int): int = let
    val y = g1ofg0(x)
in y end
