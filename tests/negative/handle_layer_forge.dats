// G23/G27: katman islemleri yalniz canvas tutamaciyla cagrilir (canvas/layer_view.sats): ham bir tamsayi katman yuvasi
// yerine gecmez, yani katman tutamaci tamsayidan uydurulamaz (canvas tutamaci yalniz canvas_create'ten gelir; ayri
// katman tutamac turu ve onun assume'u kaldirildi).
// modul: canvas
// beklenen: The needed term is: S2Eapp\(S2Ecst\(CanvasId\)
staload "canvas/layer_box.sats"
staload "canvas/layer_view.sats"

fn forge(la: !LayerArena): bool = let
    val @(found, _) = layer_find_tile(0, 0, 0, la)
in
    found
end
