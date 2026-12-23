// src/gfx_cpu/patch_kern_pure.sats
// SAF (`:<!wrt>`): geri al yamalari. Yama yuvasi s, s / 256. parcanin s mod 256 = k. yamasidir: [4096 k, 4096 k + 4096); blok tile'da kosesi
// (px, py) olan 64 x 64 pikseldir. Iki dizinin sinirlari tiptedir.
staload "canvas/layer_box.sats"
staload "canvas/history_pure.sats"
staload "gfx_cpu/px.sats"

// Havuz n parca olabilir mi (px.sats UNDO_LIMIT).
fun chunk_allowed(n: natLte(UNDO_CHUNKS)):<> bool
// Yamanin parcasi: havuzun j parcasindan biridir (tipte); undo argumani odur (scene_pure.dats).
fun patch_chunk{j:nat | j <= UNDO_CHUNKS}(p: PatchIn(j)):<> natLt(j)
// Blogun once-goruntusu yuvaya kopyalanir.
fun patch_save{j:nat | j <= UNDO_CHUNKS}(px: !TilePx1024, undo: !TilePx1024, p: PatchIn(j)):<!wrt> void
// Blok ile yuva yer degistirir; iki kez uygulamak ozdesliktir (tests/proofs/kern_gfx_cpu.c).
fun patch_swap{j:nat | j <= UNDO_CHUNKS}(px: !TilePx1024, undo: !TilePx1024, p: PatchIn(j)):<!wrt> void
