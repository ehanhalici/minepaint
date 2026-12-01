// AST fikstur (G03): ASSUME_OWNERS disinda assume.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

abstype ProbeT = ptr
assume ProbeT = ptr // beklenen: G03@seen
