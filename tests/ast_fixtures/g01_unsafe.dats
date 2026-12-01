// AST fikstur (G01): unsafe.sats staload'u ve $UN takma adi. check_ast.py --selftest bunu bekler.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload UN = "prelude/SATS/unsafe.sats" // beklenen: G01@seen

fn probe_g01(x: int): bool = $UN.cast{bool}(x) // beklenen: G01@seen
