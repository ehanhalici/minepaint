// src/canvas/layer.dats
// Sonsuz katman: tile'lar arena dizilerinde tutulur (C bellegindeki bagli listeler yok).
// Arama: acik adreslemeli hash tablosu; her dongunun olcusu gercek sinirdan turer
// (TABLE_SIZE - i veya tile_count - i), yakit yoktur.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "gl/gl_io.sats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "canvas/layer_box.sats"
staload "sys/capability.sats"
staload "canvas/layer_view.sats"
staload "sys/libc.sats"

typedef GLuint = uint

#define LAYER_CAP 4
#define MAX_TILES 4096
#define TABLE_SIZE 8192
#define TABLE_MASK 8191U
#define NO_ENTRY (~1)
#define TILE_ARR (LAYER_CAP * MAX_TILES)
#define TABLE_ARR (LAYER_CAP * TABLE_SIZE)

// Katmandaki tile sayisi: tipte [0, MAX_TILES] araligindadir (sayac yalniz create_tile'da, siniri denetleyerek artar).
typedef TileCount = [n:nat | n <= MAX_TILES] int(n)

// E.3: arenalar `arrayref`; ham katman/tile/tablo numaralari `ix_try` ile tipli indekse cevrilir.
// Gecersiz numara politikasi: okuma varsayilan deger, yazma etkisiz. Bu erisimcilere yalniz LAYER_LIVE kanitli
// (yani gecerli) katman numaralari ve tile_idx ile kurulan girdiler gelir; varsayilan dal tasarim geregi olu koddur.
val g_lalive = arrayref_make_elt<int>(i2sz(LAYER_CAP), 0)
val g_lcount = arrayref_make_elt<TileCount>(i2sz(LAYER_CAP), 0)
val g_lclaim = arrayref_make_elt<int>(i2sz(LAYER_CAP), 0)
val g_lfree = arrayref_make_elt<Ix(LAYER_CAP)>(i2sz(LAYER_CAP), 0)
val g_lfresh = ref<int>(0)
val g_lnfree = ref<int>(0)

val g_tx = arrayref_make_elt<int>(i2sz(TILE_ARR), 0)
val g_ty = arrayref_make_elt<int>(i2sz(TILE_ARR), 0)
val g_tex = arrayref_make_elt<int>(i2sz(TILE_ARR), 0)
val g_fbo = arrayref_make_elt<int>(i2sz(TILE_ARR), 0)
val g_table = arrayref_make_elt<int>(i2sz(TABLE_ARR), NO_ENTRY)

// Kanit uretimi/tuketimi sys/capability.sats aksiyomlariyla; yalniz layer_new ve layer_claim uretir.

// --- Arena erisimcileri ---
fn lix(l: int): @(bool, Ix(LAYER_CAP)) = ix_try(l, LAYER_CAP)

fn lalive_get(l: int): bool = let
    val @(ok, i) = lix(l)
in
    if ok then g_lalive[i] != 0 else false
end

fn lclaim_get(l: int): bool = let
    val @(ok, i) = lix(l)
in
    if ok then g_lclaim[i] != 0 else true
end

fn lclaim_mark(l: int): void = let
    val @(ok, i) = lix(l)
in
    if ok then g_lclaim[i] := 1
end

fn lclaim_clear(l: int): void = let
    val @(ok, i) = lix(l)
in
    if ok then g_lclaim[i] := 0
end

fn lalive_set(l: int, v: int): void = let
    val @(ok, i) = lix(l)
in
    if ok then g_lalive[i] := v
end

fn count_get(l: int): TileCount = let
    val @(ok, i) = lix(l)
in
    if ok then g_lcount[i] else 0
end

fn count_set(l: int, v: TileCount): void = let
    val @(ok, i) = lix(l)
in
    if ok then g_lcount[i] := v
end

fn tile_idx(l: int, i: int): int = l * MAX_TILES + i

fn table_idx(l: int, s: int): int = l * TABLE_SIZE + s

fn tix(e: int): @(bool, Ix(TILE_ARR)) = ix_try(e, TILE_ARR)

fn tx_get(e: int): int = let
    val @(ok, i) = tix(e)
in
    if ok then g_tx[i] else 0
end

fn ty_get(e: int): int = let
    val @(ok, i) = tix(e)
in
    if ok then g_ty[i] else 0
end

fn tex_get(e: int): int = let
    val @(ok, i) = tix(e)
in
    if ok then g_tex[i] else 0
end

fn fbo_get(e: int): int = let
    val @(ok, i) = tix(e)
in
    if ok then g_fbo[i] else 0
end

fn tx_set(e: int, v: int): void = let
    val @(ok, i) = tix(e)
in
    if ok then g_tx[i] := v
end

fn ty_set(e: int, v: int): void = let
    val @(ok, i) = tix(e)
in
    if ok then g_ty[i] := v
end

fn tex_set(e: int, v: int): void = let
    val @(ok, i) = tix(e)
in
    if ok then g_tex[i] := v
end

fn fbo_set(e: int, v: int): void = let
    val @(ok, i) = tix(e)
in
    if ok then g_fbo[i] := v
end

fn entry_get(l: int, s: int): int = let
    val @(ok, i) = ix_try(table_idx(l, s), TABLE_ARR)
in
    if ok then g_table[i] else NO_ENTRY
end

fn entry_set(l: int, s: int, v: int): void = let
    val @(ok, i) = ix_try(table_idx(l, s), TABLE_ARR)
in
    if ok then g_table[i] := v
end

// 2D Karo Koordinat Hash Fonksiyonu
fn tile_hash(tx: int, ty: int): int = let
    val u_tx = g0int2uint_int_uint(tx)
    val u_ty = g0int2uint_int_uint(ty)
    val h1 = g0uint_mul_uint(u_tx, 73856093U)
    val h2 = g0uint_mul_uint(u_ty, 19349663U)
    val h = g0uint_lxor_uint(h1, h2)
in
    g0uint2int_uint_int(g0uint_land_uint(h, TABLE_MASK))
end

fn probe_slot(h0: int, i: int): int =
    g0uint2int_uint_int(g0uint_land_uint(g0int2uint_int_uint(h0 + i), TABLE_MASK))

// --- Katman ayirma / birakma (diger arena modulleriyle ayni kalip) ---
// Sonuc @(bulundu_mu, katman): bos yuva yoksa @(false, 0); karari cagiran (layer_new) verir.
fn alloc_recycled_layer(): @(bool, Ix(LAYER_CAP)) = let
    val n = !g_lnfree - 1
    val () = !g_lnfree := n
    val @(ok, i) = ix_try(n, LAYER_CAP)
in
    if ok then @(true, g_lfree[i]) else @(false, 0)
end

fn alloc_fresh_layer(): @(bool, Ix(LAYER_CAP)) = let
    val n = !g_lfresh
    val @(ok, i) = ix_try(n, LAYER_CAP)
in
    if ok then (!g_lfresh := n + 1; @(true, i)) else @(false, 0)
end

fn alloc_layer(): @(bool, Ix(LAYER_CAP)) =
    if !g_lnfree > 0 then alloc_recycled_layer() else alloc_fresh_layer()

fn recycle_layer(l: int): void = let
    val n = !g_lnfree
    val @(ok_n, i_n) = ix_try(n, LAYER_CAP)
    val @(ok_l, i_l) = ix_try(l, LAYER_CAP)
in
    if ok_n * ok_l then (g_lfree[i_n] := i_l; !g_lnfree := n + 1)
end

// Katman havuzu (LAYER_CAP = CANVAS_CAP) canvas basina tek katmana gore boyutludur: tukenmesi tasarim ihlalidir.
implement layer_new() = let
    val @(ok, l0) = alloc_layer()
    val l = (if ok then l0 else anth_die_flat<Ix(LAYER_CAP)>(DieAllocFailed())): Ix(LAYER_CAP)
    val () = count_set(l, 0)
    val () = lalive_set(l, 1)
in
    (cap_mint() | l)
end

implement layer_stash(pf | l) = let
    prval () = cap_burn(pf)
    val () = lclaim_clear(l)
in
    if l >= 0 then l else ~1
end

// Odunc alinabilir: yasiyor ve henuz alinmamis (cift claim engeli).
fn claimable(l: int): bool = lalive_get(l) * not(lclaim_get(l))

// "Yok" tutamaci (~1) kanit uretmez: (false, 0) doner, cagiran islemi atlar.
implement layer_claim(layer) =
    if layer < 0 then
        (None_v() | false, 0)
    else if claimable(layer) then let
        val () = lclaim_mark(layer)
    in
        (Some_v(cap_mint()) | true, layer)
    end else
        (None_v() | false, layer)

// --- Acik adreslemeli arama: olcu TABLE_SIZE - i ---
fun probe_find{i:nat | i <= TABLE_SIZE} .<TABLE_SIZE-i>. (
    l: int,
    h0: int,
    tx: int,
    ty: int,
    i: int(i)
): int =
    if i < TABLE_SIZE then let
        val s = probe_slot(h0, i)
        val e = entry_get(l, s)
    in
        if e < 0 then
            NO_ENTRY
        else if (tx_get(e) = tx) && (ty_get(e) = ty) then
            e
        else
            probe_find(l, h0, tx, ty, i + 1)
    end else
        NO_ENTRY

fun probe_insert{i:nat | i <= TABLE_SIZE} .<TABLE_SIZE-i>. (
    l: int,
    h0: int,
    e_new: int,
    i: int(i)
): void =
    if i < TABLE_SIZE then let
        val s = probe_slot(h0, i)
    in
        if entry_get(l, s) < 0 then
            entry_set(l, s, e_new)
        else
            probe_insert(l, h0, e_new, i + 1)
    end else
        anth_die_void(DieContractViolation())

// Girdi dizin degeri (-1 = yok) -> tile tutamaci.
fn tile_of_entry(e: int): MpTile = let
    val [t:int] t = airlock_int(e)
in
    if t >= 0 then t else ~1
end

implement layer_find_tile(pf | l, tx, ty) =
    tile_of_entry(probe_find(l, tile_hash(tx, ty), tx, ty, 0))

// --- Tile Olusturma (1024x1024 doku + FBO) ---
fn init_tile_texture_and_fbo(gio: !GL_IO | ): @(GLuint, GLuint) = let
    val tex_id = gl_gen_texture(gio | )
    val () = glBindTexture(gio | GL_TEXTURE_2D, tex_id)
    val () = glTexImage2D(
        gio | GL_TEXTURE_2D,
        0,
        GL_RGBA,
        1024,
        1024,
        0,
        GL_RGBA,
        GL_UNSIGNED_BYTE,
        the_null_ptr
    )
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE)
    val fbo_id = gl_gen_framebuffer(gio | )
    val () = glBindFramebuffer(gio | GL_FRAMEBUFFER, fbo_id)
    val () =
        glFramebufferTexture2D(gio | GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, tex_id, 0)
    val () = glClearColor(gio | 0.0f, 0.0f, 0.0f, 0.0f)
    val () = glClear(gio | GL_COLOR_BUFFER_BIT)
    val () = glBindFramebuffer(gio | GL_FRAMEBUFFER, 0u)
    val () = glBindTexture(gio | GL_TEXTURE_2D, 0u)
in
    @(tex_id, fbo_id)
end

fn store_tile(gio: !GL_IO | l: int, e: int, tx: int, ty: int): void = let
    val @(tex_id, fbo_id) = init_tile_texture_and_fbo(gio | )
    val () = tx_set(e, tx)
    val () = ty_set(e, ty)
    val () = tex_set(e, g0uint2int_uint_int(tex_id))
in
    fbo_set(e, g0uint2int_uint_int(fbo_id))
end

// Katman dolu (MAX_TILES) ise tile olusturulmaz: ~1 ("yok") doner ve dab o tile'a cizilmez (gorunur ret: cizim
// o bolgede durur). GL_IO tasiyan bu yolda LOG_IO yoktur; ret loglanmaz.
fn create_tile(gio: !GL_IO | l: int, tx: int, ty: int): MpTile = let
    val n = count_get(l)
in
    if n < MAX_TILES then let
        val e = tile_idx(l, n)
        val () = store_tile(gio | l, e, tx, ty)
        val () = probe_insert(l, tile_hash(tx, ty), e, 0)
        val () = count_set(l, n + 1)
    in
        tile_of_entry(e)
    end else
        ~1
end

implement layer_get_or_create_tile(pf, gio | l, tx, ty) = let
    val found = layer_find_tile(pf | l, tx, ty)
in
    if found >= 0 then found else create_tile(gio | l, tx, ty)
end

// --- Tile Cizim Baglantisi (FBO + Projeksiyon) ---
fn tile_ortho(gio: !GL_IO | tx: int, ty: int): void = let
    val tx_f = g0int2float(tx) * 1024.0f
    val ty_f = g0int2float(ty) * 1024.0f
in
    glOrtho(
        gio | g0float2float_float_double(tx_f),
        g0float2float_float_double(tx_f + 1024.0f),
        g0float2float_float_double(ty_f + 1024.0f),
        g0float2float_float_double(ty_f),
        ~1.0,
        1.0
    )
end

implement layer_bind_tile(gio | tile) = let
    val e = tile
    val () = glBindFramebuffer(gio | GL_FRAMEBUFFER, g0int2uint_int_uint(fbo_get(e)))
    val () = glViewport(gio | 0, 0, 1024, 1024)
    val () = glMatrixMode(gio | GL_PROJECTION)
    val () = glPushMatrix(gio | )
    val () = glLoadIdentity(gio | )
    val () = tile_ortho(gio | tx_get(e), ty_get(e))
    val () = glMatrixMode(gio | GL_MODELVIEW)
    val () = glPushMatrix(gio | )
in
    glLoadIdentity(gio | )
end

// --- Tile Baglantisini Kapatma ---
implement layer_unbind_tile(gio | ) = let
    val () = glMatrixMode(gio | GL_MODELVIEW)
    val () = glPopMatrix(gio | )
    val () = glMatrixMode(gio | GL_PROJECTION)
    val () = glPopMatrix(gio | )
    val () = glMatrixMode(gio | GL_MODELVIEW)
    val () = glBindFramebuffer(gio | GL_FRAMEBUFFER, 0u)
in
    ()
end

// --- Gorunur Tile'lari Ekrana Cizme ---
// Tile'in dunya dikdortgeni, dikis olmamasi icin yarim ekran pikseli (bleed) tasirilmis; du = bleed'in doku payi.
typedef TileRect = @{
    x0 = float,
    y0 = float,
    x1 = float,
    y1 = float,
    du = float
}

// Saf geometri: tile'in tasirilmis dikdortgeni (GL yok).
fn tile_bleed_rect(e: int, zoom: float): TileRect = let
    val x0 = g0int2float(tx_get(e)) * 1024.0f
    val y0 = g0int2float(ty_get(e)) * 1024.0f
    val bleed = g0float_div_float(0.5f, zoom)
in
    @{
        x0 = g0float_sub_float(x0, bleed),
        y0 = g0float_sub_float(y0, bleed),
        x1 = g0float_add_float(x0 + 1024.0f, bleed),
        y1 = g0float_add_float(y0 + 1024.0f, bleed),
        du = g0float_div_float(bleed, 1024.0f)
    }
end

fn rect_visible(r: TileRect, vl: float, vt: float, vr: float, vb: float): bool =
    (r.x1 >= vl) && (r.x0 <= vr) && (r.y1 >= vt) && (r.y0 <= vb)

// GL: dokuyu dikdortgene tek dortgen olarak basar (doku koordinatlari [-du, 1+du]).
fn render_tile_quad(gio: !GL_IO | tex: GLuint, r: TileRect): void = let
    val u0 = ~(r.du)
    val u1 = 1.0f + r.du
    val () = glBindTexture(gio | GL_TEXTURE_2D, tex)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE)
    val () = glTexParameteri(gio | GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE)
    val () = glBegin(gio | GL_QUADS)
    val () = (glTexCoord2f(gio | u0, u1); glVertex2f(gio | r.x0, r.y0))
    val () = (glTexCoord2f(gio | u1, u1); glVertex2f(gio | r.x1, r.y0))
    val () = (glTexCoord2f(gio | u1, u0); glVertex2f(gio | r.x1, r.y1))
    val () = (glTexCoord2f(gio | u0, u0); glVertex2f(gio | r.x0, r.y1))
    val () = glEnd(gio | )
in
    ()
end

fn draw_one_tile(
    gio: !GL_IO | e: int,
    vl: float,
    vt: float,
    vr: float,
    vb: float,
    zoom: float
): void = let
    val r = tile_bleed_rect(e, zoom)
in
    if rect_visible(r, vl, vt, vr, vb) then
        render_tile_quad(gio | g0int2uint_int_uint(tex_get(e)), r)
    else
        ()
end

// Olcu n - i: n = katmandaki tile sayisi. En yeni tile once cizilir (eski bagli liste sirasi).
fun draw_tiles_from{n:nat}{i:nat | i <= n} .<n-i>. (
    gio: !GL_IO | l: int,
    i: int(i),
    n: int(n),
    vl: float,
    vt: float,
    vr: float,
    vb: float,
    zoom: float
): void =
    if i < n then let
        val () = draw_one_tile(gio | tile_idx(l, n - 1 - i), vl, vt, vr, vb, zoom)
    in
        draw_tiles_from(gio | l, i + 1, n, vl, vt, vr, vb, zoom)
    end else
        ()

implement layer_draw_tiles(pf, gio | l, vl, vt, vr, vb, zoom) = let
    val n = count_get(l)
in
    if n > 0 then let
        val () = glEnable(gio | GL_TEXTURE_2D)
        val () = glEnable(gio | GL_BLEND)
        val () = glBlendFunc(gio | GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA)
        val () = glColor4f(gio | 1.0f, 1.0f, 1.0f, 1.0f)
        val () = draw_tiles_from(gio | l, 0, n, vl, vt, vr, vb, zoom)
        val () = glDisable(gio | GL_TEXTURE_2D)
    in
        ()
    end else
        ()
end

// --- Tile Bellegini Bosaltma ---
fn delete_one_tile(gio: !GL_IO | e: int): void = let
    val () = gl_delete_texture(gio | g0int2uint_int_uint(tex_get(e)))
in
    gl_delete_framebuffer(gio | g0int2uint_int_uint(fbo_get(e)))
end

fun delete_tiles_from{n:nat}{i:nat | i <= n} .<n-i>. (
    gio: !GL_IO | l: int,
    i: int(i),
    n: int(n)
): void =
    if i < n then let
        val () = delete_one_tile(gio | tile_idx(l, i))
    in
        delete_tiles_from(gio | l, i + 1, n)
    end else
        ()

fun reset_table{i:nat | i <= TABLE_SIZE} .<TABLE_SIZE-i>. (l: int, i: int(i)): void =
    if i < TABLE_SIZE then let
        val () = entry_set(l, i, NO_ENTRY)
    in
        reset_table(l, i + 1)
    end else
        ()

implement layer_clear(pf, gio | l) = let
    val () = delete_tiles_from(gio | l, 0, count_get(l))
    val () = count_set(l, 0)
in
    reset_table(l, 0)
end

implement layer_destroy(pf, gio | l) = let
    val () = layer_clear(pf, gio | l)
    val () = lalive_set(l, 0)
    val () = lclaim_clear(l)
    prval () = cap_burn(pf)
in
    recycle_layer(l)
end
