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

#define TABLE_SIZE 8192
#define NO_ENTRY (~1)
#define TABLE_ARR (LAYER_CAP * TABLE_SIZE)

// Katmandaki tile sayisi: tipte [0, MAX_TILES] araligindadir (sayac yalniz create_tile'da, siniri denetleyerek artar).
typedef TileCount = [n:nat | n <= MAX_TILES] int(n)

// Indeks tipleri: katman (LAYER_LIVE kanitli tutamac zaten l < LAYER_CAP tasir), karma tablosu yuvasi ve tablo
// girdisi (NO_ENTRY ya da tile). Ic erisimciler yalniz bu tipleri alir: "gecersiz numarada okuma 0 / yazma
// etkisiz" dali yoktur; ham katman numarasi yalniz layer_claim'de BIR kez ayristirilir.
typedef LIx = Ix(LAYER_CAP)
typedef SlotIx = Ix(TABLE_SIZE)
typedef Entry = [e:int | e >= ~1; e < TILE_ARR] int(e)

// Katman arenasi (G25: surec omurlu global yok): dogrusal kayit; GL nesne adlari (doku, FBO) GL'in kendi tipinde
// (GLuint) saklanir. LayerBox LayerArena'nin (layer_view.sats) temsilidir; disarida soyuttur. Ilk degerler eski
// dosya duzeyindeki tablolarla aynidir.
vtypedef LayerRec = @{
    g_lalive = arrayptr(int, LAYER_CAP),
    g_lcount = arrayptr(TileCount, LAYER_CAP),
    g_lclaim = arrayptr(int, LAYER_CAP),
    g_lfree = arrayptr(LIx, LAYER_CAP),
    g_lfresh = int,
    g_lnfree = int,
    g_tx = arrayptr(int, TILE_ARR),
    g_ty = arrayptr(int, TILE_ARR),
    g_tex = arrayptr(GLuint, TILE_ARR),
    g_fbo = arrayptr(GLuint, TILE_ARR),
    g_table = arrayptr(Entry, TABLE_ARR)
}

datavtype LayerBox = LAYER_BOX of (LayerRec)

assume LayerArena = LayerBox

implement layer_arena_new() =
    LAYER_BOX(
        @{
            g_lalive = arrayptr_make_elt<int>(i2sz(LAYER_CAP), 0),
            g_lcount = arrayptr_make_elt<TileCount>(i2sz(LAYER_CAP), 0),
            g_lclaim = arrayptr_make_elt<int>(i2sz(LAYER_CAP), 0),
            g_lfree = arrayptr_make_elt<LIx>(i2sz(LAYER_CAP), 0),
            g_lfresh = 0,
            g_lnfree = 0,
            g_tx = arrayptr_make_elt<int>(i2sz(TILE_ARR), 0),
            g_ty = arrayptr_make_elt<int>(i2sz(TILE_ARR), 0),
            g_tex = arrayptr_make_elt<GLuint>(i2sz(TILE_ARR), 0u),
            g_fbo = arrayptr_make_elt<GLuint>(i2sz(TILE_ARR), 0u),
            g_table = arrayptr_make_elt<Entry>(i2sz(TABLE_ARR), NO_ENTRY)
        }
    )

// Yalniz ATS bellegi birakilir: GL dokulari/FBO'lari baglamla birlikte (app_destroy, glXDestroyContext) gider;
// kapanista baglam artik yoktur, GL cagrisi yapilmaz.
implement layer_arena_free(la) = let
    val+ ~LAYER_BOX(ls) = la
    val () = arrayptr_free(ls.g_lalive)
    val () = arrayptr_free(ls.g_lcount)
    val () = arrayptr_free(ls.g_lclaim)
    val () = arrayptr_free(ls.g_lfree)
    val () = arrayptr_free(ls.g_tx)
    val () = arrayptr_free(ls.g_ty)
    val () = arrayptr_free(ls.g_tex)
    val () = arrayptr_free(ls.g_fbo)
in
    arrayptr_free(ls.g_table)
end

// Kanit uretimi/tuketimi sys/capability.sats cap_mint/cap_burn ile; CAP_AUTH_LAYER yalniz burada acik oldugu icin
// LAYER_LIVE baska modulde uretilemez (tip hatasi). Yalniz layer_new ve layer_claim uretir.
assume CAP_AUTH_LAYER = unit_p

// Katman tutamacinin temsili (canvas/layer_box.sats): statik indeksi tasiyan int. Yalniz bu dosyada acik.
assume LayerId(l:int) = int(l)

implement layer_none() = ~1

implement layer_is_some(l) = l >= 0

// --- Tipli indeks hesaplari (carpan sabit: dogrusal, cozucu kanitlar) ---
fn tile_idx{l:nat | l < LAYER_CAP}{i:nat | i < MAX_TILES}(l: int(l), i: int(i)): TileIx = l * MAX_TILES + i

fn table_idx(l: LIx, s: SlotIx): Ix(TABLE_ARR) = l * TABLE_SIZE + s

fn entry_get(l: LIx, s: SlotIx, ls: &LayerRec): Entry = arrayptr_get_at(ls.g_table, table_idx(l, s))

fn entry_set(l: LIx, s: SlotIx, v: Entry, ls: &LayerRec): void = arrayptr_set_at(ls.g_table, table_idx(l, s), v)

// 2D tile koordinat karmasi. Koordinatlar tipte |t| <= TILE_COORD_MAX oldugundan kaydirilmis degerler
// [0, 2 * TILE_COORD_MAX] araligindadir ve ux * 1021 + uy < 2^31 (int tasmaz); `nmod` sonucu tipte
// [0, TABLE_SIZE) araligindadir. Isaretsiz donusum ve daraltma yoktur.
fn tile_hash(tx: TileCoord, ty: TileCoord): SlotIx = let
    val ux = tx + TILE_COORD_MAX
    val uy = ty + TILE_COORD_MAX
    val (pf | r) = g1int_nmod2(ux * 1021 + uy, TABLE_SIZE)
    prval _ = pf
in
    r
end

// Dogrusal yoklama: (h0 + i) mod TABLE_SIZE; h0, i < TABLE_SIZE oldugundan tek cikarma yeter.
fn probe_slot(h0: SlotIx, i: SlotIx): SlotIx = let
    val s = h0 + i
in
    if s >= TABLE_SIZE then s - TABLE_SIZE else s
end

// --- Katman ayirma / birakma (diger arena modulleriyle ayni kalip) ---
// Sonuc @(bulundu_mu, katman): bos yuva yoksa @(false, 0); karari cagiran (layer_new) verir.
fn alloc_recycled_layer(ls: &LayerRec): @(bool, LIx) = let
    val n = ls.g_lnfree - 1
    val () = ls.g_lnfree := n
    val @(ok, i) = ix_try(n, LAYER_CAP)
in
    if ok then @(true, arrayptr_get_at(ls.g_lfree, i)) else @(false, 0)
end

fn alloc_fresh_layer(ls: &LayerRec): @(bool, LIx) = let
    val n = ls.g_lfresh
    val @(ok, i) = ix_try(n, LAYER_CAP)
in
    if ok then (ls.g_lfresh := n + 1; @(true, i)) else @(false, 0)
end

fn alloc_layer(ls: &LayerRec): @(bool, LIx) =
    if ls.g_lnfree > 0 then alloc_recycled_layer(ls) else alloc_fresh_layer(ls)

// Yalniz yasayan katman (LAYER_LIVE kaniti tuketilerek) birakilir; her katman yiginda en cok bir kez bulunur,
// yani yigin LAYER_CAP'i asamaz. Asmasi tasarim ihlalidir (eskiden katman sessizce sizdiriliyordu).
fn recycle_layer(l: LIx, ls: &LayerRec): void = let
    val n = ls.g_lnfree
    val @(ok, top) = ix_try(n, LAYER_CAP)
in
    if ok then (arrayptr_set_at(ls.g_lfree, top, l); ls.g_lnfree := n + 1) else anth_die_void(DieContractViolation())
end

// Katman havuzu (LAYER_CAP = CANVAS_CAP) canvas basina tek katmana gore boyutludur: tukenmesi tasarim ihlalidir.
implement layer_new(la) = let
    val+ @LAYER_BOX(ls) = la
    val r = (
        let
            val @(ok, l0) = alloc_layer(ls)
            val l = (if ok then l0 else anth_die_flat<LIx>(DieAllocFailed())): LIx
            val () = arrayptr_set_at(ls.g_lcount, l, 0)
            val () = arrayptr_set_at(ls.g_lalive, l, 1)
        in
            (cap_mint(OWN_LAYER(), unit_p()) | l)
        end
    )
    prval () = fold@(la)
in
    r
end

implement layer_stash(pf | l, la) = let
    val+ @LAYER_BOX(ls) = la
    val r = (
        let
            prval () = cap_burn(OWN_LAYER(), unit_p(), pf)
            val () = arrayptr_set_at(ls.g_lclaim, l, 0)
        in
            l
        end
    )
    prval () = fold@(la)
in
    r
end

// "Yok" tutamaci (~1) ve aralik disi numara kanit uretmez: (false, _) doner, cagiran islemi atlar.
// Odunc alinabilir: yasiyor ve henuz alinmamis (cift claim engeli).
fn claim_layer(
    layer: MpLayer,
    ls: &LayerRec
): [ok:bool][l:nat | l < LAYER_CAP] (option_v(LAYER_LIVE(l), ok) | bool(ok), LayerId(l)) = let
    val @(ok, l) = ix_try(layer, LAYER_CAP)
in
    if ok * (arrayptr_get_at(ls.g_lalive, l) != 0) * (arrayptr_get_at(ls.g_lclaim, l) = 0) then let
        val () = arrayptr_set_at(ls.g_lclaim, l, 1)
    in
        (Some_v(cap_mint(OWN_LAYER(), unit_p())) | true, l)
    end else
        (None_v() | false, l)
end

implement layer_claim(layer, la) = let
    val+ @LAYER_BOX(ls) = la
    val (pf | ok, l) = claim_layer(layer, ls)
    prval () = fold@(la)
in
    (pf | ok, l)
end

// --- Acik adreslemeli arama: olcu TABLE_SIZE - i ---
fun probe_find{i:nat | i <= TABLE_SIZE} .<TABLE_SIZE-i>. (
    l: LIx,
    h0: SlotIx,
    tx: int,
    ty: int,
    i: int(i),
    ls: &LayerRec
): Entry =
    if i < TABLE_SIZE then let
        val e = entry_get(l, probe_slot(h0, i), ls)
    in
        if e < 0 then
            NO_ENTRY
        else if (arrayptr_get_at(ls.g_tx, e) = tx) && (arrayptr_get_at(ls.g_ty, e) = ty) then
            e
        else
            probe_find(l, h0, tx, ty, i + 1, ls)
    end else
        NO_ENTRY

// Tablo MAX_TILES (< TABLE_SIZE) girdiyle dolar: bos yuva her zaman vardir, bulunamamasi tasarim ihlalidir.
fun probe_insert{i:nat | i <= TABLE_SIZE} .<TABLE_SIZE-i>. (
    l: LIx,
    h0: SlotIx,
    e_new: TileIx,
    i: int(i),
    ls: &LayerRec
): void =
    if i < TABLE_SIZE then let
        val s = probe_slot(h0, i)
    in
        if entry_get(l, s, ls) < 0 then
            entry_set(l, s, e_new, ls)
        else
            probe_insert(l, h0, e_new, i + 1, ls)
    end else
        anth_die_void(DieContractViolation())

fn find_tile(l: LIx, tx: TileCoord, ty: TileCoord, ls: &LayerRec): @(bool, TileIx) = let
    val e = probe_find(l, tile_hash(tx, ty), tx, ty, 0, ls)
in
    if e >= 0 then @(true, e) else @(false, 0)
end

implement layer_find_tile(pf | l, tx, ty, la) = let
    val+ @LAYER_BOX(ls) = la
    val r = (
        find_tile(l, tx, ty, ls)
    )
    prval () = fold@(la)
in
    r
end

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

fn store_tile(gio: !GL_IO | e: TileIx, tx: TileCoord, ty: TileCoord, ls: &LayerRec): void = let
    val @(tex_id, fbo_id) = init_tile_texture_and_fbo(gio | )
    val () = arrayptr_set_at(ls.g_tx, e, tx)
    val () = arrayptr_set_at(ls.g_ty, e, ty)
    val () = arrayptr_set_at(ls.g_tex, e, tex_id)
in
    arrayptr_set_at(ls.g_fbo, e, fbo_id)
end

// Katman dolu (MAX_TILES) ise tile olusturulmaz: @(false, 0) ("yok") doner ve dab o tile'a cizilmez (gorunur
// ret: cizim o bolgede durur). GL_IO tasiyan bu yolda LOG_IO yoktur; ret loglanmaz.
fn create_tile(gio: !GL_IO | l: LIx, tx: TileCoord, ty: TileCoord, ls: &LayerRec): @(bool, TileIx) = let
    val n = arrayptr_get_at(ls.g_lcount, l)
in
    if n < MAX_TILES then let
        val e = tile_idx(l, n)
        val () = store_tile(gio | e, tx, ty, ls)
        val () = probe_insert(l, tile_hash(tx, ty), e, 0, ls)
        val () = arrayptr_set_at(ls.g_lcount, l, n + 1)
    in
        @(true, e)
    end else
        @(false, 0)
end

implement layer_get_or_create_tile(pf, gio | l, tx, ty, la) = let
    val+ @LAYER_BOX(ls) = la
    val r = (
        let
            val @(found, e) = find_tile(l, tx, ty, ls)
        in
            if found then @(true, e) else create_tile(gio | l, tx, ty, ls)
        end
    )
    prval () = fold@(la)
in
    r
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

implement layer_bind_tile(gio | e, la) = let
    val+ @LAYER_BOX(ls) = la
    val r = (
        let
            val () = glBindFramebuffer(gio | GL_FRAMEBUFFER, arrayptr_get_at(ls.g_fbo, e))
            val () = glViewport(gio | 0, 0, 1024, 1024)
            val () = glMatrixMode(gio | GL_PROJECTION)
            val () = glPushMatrix(gio | )
            val () = glLoadIdentity(gio | )
            val () = tile_ortho(gio | arrayptr_get_at(ls.g_tx, e), arrayptr_get_at(ls.g_ty, e))
            val () = glMatrixMode(gio | GL_MODELVIEW)
            val () = glPushMatrix(gio | )
        in
            glLoadIdentity(gio | )
        end
    )
    prval () = fold@(la)
in
    r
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
fn tile_bleed_rect(e: TileIx, zoom: float, ls: &LayerRec): TileRect = let
    val x0 = g0int2float(arrayptr_get_at(ls.g_tx, e)) * 1024.0f
    val y0 = g0int2float(arrayptr_get_at(ls.g_ty, e)) * 1024.0f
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
    gio: !GL_IO | e: TileIx,
    vl: float,
    vt: float,
    vr: float,
    vb: float,
    zoom: float,
    ls: &LayerRec
): void = let
    val r = tile_bleed_rect(e, zoom, ls)
in
    if rect_visible(r, vl, vt, vr, vb) then
        render_tile_quad(gio | arrayptr_get_at(ls.g_tex, e), r)
    else
        ()
end

// Olcu n - i: n = katmandaki tile sayisi. En yeni tile once cizilir (eski bagli liste sirasi).
fun draw_tiles_from{n:nat | n <= MAX_TILES}{i:nat | i <= n} .<n-i>. (
    gio: !GL_IO | l: LIx,
    i: int(i),
    n: int(n),
    vl: float,
    vt: float,
    vr: float,
    vb: float,
    zoom: float,
    ls: &LayerRec
): void =
    if i < n then let
        val () = draw_one_tile(gio | tile_idx(l, n - 1 - i), vl, vt, vr, vb, zoom, ls)
    in
        draw_tiles_from(gio | l, i + 1, n, vl, vt, vr, vb, zoom, ls)
    end else
        ()

implement layer_draw_tiles(pf, gio | l, vl, vt, vr, vb, zoom, la) = let
    val+ @LAYER_BOX(ls) = la
    val r = (
        let
            val n = arrayptr_get_at(ls.g_lcount, l)
        in
            if n > 0 then let
                val () = glEnable(gio | GL_TEXTURE_2D)
                val () = glEnable(gio | GL_BLEND)
                val () = glBlendFunc(gio | GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA)
                val () = glColor4f(gio | 1.0f, 1.0f, 1.0f, 1.0f)
                val () = draw_tiles_from(gio | l, 0, n, vl, vt, vr, vb, zoom, ls)
                val () = glDisable(gio | GL_TEXTURE_2D)
            in
                ()
            end else
                ()
        end
    )
    prval () = fold@(la)
in
    r
end

// --- Tile Bellegini Bosaltma ---
fn delete_one_tile(gio: !GL_IO | e: TileIx, ls: &LayerRec): void = let
    val () = gl_delete_texture(gio | arrayptr_get_at(ls.g_tex, e))
in
    gl_delete_framebuffer(gio | arrayptr_get_at(ls.g_fbo, e))
end

fun delete_tiles_from{n:nat | n <= MAX_TILES}{i:nat | i <= n} .<n-i>. (
    gio: !GL_IO | l: LIx,
    i: int(i),
    n: int(n),
    ls: &LayerRec
): void =
    if i < n then let
        val () = delete_one_tile(gio | tile_idx(l, i), ls)
    in
        delete_tiles_from(gio | l, i + 1, n, ls)
    end else
        ()

fun reset_table{i:nat | i <= TABLE_SIZE} .<TABLE_SIZE-i>. (l: LIx, i: int(i), ls: &LayerRec): void =
    if i < TABLE_SIZE then let
        val () = entry_set(l, i, NO_ENTRY, ls)
    in
        reset_table(l, i + 1, ls)
    end else
        ()

fn clear_layer(gio: !GL_IO | l: LIx, ls: &LayerRec): void = let
    val () = delete_tiles_from(gio | l, 0, arrayptr_get_at(ls.g_lcount, l), ls)
    val () = arrayptr_set_at(ls.g_lcount, l, 0)
in
    reset_table(l, 0, ls)
end

implement layer_clear(pf, gio | l, la) = let
    val+ @LAYER_BOX(ls) = la
    val r = (
        clear_layer(gio | l, ls)
    )
    prval () = fold@(la)
in
    r
end

implement layer_destroy(pf, gio | l, la) = let
    val+ @LAYER_BOX(ls) = la
    val r = (
        let
            val () = clear_layer(gio | l, ls)
            val () = arrayptr_set_at(ls.g_lalive, l, 0)
            val () = arrayptr_set_at(ls.g_lclaim, l, 0)
            prval () = cap_burn(OWN_LAYER(), unit_p(), pf)
        in
            recycle_layer(l, ls)
        end
    )
    prval () = fold@(la)
in
    r
end
