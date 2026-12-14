// AST fikstur (G02): praxi (hicbir yerde izinli degil) ve primplement'siz extern prfun.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

dataprop PROBE_P(int) = PROBE_P0(0)
extern praxi probe_axiom(): PROBE_P(1) // beklenen: G02@seen
extern prfun probe_lemma(): PROBE_P(0) // beklenen: G02@seen R3@seen
extern prfun probe_proved(): PROBE_P(0) // beklenen: R3@seen
primplement probe_proved() = PROBE_P0()
