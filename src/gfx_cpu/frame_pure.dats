// src/gfx_cpu/frame_pure.dats
// SAF: pencere goruntusunun dikdortgenleri ve tuval birlestiricisi (frame_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
#include "sys/airlock.hats"
#include "gfx_cpu/row_pure.hats"
staload "sys/nzfloat.sats"
staload "win/image_box.sats"
staload "canvas/tile_pure.sats"
staload "canvas/history_pure.sats"
staload "gfx/draw_cmd.sats"
staload "gfx_cpu/frame_pure.sats"

// --- Dikdortgenler ---
implement edge_px(x) = float_trunc_sat(x + 0.5f, IMAGE_SIDE)

implement px_of_int(i) =
    (* clamp: goruntu disinda kalan pikseller cizilmez *)
    bounded_clamp(airlock_int(i), 0, IMAGE_SIDE)

implement clip_of(x0, x1, y0, y1) = let
    val xe = bounded_max(x0, x1)
    val ye = bounded_max(y0, y1)
in
    @{x0 = x0, x1 = xe, y0 = y0, y1 = ye}
end

implement clip_none() = @{x0 = 0, x1 = 0, y0 = 0, y1 = 0}

implement clip_is_none(c) = (c.x0 >= c.x1) + (c.y0 >= c.y1)

implement edges_span(x0, x1, y0, y1) = (x0 < x1) * (y0 < y1)

implement clip_meet(a, b) =
    clip_of(bounded_max(a.x0, b.x0), bounded_min(a.x1, b.x1), bounded_max(a.y0, b.y0), bounded_min(a.y1, b.y1))

implement clip_join(a, b) =
    if clip_is_none(a) then
        b
    else if clip_is_none(b) then
        a
    else
        clip_of(bounded_min(a.x0, b.x0), bounded_max(a.x1, b.x1), bounded_min(a.y0, b.y0), bounded_max(a.y1, b.y1))

implement clip_within(a, b) =
    clip_is_none(a) + (b.x0 <= a.x0) * (a.x1 <= b.x1) * (b.y0 <= a.y0) * (a.y1 <= b.y1)

implement clip_in(c, d) = let
    val @(_ | w, h) = d
    val x1 = bounded_min(c.x1, w)
    val y1 = bounded_min(c.y1, h)
    val x0 = bounded_min(c.x0, x1)
    val y0 = bounded_min(c.y0, y1)
in
    @{x0 = x0, x1 = x1, y0 = y0, y1 = y1}
end

// --- Pikseller ---
fn channel_byte(x: float):<> natLte(255) = float_trunc_sat(x * 255.0f + 0.5f, 255)

implement xpixel_of(r, g, b) = let
    val rb = channel_byte(r)
    val gb = channel_byte(g)
    val bb = channel_byte(b)
in
    @{xb = uchar_of_byte(bb), xg = uchar_of_byte(gb), xr = uchar_of_byte(rb), xx = uchar_of_byte(0)}
end

fun fill_row{m:nat | m <= IMAGE_N}{b,n:nat | b + n <= m}{i:nat | i <= n} .<n-i>. (
    fr: !ImagePx(m),
    b: int(b),
    n: int(n),
    i: int(i),
    p: WinPixel
):<!wrt> void =
    if i < n then let
        val () = arrayptr_set_at(fr, b + i, p)
    in
        fill_row(fr, b, n, i + 1, p)
    end else
        ()

fun fill_rows{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}{x0,x1:nat | x0 <= x1; x1 <= w}{y1:nat | y1 <= h}{y:nat | y <= y1} .<y1-y>. (
    fr: !ImagePx(n),
    d: ImageDim(w, h, n),
    x0: int(x0),
    x1: int(x1),
    y: int(y),
    y1: int(y1),
    p: WinPixel
):<!wrt> void =
    if y < y1 then let
        val () = fill_row(fr, row_at(d, y) + x0, x1 - x0, 0, p)
    in
        fill_rows(fr, d, x0, x1, y + 1, y1, p)
    end else
        ()

implement rect_fill(fr, d, c, p) = let
    val k = clip_in(c, d)
in
    fill_rows(fr, d, k.x0, k.x1, k.y0, k.y1, p)
end

// Kaynak ve hedef satir baslari ayri tutulur: iki goruntunun genisligi farkli olabilir (surf_pure.dats image_carry).
fun copy_row{m,k:nat | m <= IMAGE_N; k <= IMAGE_N}{b,a,n:nat | b + n <= m; a + n <= k}{i:nat | i <= n} .<n-i>. (
    dst: !ImagePx(m),
    src: !ImagePx(k),
    b: int(b),
    a: int(a),
    n: int(n),
    i: int(i)
):<!wrt> void =
    if i < n then let
        val p = arrayptr_get_at(src, a + i)
        val () = arrayptr_set_at(dst, b + i, p)
    in
        copy_row(dst, src, b, a, n, i + 1)
    end else
        ()

// Iki goruntunun satirlari ayri ilerler (genislikleri farkli olabilir); dikdortgen ikisinin de icindedir.
fun carry_rows{l:addr}{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}{v,g,m:nat | m <= IMAGE_N}{x0,x1:nat | x0 <= x1; x1 <= w; x1 <= v}{y1:nat |
    y1 <= h;
    y1 <= g
}{y:nat | y <= y1} .<y1-y>. (
    dst: !arrayptr(WinPixel, l, n),
    d: ImageDim(w, h, n),
    src: !ImagePx(m),
    e: ImageDim(v, g, m),
    x0: int(x0),
    x1: int(x1),
    y: int(y),
    y1: int(y1)
):<!wrt> void =
    if y < y1 then let
        val () = copy_row(dst, src, row_at(d, y) + x0, row_at(e, y) + x0, x1 - x0, 0)
    in
        carry_rows(dst, d, src, e, x0, x1, y + 1, y1)
    end else
        ()

implement image_carry(dst, d, src, e, k) = let
    val a = clip_in(k, d)
    val @(_ | v, g) = e
    val x1 = bounded_min(a.x1, v)
    val y1 = bounded_min(a.y1, g)
in
    carry_rows(dst, d, src, e, bounded_min(a.x0, x1), x1, bounded_min(a.y0, y1), y1)
end

implement rect_copy(dst, src, d, c) = image_carry(dst, d, src, d, c)

// --- Tuval geometrisi ---
implement view_clip(v) =
    clip_of(px_of_int(v.vx), px_of_int(v.vx + v.w), 0, px_of_int(v.h))

fn screen_x(v: CanvasView, x: float):<> float = int2float_exact(v.vx) + (v.cam_x + nzf_val(v.zoom) * x)

fn screen_y(v: CanvasView, y: float):<> float = v.cam_y + nzf_val(v.zoom) * y

fn map_of(xs: float, ys: float, zoom: PosF):<> TileMap = @{xs = xs, ys = ys, inv = nzf_div(1.0f, zoom), zoom = nzf_val(zoom)}

implement tile_map(v, x0, y0) = map_of(screen_x(v, x0), screen_y(v, y0), v.zoom)

implement tile_clip(v, q) =
    clip_meet(
        view_clip(v),
        clip_of(
            edge_px(screen_x(v, q.x0)), edge_px(screen_x(v, q.x1)), edge_px(screen_y(v, q.y0)), edge_px(screen_y(v, q.y1))
        )
    )

implement blocks_none() = @{any = false, bx0 = 0, bx1 = 0, by0 = 0, by1 = 0}

implement blocks_join(a, b) =
    if not(a.any) then
        b
    else if not(b.any) then
        a
    else
        @{
            any = true,
            bx0 = bounded_min(a.bx0, b.bx0),
            bx1 = bounded_max(a.bx1, b.bx1),
            by0 = bounded_min(a.by0, b.by0),
            by1 = bounded_max(a.by1, b.by1)
        }

// Teksel t'yi okuyan piksellerin ornek konumu (t - 1/2, t + 3/2) icindedir: bir teksel pay; ek iki ekran pikseli float
// yuvarlamasi icindir. Tile'in kenar blogunda sinir yoktur: tile disina dusen ornek kenar tekseline kirpilir
// (sample_q8), yani o yandaki HER piksel kenar teksellerini okur; cagiran tile_clip ile keser. Blok satirlari FBO'dadir
// (y yukari): ust kenar 1024 - 64 (by1 + 1). Kapsama her piksel icin iki adimda ispatlidir: edge_before / edge_after
// (tests/proofs/kern_gfx_cpu.c p_dirty_*) ve o payda okunan tekseller (tests/gfx_cpu/exact_main.c dirty).
fn before_at(m0: float, w: float):<> float = m0 + w - 2.0f

fn after_at(m0: float, w: float):<> float = m0 + w + 2.0f

fn edge_before(m0: float, w: float):<> EdgePx = edge_px(before_at(m0, w))

fn edge_after(m0: float, w: float):<> EdgePx = edge_px(after_at(m0, w))

implement dirty_clip(m, br) =
    if br.any then let
        val u0 = int2float_exact(br.bx0 * 64 - 1)
        val u1 = int2float_exact(br.bx1 * 64 + 65)
        val w0 = int2float_exact(959 - br.by1 * 64)
        val w1 = int2float_exact(1025 - br.by0 * 64)
    in
        clip_of(
            if br.bx0 = 0 then 0 else edge_before(m.xs, m.zoom * u0),
            if br.bx1 = 15 then IMAGE_SIDE else edge_after(m.xs, m.zoom * u1),
            if br.by1 = 15 then 0 else edge_before(m.ys, m.zoom * w0),
            if br.by0 = 0 then IMAGE_SIDE else edge_after(m.ys, m.zoom * w1)
        )
    end else
        clip_none()

// --- Cift dogrusal ornekleme ---
// Kanal toplami: H = 255 (tile pikseli) ya da 65280 (yatay ara deger); r, g, b <= a <= H.
typedef MidI(a:int, r:int, g:int, b:int) = @{ma = int(a), mr = int(r), mg = int(g), mb = int(b)}
typedef Mid(H:int) = [a,r,g,b:nat | a <= H; r <= a; g <= a; b <= a] MidI(a, r, g, b)

fn{} mid_of{a,r,g,b:nat | a <= 255; r <= a; g <= a; b <= a}(p: TilePixelI(a, r, g, b)):<> Mid(255) =
    @{ma = uchar2int1(p.pa), mr = uchar2int1(p.pr), mg = uchar2int1(p.pg), mb = uchar2int1(p.pb)}

// p (256 - w) + q w: her kanal alfa kanalinin altinda, alfa 256 H'nin altinda kalir.
fn{} mid_lerp{H:pos | H <= 65280}{w:nat | w <= 256}{a,r,g,b:nat | a <= H; r <= a; g <= a; b <= a}{c,s,t,u:nat |
    c <= H;
    s <= c;
    t <= c;
    u <= c
}(H: int(H), p: MidI(a, r, g, b), q: MidI(c, s, t, u), w: int(w)):<> Mid(256 * H) = let
    prval hp = mul_istot{H,256 - w}()
    prval hq = mul_istot{H,w}()
    prval hs = mul_distribute(hp, hq)
    prval () = mul_elim(hs)
    prval pa = mul_istot{a,256 - w}()
    prval pr = mul_istot{r,256 - w}()
    prval pg = mul_istot{g,256 - w}()
    prval pb = mul_istot{b,256 - w}()
    prval qa = mul_istot{c,w}()
    prval qr = mul_istot{s,w}()
    prval qg = mul_istot{t,w}()
    prval qb = mul_istot{u,w}()
    prval () = mul_mono(pa, hp)
    prval () = mul_mono(pr, pa)
    prval () = mul_mono(pg, pa)
    prval () = mul_mono(pb, pa)
    prval () = mul_mono(qa, hq)
    prval () = mul_mono(qr, qa)
    prval () = mul_mono(qg, qa)
    prval () = mul_mono(qb, qa)
    val v = 256 - w
in
    @{
        ma = mul_bounded(pa | p.ma, v) + mul_bounded(qa | q.ma, w),
        mr = mul_bounded(pr | p.mr, v) + mul_bounded(qr | q.mr, w),
        mg = mul_bounded(pg | p.mg, v) + mul_bounded(qg | q.mg, w),
        mb = mul_bounded(pb | p.mb, v) + mul_bounded(qb | q.mb, w)
    }
end

// Bir kanal: c + round(d (255 - a) / 255), c <= a.
fn{} onto_ch{a:nat | a <= 255}{c:nat | c <= a}{d:nat | d <= 255}(a: int(a), c: int(c), d: int(d)):<> natLte(255) = let
    prval full = mul_make{255,255 - a}()
    prval () = mul_elim(full)
    prval pd = mul_istot{d,255 - a}()
    prval () = mul_mono(pd, full)
in
    c + (mul_bounded(pd | d, 255 - a) + 127) / 255
end

fn{} mid_onto{a,r,g,b:nat | a <= 16711680; r <= a; g <= a; b <= a}(m: MidI(a, r, g, b), d: WinPixel):<> WinPixel = let
    val a = (m.ma + 32768) / 65536
    val r = onto_ch(a, (m.mr + 32768) / 65536, uchar2int1(d.xr))
    val g = onto_ch(a, (m.mg + 32768) / 65536, uchar2int1(d.xg))
    val b = onto_ch(a, (m.mb + 32768) / 65536, uchar2int1(d.xb))
in
    @{xb = uchar_of_byte(b), xg = uchar_of_byte(g), xr = uchar_of_byte(r), xx = uchar_of_byte(0)}
end

// Agirliksiz teksel dogrudan bindirilir.
fn{} texel_onto(p: TilePixel, d: WinPixel):<> WinPixel = let
    val a = uchar2int1(p.pa)
    val r = onto_ch(a, uchar2int1(p.pr), uchar2int1(d.xr))
    val g = onto_ch(a, uchar2int1(p.pg), uchar2int1(d.xg))
    val b = onto_ch(a, uchar2int1(p.pb), uchar2int1(d.xb))
in
    @{xb = uchar_of_byte(b), xg = uchar_of_byte(g), xr = uchar_of_byte(r), xx = uchar_of_byte(0)}
end

// Ornek konumu t (teksel merkezi tamsayi): 1/256 teksel adimli, [0, 1023]'e kirpik (GL_CLAMP_TO_EDGE ile ayni deger).
fn sample_q8(t: float):<> natLte(261888) = float_trunc_sat(t * 256.0f, 261888)

// Piksel merkezinin tile kenarina uzakligi (ekran pikseli).
fn offset_of(x: natLte(IMAGE_SIDE), m0: float):<> float = int2float_exact(x) + 0.5f - m0

// Sol kenardan p uzaktaki noktanin tile satiri boyunca ornek konumu.
fn sample_right(m: TileMap, p: float):<> natLte(261888) = sample_q8(p * m.inv - 0.5f)

// Ust kenardan p asagidaki noktanin ornek konumu: FBO satiri yukari sayilir.
fn sample_down(m: TileMap, p: float):<> natLte(261888) = sample_q8(1023.5f - p * m.inv)

fn sample_col(m: TileMap, x: natLte(IMAGE_SIDE)):<> natLte(261888) = sample_right(m, offset_of(x, m.xs))

fn sample_row(m: TileMap, y: natLt(IMAGE_SIDE)):<> natLte(261888) = sample_down(m, offset_of(y, m.ys))

// Tile'in sol kenari tam piksel sinirinda ve olcek 1: her sutunun agirligi 0'dir. Kosul yalniz m'ye baglidir (satir
// araligina degil), sinama ve sonuc her araliktan ayni cikar.
fn map_whole(m: TileMap):<> bool = let
    val @(ok, k) = float_floor_sat(m.xs, 16777216)
in
    ok * (m.inv = 1.0f) * (int2float_exact(k) = m.xs)
end

// 1. gecis: satirin her pikselinin dort komsu tekseli ardisik satir tamponuna toplanir (sirayla (i0, j0), (i1, j0),
// (i0, j1), (i1, j1); her biri IMAGE_SIDE uzunlukta). Ayri gecis: hesaplanan indeksli okuma vektorlesmez.
fun gather_row{j0,j1:nat | j0 < TILE_SIDE; j1 < TILE_SIDE}{x0,n:nat | x0 + n <= IMAGE_SIDE}{i:nat | i <= n} .<n-i>. (
    line: !LinePx,
    px: !TilePx1024,
    j0: int(j0),
    j1: int(j1),
    x0: int(x0),
    n: int(n),
    m: TileMap,
    i: int(i)
):<!wrt> void =
    if i < n then let
        val i0 = sample_col(m, x0 + i) / 256
        val i1 = bounded_min(i0 + 1, TILE_SIDE - 1)
        val a = arrayptr_get_at(px, j0 * TILE_SIDE + i0)
        val () = arrayptr_set_at(line, i, a)
        val b = arrayptr_get_at(px, j0 * TILE_SIDE + i1)
        val () = arrayptr_set_at(line, i + IMAGE_SIDE, b)
        val c = arrayptr_get_at(px, j1 * TILE_SIDE + i0)
        val () = arrayptr_set_at(line, i + 2 * IMAGE_SIDE, c)
        val d = arrayptr_get_at(px, j1 * TILE_SIDE + i1)
        val () = arrayptr_set_at(line, i + 3 * IMAGE_SIDE, d)
    in
        gather_row(line, px, j0, j1, x0, n, m, i + 1)
    end else
        ()

// 2. gecis: agirlikli toplam ve bindirme (yalniz ardisik okuma ve yazma: vektorlesir).
fun onto_row{m:nat | m <= IMAGE_N}{b:nat}{x0,n:nat | b + n <= m; x0 + n <= IMAGE_SIDE}{wy:nat | wy <= 256}{i:nat | i <= n} .<n-i>. (
    fr: !ImagePx(m),
    line: !LinePx,
    b: int(b),
    x0: int(x0),
    n: int(n),
    wy: int(wy),
    m: TileMap,
    i: int(i)
):<!wrt> void =
    if i < n then let
        val k = sample_col(m, x0 + i)
        val wx = k - k / 256 * 256
        val p00 = arrayptr_get_at(line, i)
        val p10 = arrayptr_get_at(line, i + IMAGE_SIDE)
        val p01 = arrayptr_get_at(line, i + 2 * IMAGE_SIDE)
        val p11 = arrayptr_get_at(line, i + 3 * IMAGE_SIDE)
        val s = mid_lerp(65280, mid_lerp(255, mid_of(p00), mid_of(p10), wx), mid_lerp(255, mid_of(p01), mid_of(p11), wx), wy)
        val d = arrayptr_get_at(fr, b + i)
        val () = arrayptr_set_at(fr, b + i, mid_onto(s, d))
    in
        onto_row(fr, line, b, x0, n, wy, m, i + 1)
    end else
        ()

// Agirliksiz satir: ekran pikseli i, tekselin (t + i) kendisidir.
fun exact_row{m:nat | m <= IMAGE_N}{b,n:nat | b + n <= m}{t:nat | t + n <= TILE_N}{i:nat | i <= n} .<n-i>. (
    fr: !ImagePx(m),
    px: !TilePx1024,
    b: int(b),
    t: int(t),
    n: int(n),
    i: int(i)
):<!wrt> void =
    if i < n then let
        val p = arrayptr_get_at(px, t + i)
        val d = arrayptr_get_at(fr, b + i)
        val () = arrayptr_set_at(fr, b + i, texel_onto(p, d))
    in
        exact_row(fr, px, b, t, n, i + 1)
    end else
        ()

// Satir [x0, x1): map_whole iken ve iki uc kirpilmamissa (k = 256 (i0 + i)) her pikselde agirlik 0'dir ve teksel dogrudan
// bindirilir; sonuc genel yolla bit bit aynidir (tests/proofs/kern_gfx_cpu.c p_sample_exact, p_weights).
fn onto_line{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}{x0,x1:nat | x0 < x1; x1 <= w}{y:nat | y < h}(
    fr: !ImagePx(n),
    d: ImageDim(w, h, n),
    line: !LinePx,
    px: !TilePx1024,
    x0: int(x0),
    x1: int(x1),
    y: int(y),
    m: TileMap
):<!wrt> void = let
    val ky = sample_row(m, y)
    val j0 = ky / 256
    val wy = ky - j0 * 256
    val n = x1 - x0
    val b = row_at(d, y) + x0
    val k0 = sample_col(m, x0)
    val i0 = k0 / 256
    val whole = map_whole(m) * (wy = 0) * (k0 = i0 * 256) * (sample_col(m, x1 - 1) = (i0 + n - 1) * 256)
in
    if (i0 + n <= TILE_SIDE) * whole then
        exact_row(fr, px, b, j0 * TILE_SIDE + i0, n, 0)
    else let
        val j1 = bounded_min(j0 + 1, TILE_SIDE - 1)
        val () = gather_row(line, px, j0, j1, x0, n, m, 0)
    in
        onto_row(fr, line, b, x0, n, wy, m, 0)
    end
end

fun onto_rows{w,h,n:nat | w <= IMAGE_SIDE; h <= IMAGE_SIDE; n <= IMAGE_N}{x0,x1:nat | x0 < x1; x1 <= w}{y1:nat | y1 <= h}{y:nat |
    y <= y1
} .<y1-y>. (
    fr: !ImagePx(n),
    d: ImageDim(w, h, n),
    line: !LinePx,
    px: !TilePx1024,
    x0: int(x0),
    x1: int(x1),
    y: int(y),
    y1: int(y1),
    m: TileMap
):<!wrt> void =
    if y < y1 then let
        val () = onto_line(fr, d, line, px, x0, x1, y, m)
    in
        onto_rows(fr, d, line, px, x0, x1, y + 1, y1, m)
    end else
        ()

implement tile_onto(fr, d, line, px, m, c) = let
    val k = clip_in(c, d)
    val x0 = k.x0
    val x1 = k.x1
in
    if x0 < x1 then onto_rows(fr, d, line, px, x0, x1, k.y0, k.y1, m) else ()
end
