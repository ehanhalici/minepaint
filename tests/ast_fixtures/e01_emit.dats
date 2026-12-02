// AST fikstur (E01, sahne sinifi): selftest bu dosyayi gecici olarak sahne kumesine ekler (ui/scene.*). G/C kumesi
// yalniz `{v:view}` sablon basliklarinda izinlidir (scene$emit'e bagli sablonlar); digerleri saf kalir.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

extern fun{v:view} e01e_emit(pf: !v | c: int):<!exn,!ref,!wrt> void
extern fun{v:view} e01e_scene(pf: !v | c: int):<!exn,!ref,!wrt> void
extern fun{v:view} e01e_scene_none(pf: !v | c: int): void // beklenen: E01@MISSED
extern fun{v:view} e01e_scene_ntm(pf: !v | c: int):<!ntm> void // beklenen: E01@MISSED
extern fun e01e_cmd(c: int):<> int
extern fun e01e_plain_io(c: int):<!exn,!ref,!wrt> int // beklenen: E01@MISSED

fn{v:view} e01e_helper(pf: !v | c: int):<!exn,!ref,!wrt> void = e01e_emit<v>(pf | c)

fn e01e_plain(c: int):<!wrt> int = c

fn e01e_outer(c: int):<> int = let
    fn e01e_local_io(y: int):<!exn,!ref,!wrt> int = y // beklenen: E01@MISSED
in
    c
end

fn{v:view} e01e_looper(pf: !v | c: int):<!exn,!ref,!wrt> void = let
    fun loop{i:nat} .<i>. (pf: !v | i: int(i)):<!exn,!ref,!wrt> void =
        if i > 0 then loop(pf | i - 1) else ()
    fun loop_plain{i:nat} .<i>. (i: int(i)):<!exn,!ref,!wrt> void = () // beklenen: E01@MISSED
in
    loop(pf | 3)
end
