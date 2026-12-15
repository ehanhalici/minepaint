// T8/E1: her mapping girdisi girdi cercevesinde (draw_engine/input_id.sats InputFrame) ya hesaplanir ya da acikca
// notr birakilir. Eskiden girdi tamponu 0 ile doluyordu ve yazilmayan egim girdileri sessizce 0 kaliyordu (libmypaint
// egimsiz kalemde tilt_declination 90). Kayit literalinden alan (burada tiltdeclination) eksikse derlenmez (patsopt
// tanisi alan sayisi uyusmazligidir; alan adi tanida gecmez).
// modul: draw_engine
// beklenen: error\(3\): more record fields than expected
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "draw_engine/input_id.sats"

fn bad(p: float):<> InputFrame = @{
    pressure = p,
    random = 0.0f,
    stroke = 0.0f,
    direction = 0.0f,
    tiltascension = 0.0f,
    speed1 = 0.0f,
    speed2 = 0.0f,
    custom = 0.0f,
    directionangle = 0.0f,
    attackangle = 0.0f,
    tiltdeclinationx = 90.0f,
    tiltdeclinationy = 90.0f,
    gridmapx = 0.0f,
    gridmapy = 0.0f,
    viewzoom = 0.0f,
    brushradius = 0.0f,
    barrelrotation = 0.0f
}
