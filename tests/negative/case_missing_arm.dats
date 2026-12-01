// G05/G27: case+ proje datatype'inin tum kurucularini kapsamali; eksik kol (BtnWheelDown) derleme hatasidir.
// modul: window
// beklenen: error\(3\): pattern match is nonexhaustive
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "window/input.sats"

fn code_of(b: MouseBtn): int =
    case+ b of
    | BtnNone() => 0
    | BtnLeft() => 1
    | BtnMiddle() => 2
    | BtnRight() => 3
    | BtnWheelUp() => 4
