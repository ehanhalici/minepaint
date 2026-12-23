// AST fikstur (check_rules regex kurallarinin AST ikizleri): yapi kurallari. R1 `%{`, R3 extern prfun, R7 kutulu
// Option kurucusu, R18 etki kaniti kurucusu, G05 $showtype, G08 yuklu datatype, G26 atilan sonuc, R15/G05b joker
// kollari, G16 sinir disi C baglamasi. `@MISSED` satirlari regex'in satir satir okuyamadigi yazimlardir.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

%{ // beklenen: R1@seen
int twin_probe_c = 1;
%}

extern prfun twin_prf(): void // beklenen: R3@seen
primplement twin_prf() = ()

dataprop TWIN_EFF = EFF_CONN of ()

datatype twin_box = TB of int // beklenen: G08@seen
datatype twin_enum = TE1 | TE2 of ()
extern fun twin_g(x: int): twin_enum
extern fun twin_f(x: int): int
extern fun twin_bind(x: int): int = "mac#twin_c" // beklenen: G16@seen

fn twin_forms(x: int): int = let
    prval pf = EFF_CONN() // beklenen: R18@seen
    val o = Some(x) // beklenen: R7@seen
    val () = $showtype(x) // beklenen: G05@seen
    val _ = twin_f(1) // beklenen: G26@seen
    val _r = twin_f(2) // beklenen: G26@seen
    val _: int = twin_f(3) // beklenen: G26@MISSED
    val a = case+ x of
        | 0 => 1
        | _ => 2 // beklenen: R15@seen
    val b = case+ x of
        | 0 => 1
        | (_) => 2 // beklenen: R15@MISSED
    val c = case+ x of | 0 => 1 | _ => 3 // beklenen: R15@seen
    val d = case+ twin_g(x) of
        | TE1() => 1
        | v => 2 // beklenen: G05b@seen
    val e = case+ x of
        | 1 => 1
        | v => v
    val f = case+ @(x, a) of
        | @(0, 0) => 0
        | @(p, q) => p
    val g = case+ @(x, a) of
        | @(0, q) => q
        | @(p, q) => p // beklenen: G05b@MISSED
    val h = case+ (x, a) of
        | (0, q) => q
        | (p, q) => p // beklenen: G05b@seen
in a + b + c + d + e + f + g + h end
