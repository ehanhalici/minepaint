// E01: `ntm` her cagirana tasinir. Bir kare adimi (app_step: G/C kumesi, ntm yok) sonlanmayan surucuyu (app_drive ile ayni
// imza: `:<!ntm,!exn,!ref,!wrt>`) cagiramaz; `ntm` yalniz NTM_CHAIN zincirinde (src/sys/EFFECTS.md) tasinir.
// modul: window
// beklenen: disallowed effects may be incurred: \[ntm\]
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

extern fun drive_like(n: int):<!ntm,!exn,!ref,!wrt> void

fn step_like(n: int):<!exn,!ref,!wrt> void = drive_like(n)
