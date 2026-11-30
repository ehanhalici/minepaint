#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "brushes/brush_group.sats"
staload "draw_engine/brush_load.sats"
staload "brushes/catalog.sats"
staload "brushes/brush_sets.sats"
#include "sys/airlock.hats"
#include "sys/arena.hats"

// --- Sınır Dönüşümleri (brush_group.sats) ---
val g_group_tab = arrayref_make_arrpsz($arrpsz{BrushGroup}(
    GroupDieterle(),
    GroupClassic(),
    GroupDeevad(),
    GroupFavorites(),
    GroupRamon(),
    GroupExperimental(),
    GroupTanda(),
    GroupKaerhon()
))

implement brush_group_try(g) = let
    val @(ok, k) = ix_try(g, 8)
in
    @(ok, g_group_tab[k])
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
fn group_apply_item(grp: BrushGroup, b: int, i: int): void =
    case+ grp of
    | GroupDieterle() => dieterle_apply(b, i)
    | GroupClassic() => classic_apply(b, i)
    | GroupDeevad() => deevad_apply(b, i)
    | GroupFavorites() => favorites_apply(b, i)
    | GroupRamon() => ramon_apply(b, i)
    | GroupExperimental() => experimental_apply(b, i)
    | GroupTanda() => tanda_apply(b, i)
    | GroupKaerhon() => kaerhon_apply(b, i)

// --- Dışa Açılan API (SLAP Orkestrasyon, SRP) ---
implement brush_group_count() = 8

implement brush_group_name(g) = group_get_name(g)

implement brush_count(g) = group_get_count(g)

implement brush_name(g, i) = group_get_brush_name(g, i)

implement catalog_apply_brush(b, g, i) = let
    val () = draw_engine_brush_prepare_load(b)
in
    group_apply_item(g, b, i)
end
