// AST fikstur (G05): case- ve val-.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

datatype probe_ab = PA | PB

fn probe_case(x: probe_ab): int = case- x of PA() => 1 // beklenen: G05@seen

fn probe_val(x: @(bool, int)): int = let
    val- @(true, k) = x // beklenen: G05@seen
in k end

fn probe_plain(x: probe_ab): int = case x of PA() => 1 | PB() => 2 // beklenen: G05@seen
