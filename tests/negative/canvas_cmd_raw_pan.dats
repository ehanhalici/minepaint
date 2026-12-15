// S1/G27: canvas komutu ham tus numarasi ya da pan bayragi tasimaz; jest (canvas/canvas.sats Gesture) basmada bir
// kez secilir. Eski bicim (btn = 1, pan = 1: her olayda bosluk tusundan yeniden hesaplanan pan) kurulamaz.
// modul: window
// beklenen: S2Etyrec\(.*btn.*pan
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/nzfloat.sats"
staload "sys/time_units.sats"
staload "canvas/canvas.sats"
staload "window/step_pure.sats"

fn bad(p: UnitF): CanvasCmd = @{act = CanvasMove(), x = 0.0f, y = 0.0f, btn = 1, pan = 1, pressure = p, now = @{xsec = 0.0}}
