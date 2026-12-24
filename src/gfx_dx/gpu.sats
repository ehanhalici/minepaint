// src/gfx_dx/gpu.sats
// Aygitin nesneleri: kurma ve birakma (yuz: gfx_dx/gfx_state.sats). Kurucu grubu hepsini dener ve hangisinin olustugunu
// tipte (0/1) doner; ayni birakma islevi yarida kalan kurulumu da calisan aygiti da birakir. Aygitin bagli nesne sayisi
// (dev_v'nin ikinci indeksi) iki yonde de tam tutar.
staload "sys/capability.sats"
staload "sys/mem_io.sats"
staload "gfx_dx/d3d.sats"
staload "gfx_dx/fate_pure.sats"
staload "gfx_dx/tiles.sats"
staload "gfx_state.sats"

// Cikis yerinin adresi. Kimlik islevidir: uretilen C'de adres `void*` olur ve COM kurucularinin `T**` parametresine
// donusumsuz gecer (patsopt yerel yerin adresini `void**` yazar).
fun place{p:addr}(p: ptr(p)):<> ptr(p)
// Donus sayisi (kalan basvuru) kullanilmaz.
fun released(n: uint):<> void
fun slot_free{d:addr}{k:dxkind}{n:int}{b:nat | b <= 1}(
    pd: !dev_v(d, n) >> dev_v(d, n - b) | x: Slot(d, k, b)
):<!wrt> void

// --- Pencere boyundaki nesneler ---
// last: son HRESULT (aygitin gitmesi oradan anlasilir).
fun back_make{d,s:agz}{n,e:int}{w,h:int}(
    io: !WIN_IO(e), pd: !dev_v(d, n) >> dev_v(d, n + b), ps: !chain_v(s, d, 0, w, h) >> chain_v(s, d, a + b, w, h) |
    d: ptr(d), s: ptr(s), last: &int >> _
):<!exn,!ref,!wrt> #[a,b:nat | a <= 1; b <= 1] BackAt2(d, s, w, h, a, b)
fun back_free{d,s:addr}{n:int}{w,h:int}{a,b:nat | a <= 1; b <= 1}(
    pd: !dev_v(d, n) >> dev_v(d, n - b), ps: !chain_v(s, d, a + b, w, h) >> chain_v(s, d, 0, w, h) |
    y: BackAt2(d, s, w, h, a, b)
):<!wrt> void
fun dock_make{d:agz}{n,e:int}{w,h:pos | w <= SIDE_MAX; h <= SIDE_MAX}(
    io: !WIN_IO(e), pd: !dev_v(d, n) >> dev_v(d, n + a + b) |
    d: ptr(d), w: int(w), h: int(h), last: &int >> _
):<!exn,!ref,!wrt> #[a,b:nat | a <= 1; b <= 1] DockAt(d, w, h, a, b)
fun dock_free{d:addr}{n:int}{w,h:int}{a,b:nat | a <= 1; b <= 1}(
    pd: !dev_v(d, n) >> dev_v(d, n - a - b) | y: DockAt(d, w, h, a, b)
):<!wrt> void

// --- Tile ---
// Uc nesne de kurulduysa yer dolar; degilse kurulanlar birakilir (aygitin sayisi degismez).
fun tile_make{d:agz}{n:int}(
    mio: !MEM_IO, gio: !DX_IO, pd: !dev_v(d, n) >> dev_v(d, m) |
    d: ptr(d), y: &TileGpu(d)? >> opt(TileGpu(d), ok), last: &int >> _
):<!exn,!ref,!wrt> #[ok:bool;m:int | (ok && m == n + 3) || (~ok && m == n)] bool(ok)

// --- Aygitin tamami ---
// Yuzeyin acilisi (surf_dx_win32): aygit, baglam ve 1 x 1 zincirden calisan bir durum kurulur. Basarisizsa her sey (aygit
// dahil) birakilmistir ve neden doner.
datavtype Built =
    | BuiltOk of (GpuSlot)
    | BuiltNot of (DxFault)
fun gpu_build{d,c,s:agz}(
    cio: !WIN_IO(0), pd: dev_v(d, 2), pc: ctx_v(c, d, 0, 0), ps: chain_v(s, d, 0, 1, 1) | d: ptr(d), c: ptr(c), s: ptr(s)
):<!exn,!ref,!wrt> Built = "ext#dx_gpu_build"
fun gpu_free(g: GpuSlot):<!wrt> void
