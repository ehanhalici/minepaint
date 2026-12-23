// src/gfx_cpu/patch_kern_pure.sats
// SAF (`:<!wrt>`): geri al yamalari. Yama yuvasi s, s / 256. parcanin s mod 256 = k. yamasidir: [4096 k, 4096 k + 4096); blok tile'da kosesi
// (px, py) olan 64 x 64 pikseldir. Iki dizinin sinirlari tiptedir.
staload "canvas/history_pure.sats"
staload "gfx_cpu/px.sats"

// Parca k istenebilir mi (px.sats UNDO_LIMIT) ve gelince eldeki parca sayisi.
fun chunk_allowed(k: natLt(UNDO_CHUNKS)):<> bool
fun chunk_next(k: natLt(UNDO_CHUNKS)):<> ChunkCount
// Yamanin parcasi: undo argumani o parcadir (scene_pure.dats).
fun patch_chunk(p: PatchInfo):<> natLt(UNDO_CHUNKS)
// Blogun once-goruntusu yuvaya kopyalanir.
fun patch_save(px: !TilePx1024, undo: !TilePx1024, p: PatchInfo):<!wrt> void
// Blok ile yuva yer degistirir; iki kez uygulamak ozdesliktir (tests/proofs/kern_gfx_cpu.c).
fun patch_swap(px: !TilePx1024, undo: !TilePx1024, p: PatchInfo):<!wrt> void
