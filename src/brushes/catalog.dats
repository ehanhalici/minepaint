#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "brushes/brush_group.sats"
staload "sys/capability.sats"
staload "draw_engine/brush_view.sats"
staload "draw_engine/brush_load.sats"
staload "brushes/catalog.sats"
staload "brushes/brush_sets.sats"
#include "sys/airlock.hats"
#include "sys/arena.hats"

// --- Sınır Dönüşümleri (brush_group.sats) ---
// Ters tablo (indeks -> varyant) dosya duzeyinde degil yigin dizisidir: tahsis yok (G25), her cagrida kurulur.
fn group_tab_at(k: Ix(8)): BrushGroup = let
    var tab = @[@{v = BrushGroup}][8](
        @{v = GroupDieterle()},
        @{v = GroupClassic()},
        @{v = GroupDeevad()},
        @{v = GroupFavorites()},
        @{v = GroupRamon()},
        @{v = GroupExperimental()},
        @{v = GroupTanda()},
        @{v = GroupKaerhon()}
    )
    val e = tab[k]
in
    e.v
end

implement brush_group_try(g) = let
    val @(ok, k) = ix_try(g, 8)
in
    @(ok, group_tab_at(k))
end

implement brush_group_to_int(grp) =
    case+ grp of
    | GroupDieterle() => 0
    | GroupClassic() => 1
    | GroupDeevad() => 2
    | GroupFavorites() => 3
    | GroupRamon() => 4
    | GroupExperimental() => 5
    | GroupTanda() => 6
    | GroupKaerhon() => 7

// Tüketici Örüntü Eşleme: Grup Adı
fn group_get_name(grp: BrushGroup): string =
    case+ grp of
    | GroupDieterle() => "Dieterle"
    | GroupClassic() => "Classic"
    | GroupDeevad() => "Deevad"
    | GroupFavorites() => "Favorites"
    | GroupRamon() => "Ramon"
    | GroupExperimental() => "Experimental"
    | GroupTanda() => "Tanda"
    | GroupKaerhon() => "Kaerhon"

// Tüketici Örüntü Eşleme: Fırça Sayısı
fn group_get_count(grp: BrushGroup): [n:nat] int(n) =
    case+ grp of
    | GroupDieterle() => dieterle_brush_count()
    | GroupClassic() => classic_brush_count()
    | GroupDeevad() => deevad_brush_count()
    | GroupFavorites() => favorites_brush_count()
    | GroupRamon() => ramon_brush_count()
    | GroupExperimental() => experimental_brush_count()
    | GroupTanda() => tanda_brush_count()
    | GroupKaerhon() => kaerhon_brush_count()

// Tüketici Örüntü Eşleme: Fırça İsmi
fn group_get_brush_name(grp: BrushGroup, i: int): string =
    case+ grp of
    | GroupDieterle() => dieterle_brush_name(i)
    | GroupClassic() => classic_brush_name(i)
    | GroupDeevad() => deevad_brush_name(i)
    | GroupFavorites() => favorites_brush_name(i)
    | GroupRamon() => ramon_brush_name(i)
    | GroupExperimental() => experimental_brush_name(i)
    | GroupTanda() => tanda_brush_name(i)
    | GroupKaerhon() => kaerhon_brush_name(i)

// Tüketici Örüntü Eşleme: Fırça Uygulama
fn group_apply_item{b:nat | b < BRUSH_CAP}(pf: !BRUSH_LIVE(b) | grp: BrushGroup, b: BrushId(b), i: int, ba: !BrushArena): void =
    case+ grp of
    | GroupDieterle() => dieterle_apply(pf | b, i, ba)
    | GroupClassic() => classic_apply(pf | b, i, ba)
    | GroupDeevad() => deevad_apply(pf | b, i, ba)
    | GroupFavorites() => favorites_apply(pf | b, i, ba)
    | GroupRamon() => ramon_apply(pf | b, i, ba)
    | GroupExperimental() => experimental_apply(pf | b, i, ba)
    | GroupTanda() => tanda_apply(pf | b, i, ba)
    | GroupKaerhon() => kaerhon_apply(pf | b, i, ba)

// --- Dışa Açılan API (SLAP Orkestrasyon, SRP) ---
implement brush_group_count() = 8

implement brush_group_name(g) = group_get_name(g)

implement brush_count(g) = group_get_count(g)

implement brush_name(g, i) = group_get_brush_name(g, i)

// Yukleme: claim -> prepare_load -> set tablosu -> stash. Kanit yoksa (olu/odunc tutamac) ret tipli doner.
implement catalog_apply_brush(raw, g, i, ba) = let
    val (pf | ok, b) = minepaint_brush_claim(raw, ba)
in
    if ok then let
        prval Some_v(live) = pf
        val () = draw_engine_brush_prepare_load(live | b, ba)
        val () = group_apply_item(live | g, b, i, ba)
        (* seen: stash odunc alinan tutamacin aynisini dondurur; cagiran raw'i zaten tutuyor *)
        val _ = minepaint_brush_stash(live | b, ba)
    in
        true
    end else let
        prval None_v() = pf
    in
        false
    end
end
