// S4/S7/G27: vurus zamani X sunucu zamanidir (XSec); kabugun okudugu saat (ClockSec) onun yerine DERLENMEZ. Eskiden ikisi
// de double'di: CanvasIdle/Undo/Redo komutlari saat ornegini X zamani alanina koyuyordu ve iki taban karisabiliyordu
// (sys/time_units.sats).
// modul: window
// beklenen: The actual term is: S2Etyrec\(flt0; npf=-1; clk=S2Ecst\(double\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"
staload "sys/time_units.sats"
staload "canvas/canvas.sats"
staload "window/step_pure.sats"

fn bad(ev: XInput, p: UnitF): CanvasCmd =
    @{act = CanvasTick(), x = 0.0f, y = 0.0f, gesture = GestureNone(), pressure = p, now = ev.now}
