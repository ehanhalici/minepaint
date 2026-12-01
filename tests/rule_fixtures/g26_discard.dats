// check_rules.py --selftest fiksturu (G26): sonuc atilamaz; gerekce yorumu da kabul edilmez. `beklenen: KURAL`
// isaretli satirlar raporlanmali; tipli tuketim raporlanmaz.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

fn get(): int = 1

fn fx_bare(): void = let
    val _ = get() // beklenen: G26
in
    ()
end

fn fx_justified(): void = let
    (* seen: gerekce artik yetmez *)
    val _ = get() // beklenen: G26
in
    ()
end

fn fx_named(): void = let
    val _r = get() // beklenen: G26
in
    ()
end

fn fx_typed(): void = if get() = 1 then () else ()
