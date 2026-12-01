// G02/G21/G27: LAYER_LIVE yalniz canvas/layer.dats icinde uretilebilir. Sahip disinda CAP_AUTH_LAYER soyuttur;
// unit_p() onun yerine gecmez, dolayisiyla yetkisiz cap_mint tip hatasidir (lint degil, patsopt -tc).
// modul: canvas
// beklenen: The needed term is: S2Ecst\(CAP_AUTH_LAYER\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/capability.sats"
staload "canvas/layer_view.sats"

fn forge(): (LAYER_LIVE(0) | int(0)) = (cap_mint(OWN_LAYER(), unit_p()) | 0)
