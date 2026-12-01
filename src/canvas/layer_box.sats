// src/canvas/layer_box.sats
// Katman tutamaci: arena indeksi (~1 = yok). Tutamac SOYUT duz tiptir (LayerId(l)); temsili (int(l)) yalniz
// sahibi canvas/layer.dats'ta `assume` ile acilir, baska her yerde tamsayi islemi ve baska turdeki tutamacla
// (CanvasId, BrushId, MappingId) karistirma tip hatasidir. C ABI'si int'tir (abst@ype ... = int). Gecerlilik
// statik indeks (>= -1) ve CAP kanitlariyla korunur. Tile tutamaci (TileIx) ve tile koordinati (TileCoord)
// canvas/layer_view.sats'tadir.
abst@ype LayerId(l:int) = int

typedef MpLayer = [l:int | l >= ~1] LayerId(l)

// "Yok" tutamaci ve onun sinamasi (sahip disinda tutamacin isareti okunamaz).
fun layer_none(): LayerId(~1) = "ext#layer_none"
fun layer_is_some(l: MpLayer): bool = "ext#layer_is_some"
