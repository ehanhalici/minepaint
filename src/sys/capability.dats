// src/sys/capability.dats
// CAP(tur, kimlik)'in TEK modeli ve cap_mint/cap_burn ispatlari. CAP burada bos bir view'dur (unit_v): kanitin
// calisma zamani karsiligi yoktur; anlami "sahip modul bu kimligi yasiyor ve odunc verilmis olarak isaretledi"
// sozlesmesidir ve sahip modulun calisma zamani durumuyla korunur. Bu dosya C kodu uretmez (yalniz kanit).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/capability.sats"

assume CAP(k, i) = unit_v

primplement cap_mint(own, auth) = unit_v()

primplement cap_burn(own, auth, pf) = let
    prval unit_v() = pf
in
    ()
end
