// G02/G21/G27: GFX_IO (WIN_IO(1)) yalniz window/window.dats gfx_start'te uretilir. Sahip disinda WIN_IO soyuttur;
// yerel bir dataview da onun yerine gecmez, dolayisiyla kanit uydurmak tip hatasidir (lint degil, patsopt -tc).
// (Katman/canvas/firca kanit turleri yoktur: o tutamaclarin gecerliligi statik sayi indeksidir; uydurma denemeleri
// handle_layer_forge, handle_int_forge, arena_count_forge testlerindedir.)
// modul: canvas
// beklenen: The needed term is: S2Eapp\(S2Ecst\(WIN_IO\); S2Eintinf\(1\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"
staload "gfx/gfx.sats"

dataview my_gl =
    MY_GL of ()

fn forge(): (GFX_IO | void) = (MY_GL() | ())
