// AST fikstur (G11, NONTERM_ALLOWED): sonlanmayan fonksiyon izni adlandirilmis `dosya:fonksiyon`dur.
// check_ast.py --selftest `drive_ok`'u gecici olarak izinli sayar: bulgu yoktur. Ayni dosyadaki `drive_bad` (ikinci
// metriksiz ozyineleme) izinli degildir: G11 gate=seen. src/window/events.dats app_drive'in kalibi budur.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

extern fun probe_step(n: int): bool

fun drive_ok(n: int):<!all> void = if probe_step(n) then drive_ok(n) else ()

fun drive_bad(n: int):<!all> void = if probe_step(n) then drive_bad(n) else () // beklenen: G11@seen
