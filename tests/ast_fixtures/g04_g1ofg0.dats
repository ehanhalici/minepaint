// AST fikstur (G04): g1ofg0 / g0ofg1.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fn probe_g04(x: int): int = let
    val y = g1ofg0(x) // beklenen: G04@seen
    val z = g0ofg1(y) // beklenen: G04@seen
in z end

fn probe_opaque(a: arrayref(int, 4), x: int): int = a[g1ofg0(x)] // beklenen: G04@seen
