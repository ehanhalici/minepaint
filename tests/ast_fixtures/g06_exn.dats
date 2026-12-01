// AST fikstur (G06): exception / $raise / try.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

exception ProbeExn of () // beklenen: G06@seen

fn probe_raise(n: int): int = if n < 0 then $raise ProbeExn() else n // beklenen: G06@seen

fn probe_try(n: int): int = try probe_raise(n) with ~ProbeExn() => 0 // beklenen: G06@seen
