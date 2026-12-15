#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "ui/slider_id.sats"
#include "sys/airlock.hats"
#include "sys/arena.hats"

// Ters tablo (indeks -> varyant) dosya duzeyinde degil yigin dizisidir: tahsis yok (G25), her cagrida kurulur.
fn slider_tab_at(k: Ix(8)):<> SliderId = let
    var tab = @[@{v = SliderId}][8] (
        @{v = SliderSize()},
        @{v = SliderOpaque()},
        @{v = SliderSharp()},
        @{v = SliderGrain()},
        @{v = SliderPigment()},
        @{v = SliderSmooth()},
        @{v = SliderPressure()},
        @{v = SliderTwist()}
    )
    val e = tab[k]
in
    e.v
end

implement slider_id_try(i) = let
    val @(ok, k) = ix_try(i, 8)
in
    @(ok, slider_tab_at(k))
end

implement slider_id_at{k}(k) = slider_tab_at(k)

implement slider_row_id{r}(r) = if r < 4 then slider_tab_at(r) else slider_tab_at(r + 1)

implement slider_id_to_int(s) =
    case+ s of
    | SliderSize() => 0
    | SliderOpaque() => 1
    | SliderSharp() => 2
    | SliderGrain() => 3
    | SliderPigment() => 4
    | SliderSmooth() => 5
    | SliderPressure() => 6
    | SliderTwist() => 7
