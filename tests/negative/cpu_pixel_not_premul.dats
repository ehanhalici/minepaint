// CPU arka ucu: on-carpilmis degismez (r <= a) TIPTEDIR; kirmizisi alfasindan buyuk tile pikseli kurulamaz.
// modul: gfx
// beklenen: unsolved constraint: .*S2Ecst\(<=\); S2EVar\([0-9]+->S2Eintinf\(2\)\), S2EVar\([0-9]+->S2Eintinf\(1\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/narrow.hats"
staload "gfx_cpu/px.sats"

fn bad():<> TilePixel = @{pb = uchar_of_byte(0), pg = uchar_of_byte(0), pr = uchar_of_byte(2), pa = uchar_of_byte(1)}
