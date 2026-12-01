// AST fikstur yuku: g19_include.dats tarafindan #include edilir (ATS disi uzanti).
fn probe_hidden(n: int): int = let
    var i: int = 0
    val () = while (i < n) i := i + 1 // beklenen: G06@MISSED
in i end
