// S2/G27: tuvalde jest yalniz GERCEK tusla (sol, orta, sag; window/input.sats CanvasButton) secilir. Tus numarasi 0 ve
// 6..255 (BtnNone: yatay tekerlek, basparmak tuslari) jest secimine verilemez: eskiden dugme 0 canvas'ta vurus
// baslatiyordu (route_down(0) = RouteStroke).
// modul: window
// beklenen: unsolved constraint: .*S2Eapp\(S2Ecst\(<=\); S2Eintinf\(1\), S2EVar\(.*S2Eintinf\(0\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "canvas/canvas.sats"
staload "window/input.sats"
staload "window/step_pure.sats"

fn bad(): CanvasGesture = gesture_of(BtnNone(), TipNib(), KeyUp())
