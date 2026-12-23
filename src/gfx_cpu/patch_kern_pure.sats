// src/gfx_cpu/patch_kern_pure.sats
// SAF (`:<!wrt>`): geri al yamalari. Yama yuvasi s havuzda [4096 s, 4096 s + 4096) pikselleridir; blok tile'da kosesi
// (px, py) olan 64 x 64 pikseldir. Iki dizinin sinirlari tiptedir.
staload "canvas/history_pure.sats"
staload "gfx_cpu/px.sats"

// Blogun once-goruntusu yuvaya kopyalanir.
fun patch_save(px: !TilePx1024, undo: !arrayptr(TilePixel, UNDO_N), p: PatchInfo):<!wrt> void
// Blok ile yuva yer degistirir; iki kez uygulamak ozdesliktir (tests/proofs/kern_gfx_cpu.c).
fun patch_swap(px: !TilePx1024, undo: !arrayptr(TilePixel, UNDO_N), p: PatchInfo):<!wrt> void
