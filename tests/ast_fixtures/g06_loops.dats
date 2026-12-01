// AST fikstur (G06): while / for donguleri.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fn probe_while(n: int): int = let
    var i: int = 0
    val () = while (i < n) i := i + 1 // beklenen: G06@seen
in i end

fn probe_for(n: int): int = let
    var i: int = 0
    var s: int = 0
    val () = for (i := 0; i < n; i := i + 1) s := s + i // beklenen: G06@seen
in s end
