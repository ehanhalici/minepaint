// src/sys/capability.sats
// Tum "yasiyor" yetenek kanitlari tek soyut view'dan turetilir: CAP(tur, kimlik).
// AKSIYOM YOKTUR: CAP'in modeli (assume) ve cap_mint/cap_burn ispatlari (primplement) yalniz
// src/sys/capability.dats icindedir. Bu yuzde CAP soyuttur; disarida CAP ureten tek yol cap_mint'tir.
//
// Uretim/yakma yetkisi TIPLE sinirlidir (lint degil): cap_mint/cap_burn, kanit turunun SAHIP modulune ait
// soyut bir yetki onermesi (CAP_AUTH_*) ister. Her CAP_AUTH_* yalniz sahibinin .dats dosyasinda
// `assume CAP_AUTH_X = unit_p` ile acilir (G03: ad -> tek sahip dosya); baska her yerde soyuttur ve
// uretilemez, dolayisiyla yetkisiz bir yerden cap_mint cagrisi `patsopt -tc` hatasidir
// (tests/negative/cap_mint_unauthorized.dats). CAP_OWNER(a, k) hangi yetkinin hangi turu urettigini sabitler:
// bir sahip yalniz kendi turlerini uretebilir (tests/negative/cap_mint_wrong_kind.dats).
//
// Sahipler (her biri tek dosya):
//   CAP_AUTH_LAYER   canvas/layer.dats          LAYER
//   CAP_AUTH_CANVAS  canvas/canvas.dats         CANVAS
//   CAP_AUTH_MAPPING draw_engine/mapping.dats   MAPPING
//   CAP_AUTH_BRUSH   draw_engine/brush.dats     BRUSH
//   CAP_AUTH_WINDOW  window/window.dats         X, GL (yalniz basarili display_open / glctx_create)
//   CAP_AUTH_ENV     sys/effect_root.dats       FS, CLOCK, LOG (env_open, surec basina bir kez)
// Sahip icinde NE ZAMAN uretildigi (*_new olusturmada; *_claim "yasiyor + alinmamis" calisma zamani denetiminden
// sonra) sahibin calisma zamani durumuyla korunur; bu kisim tipte degildir (bkz. SKILL.md G02/G23).

absview CAP(kind:int,id:int)

stadef KIND_LAYER = 3
stadef KIND_MAPPING = 7
stadef KIND_CANVAS = 8
stadef KIND_BRUSH = 9
stadef KIND_GL = 10
stadef KIND_X = 11
stadef KIND_FS = 12
stadef KIND_CLOCK = 13
stadef KIND_LOG = 14

// Sahip yetkileri: soyut onermeler, her biri yalniz sahip .dats'ta assume edilir.
absprop CAP_AUTH_LAYER
absprop CAP_AUTH_CANVAS
absprop CAP_AUTH_MAPPING
absprop CAP_AUTH_BRUSH
absprop CAP_AUTH_WINDOW
absprop CAP_AUTH_ENV

// Yetki -> tur iliskisi: tur ve kimlik statik indeks oldugu icin farkli turdeki kanitlar birbirinin yerine
// kullanilamaz (LAYER kaniti MAPPING islemine verilemez) ve bir sahip baska bir sahibin turunu uretemez.
dataprop CAP_OWNER(prop, int) =
    | OWN_LAYER(CAP_AUTH_LAYER, KIND_LAYER) of ()
    | OWN_CANVAS(CAP_AUTH_CANVAS, KIND_CANVAS) of ()
    | OWN_MAPPING(CAP_AUTH_MAPPING, KIND_MAPPING) of ()
    | OWN_BRUSH(CAP_AUTH_BRUSH, KIND_BRUSH) of ()
    | OWN_X(CAP_AUTH_WINDOW, KIND_X) of ()
    | OWN_GL(CAP_AUTH_WINDOW, KIND_GL) of ()
    | OWN_FS(CAP_AUTH_ENV, KIND_FS) of ()
    | OWN_CLOCK(CAP_AUTH_ENV, KIND_CLOCK) of ()
    | OWN_LOG(CAP_AUTH_ENV, KIND_LOG) of ()

// Ispatli (primplement: sys/capability.dats). Yakma da yetki ister: sahip disinda bir modul kaniti sessizce
// dusuremez (sahibin claim bayragi takili kalirdi); geri verme yalniz sahibin *_stash/*_free yuzundendir.
prfun cap_mint{a:prop}{k,i:int}(own: CAP_OWNER(a, k), auth: a): CAP(k, i)
prfun cap_burn{a:prop}{k,i:int}(own: CAP_OWNER(a, k), auth: a, pf: CAP(k, i)): void
