// S1/S2/G27: isaretci eylemi (CanvasDown/CanvasMove/CanvasUp) yalniz gercek bir jestle (pan, boya, silgi; indeks >= 1)
// kurulur. "Jest yok" (GestureNone) ile basma komutu derlenmez: canvas'a tussuz vurus gidemez.
// modul: window
// beklenen: unsolved constraint: .*S2Eapp\(S2Ecst\(>=\); S2EVar\(.*S2Eintinf\(1\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"
staload "sys/time_units.sats"
staload "canvas/canvas.sats"
staload "window/step_pure.sats"

fn bad(p: UnitF): CanvasCmd = @{act = CanvasDown(), x = 0.0f, y = 0.0f, gesture = GestureNone(), pressure = p, now = @{esec = 0.0}}
