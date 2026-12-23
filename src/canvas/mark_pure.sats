// src/canvas/mark_pure.sats
// SAF (`:<!wrt>`): acik vurusun aldigi bloklarin isaretleri. Geri al parcasi (CHUNK_PATCHES yama yuvasi) basina bir sayfa;
// her yuvanin payi MARK_ROWS satirdir: satir by'nin bit bx'i tile'in (bx, by) blogudur (canvas/history_pure.sats home).
// Sayfa sayisi TIPTEDIR: Marks(k) tam k sayfa tutar ve yalniz [0, CHUNK_PATCHES * k) yuvalari sorulabilir, yani sayfasi
// olmayan yuvaya erisim derlenmez (tests/negative/mark_no_page.dats). Bellek isteyen kabuk dab_surface.dats'tir; burada
// tahsis yoktur (mark_new haric).
staload "canvas/layer_box.sats"

#define MARK_N 4096
typedef BlockIx = natLt(BLOCKS_PER_SIDE)

// Bir sayfa: 256 yuva x 16 satir (16 KB).
vtypedef MarkPage = [l:agz] arrayptr(uint, l, MARK_N)

datavtype Marks(int) =
    | {l:addr}{k:nat | k <= UNDO_CHUNKS} MARKS(k) of (
        array_v(MarkPage, l, k), array_v(MarkPage?, l + k * sizeof(MarkPage), UNDO_CHUNKS - k), mfree_gc_v(l) |
        ptr(l), int(k)
    )

// Istenen sayfa geldi mi: true ise MarkPage'dir (tipte).
fun page_here{l:addr}{m:int}(p: !arrayptr(uint, l, m)):<> bool(l > null)

// Ilk sayfa acilista kurulur.
fun mark_new():<!wrt> Marks(1) = "ext#mark_new"
fun mark_free{k:nat | k <= UNDO_CHUNKS}(m: Marks(k)):<!wrt> void
fun mark_push{k:nat | k < UNDO_CHUNKS}(m: !Marks(k) >> Marks(k + 1), p: MarkPage):<!wrt> void

// Yuvanin butun isaretleri silinir / blok isaretlenir / blok isaretli mi.
fun mark_clear{k:nat | k <= UNDO_CHUNKS}{s:nat | s < CHUNK_PATCHES * k}(m: !Marks(k), s: int(s)):<!wrt> void
fun mark_add{k:nat | k <= UNDO_CHUNKS}{s:nat | s < CHUNK_PATCHES * k}(m: !Marks(k), s: int(s), bx: BlockIx, by: BlockIx):<!wrt> void
fun mark_has{k:nat | k <= UNDO_CHUNKS}{s:nat | s < CHUNK_PATCHES * k}(m: !Marks(k), s: int(s), bx: BlockIx, by: BlockIx):<> bool

// Bir satir (tests/proofs k.mark_row: ekleme yalniz kendi bitini degistirir).
fun row_has(w: uint, bx: BlockIx):<> bool = "ext#mark_row_has"
fun row_add(w: uint, bx: BlockIx):<> uint = "ext#mark_row_add"
