// AST fikstur (G06): $extfcall ve $effmask.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fn probe_ext(n: int): int = $extfcall(int, "abs", n) // beklenen: G06@seen

fn probe_mask(n: int): int = $effmask_all(n + 1) // beklenen: G06@seen
