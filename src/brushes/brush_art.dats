#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

staload "brushes/brush_group.sats"
staload "brushes/brush_sets.sats"
staload "brushes/brush_art.sats"
staload "brushes/catalog.sats"
#include "sys/airlock.hats"

// Grup dagitimi (catalog.dats ile ayni desen). favorites bos settir (n = 0): kol hic calismaz.
implement art_count(g, i) =
    case+ g of
    | GroupDieterle() => dieterle_art_count(i)
    | GroupClassic() => classic_art_count(i)
    | GroupDeevad() => deevad_art_count(i)
    | GroupRamon() => ramon_art_count(i)
    | GroupExperimental() => experimental_art_count(i)
    | GroupTanda() => tanda_art_count(i)
    | GroupKaerhon() => kaerhon_art_count(i)
    | GroupFavorites() => 0

implement art_rect(g, i, k) =
    case+ g of
    | GroupDieterle() => dieterle_art_rect(i, k)
    | GroupClassic() => classic_art_rect(i, k)
    | GroupDeevad() => deevad_art_rect(i, k)
    | GroupRamon() => ramon_art_rect(i, k)
    | GroupExperimental() => experimental_art_rect(i, k)
    | GroupTanda() => tanda_art_rect(i, k)
    | GroupKaerhon() => kaerhon_art_rect(i, k)
    | GroupFavorites() => 0

implement art_bg(g, i) =
    case+ g of
    | GroupDieterle() => dieterle_art_bg(i)
    | GroupClassic() => classic_art_bg(i)
    | GroupDeevad() => deevad_art_bg(i)
    | GroupRamon() => ramon_art_bg(i)
    | GroupExperimental() => experimental_art_bg(i)
    | GroupTanda() => tanda_art_bg(i)
    | GroupKaerhon() => kaerhon_art_bg(i)
    | GroupFavorites() => 0

implement art_color(g, i, c) =
    case+ g of
    | GroupDieterle() => dieterle_art_color(i, c)
    | GroupClassic() => classic_art_color(i, c)
    | GroupDeevad() => deevad_art_color(i, c)
    | GroupRamon() => ramon_art_color(i, c)
    | GroupExperimental() => experimental_art_color(i, c)
    | GroupTanda() => tanda_art_color(i, c)
    | GroupKaerhon() => kaerhon_art_color(i, c)
    | GroupFavorites() => 0

implement art_count_at{n}(g, i) = let
    val n = brush_count(g)
    val j = airlock_int(i)
in
    if (j >= 0) * (j < n) then art_count(g, j) else 0
end

implement art_rect_at{n}(g, i, k) = let
    val n = brush_count(g)
    val j = airlock_int(i)
    val q = airlock_int(k)
in
    if (j >= 0) * (j < n) * (q >= 0) * (q < ART_MAX) then art_rect(g, j, q) else 0
end

implement art_bg_at{n}(g, i) = let
    val n = brush_count(g)
    val j = airlock_int(i)
in
    if (j >= 0) * (j < n) then art_bg(g, j) else 0
end

implement art_color_at{n}(g, i, c) = let
    val n = brush_count(g)
    val j = airlock_int(i)
    val q = airlock_int(c)
in
    if (j >= 0) * (j < n) * (q >= 0) * (q < ART_COLORS) then art_color(g, j, q) else 0
end
