// src/gfx_cpu/dab_kern_pure.sats
// SAF (`:<!wrt>`: yalniz odunc tile dizisine yazar): dab cekirdegi. Sekil GL yelpazesiyle aynidir (canvas/dab_pure.sats:
// 16 kenarli cokgen, merkezden kenara dogrusal renk). Piksel merkezi dab uzayina alinir (oteleme, ters donme, ters
// olcek), simetriyle ilk sekizde bire katlanir ve
//   d = max(hi + lo tan(pi/16), (hi cos(3pi/16) + lo sin(3pi/16)) / cos(pi/16)),   hi = max(|u|, |v|), lo = min(|u|, |v|)
// yaricap 1 iken cokgenin olcegidir: d <= 1 icerisi, d = 1 kenar, d yelpazenin renk agirligi (merkez 0, kenar 1).
staload "canvas/layer_box.sats"
staload "canvas/dab_pure.sats"
staload "canvas/history_pure.sats"
staload "gfx_cpu/px.sats"

// Dab'i tile'a basar. Yazilan pikseller TIPTE br'nin bloklari icindedir (geri al gecmisine kaydedilen bloklar);
// br.any = false ise hicbir sey yazilmaz.
fun dab_tile(px: !TilePx1024, tx: TileCoord, ty: TileCoord, cmd: DabCmd, br: BlockRange):<!wrt> void
