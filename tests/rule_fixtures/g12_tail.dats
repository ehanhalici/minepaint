// check_rules.py --selftest fiksturu (G12 kuyruk konumu). `beklenen: G12` isaretli satir raporlanmali,
// isaretsiz ozyinelemeli cagri raporlanmamali. Kapi bu dizini taramaz (yalniz src/).
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

// kuyruk: then/else dallarinda dogrudan cagri
fun fx_count{n:nat} .<n>. (n: int(n), acc: int): int =
    if n = 0 then acc else fx_count(n - 1, acc + 1)

// kuyruk degil: cagri sonucu toplamaya giriyor
fun fx_sum{n:nat} .<n>. (n: int(n)): int = if n = 0 then 0 else n + fx_sum(n - 1) // beklenen: G12

// kuyruk degil: cagri sonucu baska bir fonksiyonun argumani
fun fx_wrap{n:nat} .<n>. (n: int(n)): int = if n = 0 then 0 else abs(fx_wrap(n - 1)) // beklenen: G12

// kuyruk: let ... in f(x) end ve parantezli grup
fun fx_let{n:nat} .<n>. (n: int(n)): int = let
    val k = n
in
    if k = 0 then 0 else (fx_let(k - 1))
end

// kuyruk: `val r = f(x) prval () = ... in r end` bicimi
fun fx_named{n:nat} .<n>. (n: int(n)): int =
    if n = 0 then
        0
    else let
        val r = fx_named(n - 1)
        prval () = ()
    in
        r
    end

// kuyruk degil: `val r = f(x)` sonrasi baska is var
fun fx_after{n:nat} .<n>. (n: int(n)): int =
    if n = 0 then
        0
    else let
        val r = fx_after(n - 1) // beklenen: G12
    in
        r + 1
    end

// kuyruk: case kollari
fun fx_case{n:nat} .<n>. (n: int(n), b: bool): int =
    case+ b of
    | true => if n = 0 then 0 else fx_case(n - 1, false)
    | false => if n = 0 then 1 else fx_case(n - 1, true)

// and grubu: biri kuyruk, biri degil
fun fx_even{n:nat} .<n,0>. (n: int(n)): bool = if n = 0 then true else fx_odd(n - 1)
and fx_odd{n:nat} .<n,0>. (n: int(n)): bool = if n = 0 then false else ~(fx_even(n - 1)) // beklenen: G12

// kuyruk degil: iki dalli agac ozyinelemesi, ilk cagri ardisik (seq) icinde
fun fx_tree{d:nat} .<d>. (d: int(d)): void =
    if d = 0 then
        ()
    else (fx_tree(d - 1); fx_tree(d - 1)) // beklenen: G12

// ozyinelemesiz: hic rapor yok
fn fx_plain(n: int): int = n + 1
