// src/canvas/layer_box.sats
// Katman tutamaci: arena indeksi, dogrudan dogrulanmis tamsayidir (-1 = yok). Soyut tip ve tamsayi<->tutamac C
// donusumu yoktur; gecerlilik statik indeks (>= -1) ve CAP kanitlariyla korunur. Tile tutamaci (TileIx) ve tile
// koordinati (TileCoord) canvas/layer_view.sats'tadir.
typedef MpLayer = [l:int | l >= ~1] int(l)
