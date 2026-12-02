#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "brushes/brush_group.sats"
staload "draw_engine/brush_view.sats"
staload "brushes/catalog.sats"
staload "brushes/brush_sets.sats"
#include "sys/airlock.hats"
#include "sys/arena.hats"

// --- Sınır Dönüşümleri (brush_group.sats) ---
// Ters tablo (indeks -> varyant) dosya duzeyinde degil yigin dizisidir: tahsis yok (G25), her cagrida kurulur.
implement brush_group_at(k) = let
    var tab = @[@{v = BrushGroup}][8] (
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
    @(ok, brush_group_at(k))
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

// Tüketici Örüntü Eşleme: Fırça Sayısı. Her kolun sayisi (X_N) grubun statik indeksine esittir (cozucu kanitlar).
fn group_get_count{n:int}(grp: BrushGroupN(n)):<> int(n) =
    case+ grp of
    | GroupDieterle() => dieterle_brush_count()
    | GroupClassic() => classic_brush_count()
    | GroupDeevad() => deevad_brush_count()
    | GroupFavorites() => favorites_brush_count()
    | GroupRamon() => ramon_brush_count()
    | GroupExperimental() => experimental_brush_count()
    | GroupTanda() => tanda_brush_count()
    | GroupKaerhon() => kaerhon_brush_count()

// Tüketici Örüntü Eşleme: Fırça İsmi. Indeks tipte i < n: denetim ve ret yolu yoktur. favorites bos settir (n = 0):
// kolunda i < 0 ve i >= 0 birlikte saglanamaz, kol hic calismaz; tip yine de bir ifade ister ve natLt(0) her setin
// indeks tipinin alt kumesidir (dieterle_brush_name'e verilebilir; varsayilan deger uydurulmaz).
fn group_brush_name{n:int}(grp: BrushGroupN(n), i: natLt(n)):<> string =
    case+ grp of
    | GroupDieterle() => dieterle_brush_name(i)
    | GroupClassic() => classic_brush_name(i)
    | GroupDeevad() => deevad_brush_name(i)
    | GroupFavorites() => dieterle_brush_name(i)
    | GroupRamon() => ramon_brush_name(i)
    | GroupExperimental() => experimental_brush_name(i)
    | GroupTanda() => tanda_brush_name(i)
    | GroupKaerhon() => kaerhon_brush_name(i)

// Tüketici Örüntü Eşleme: Fırça Uygulama. Indeks tipte i < n: toplam, ret yolu yok (favorites kolu calismaz: i < 0).
fn group_apply_item{b,nb:nat | b < nb}{n:int}(
    grp: BrushGroupN(n),
    b: BrushId(b),
    i: natLt(n),
    ba: !BrushArena(nb)
):<!wrt> void =
    case+ grp of
    | GroupDieterle() => dieterle_apply(b, i, ba)
    | GroupClassic() => classic_apply(b, i, ba)
    | GroupDeevad() => deevad_apply(b, i, ba)
    | GroupFavorites() => ()
    | GroupRamon() => ramon_apply(b, i, ba)
    | GroupExperimental() => experimental_apply(b, i, ba)
    | GroupTanda() => tanda_apply(b, i, ba)
    | GroupKaerhon() => kaerhon_apply(b, i, ba)

// --- Dışa Açılan API (SLAP Orkestrasyon, SRP) ---
implement brush_count(g) = group_get_count(g)

implement brush_name(g, i) = group_brush_name(g, i)

// Yukleme: set tablosu (prepare_load dahil). Tutamac tipte yasayan firca, indeks tipte grubun icinde: claim/stash,
// ayristirma ve ret yolu yoktur.
implement catalog_apply_brush(b, g, i, ba) = group_apply_item(g, b, i, ba)
