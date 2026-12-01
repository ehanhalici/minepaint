// src/draw_engine/rng.dats
// Knuth's Lagged Fibonacci Double RNG ported to native ATS2
// Durum dogrusal RngArena kaydindadir (rng.sats; sahibi firca arenasi); tutamac Ix(RNG_CAP). Ham ptr ve sinir hava
// kilidi yok.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"

#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "sys/libc.sats"
staload "draw_engine/rng.sats"

#define KK 10
#define LL 7
#define QUALITY 19
#define TT 7

#define RNG_NONE (~1)
#define RNG_BUFS 9
#define RNG_SCRATCH 8

typedef RIx = Ix(RNG_CAP)
typedef BufIx = Ix(RNG_BUFS)

// Durum (RngArena, rng.sats): g_u[h*10+i] (u), g_buf[b*19+i] (buf; b = h veya gecici RNG_SCRATCH), g_pos[h]
// (arr_pos). Ilk degerler eski dosya duzeyindeki tablolarla aynidir.
implement rng_arena_new() = @{
    g_alive = arrayptr_make_elt<int>(i2sz(RNG_CAP), 0),
    g_pos = arrayptr_make_elt<int>(i2sz(RNG_CAP), RNG_NONE),
    g_u = arrayptr_make_elt<double>(i2sz(RNG_U_SLOTS), 0.0),
    g_buf = arrayptr_make_elt<double>(i2sz(RNG_BUF_SLOTS), 0.0)
}

implement rng_arena_free(rs) = let
    val () = arrayptr_free(rs.g_alive)
    val () = arrayptr_free(rs.g_pos)
    val () = arrayptr_free(rs.g_u)
in
    arrayptr_free(rs.g_buf)
end

fn u_slot{h:nat | h < RNG_CAP}{i:nat | i < KK}(
    h: int(h),
    i: int(i)
): [s:nat | s < RNG_U_SLOTS] int(s) = h * KK + i

fn buf_slot{h:nat | h < RNG_BUFS}{i:nat | i < QUALITY}(
    h: int(h),
    i: int(i)
): [s:nat | s < RNG_BUF_SLOTS] int(s) = h * QUALITY + i

// Erisim indeksleri tipte aralik icindedir: u icin [0, KK), buf icin [0, QUALITY). Knuth dongulerinin
// j - KK / j - LL / i - LL ofsetleri dongu niceleyicilerindeki sinirlarla derleme zamaninda kanitlanir.
typedef UIx = Ix(KK)
typedef QIx = Ix(QUALITY)

fn mp_rng_get_u(s: RIx, i: UIx, rs: &RngArena): double = arrayptr_get_at(rs.g_u, u_slot(s, i))

fn mp_rng_set_u(s: RIx, i: UIx, v: double, rs: &RngArena): void = arrayptr_set_at(rs.g_u, u_slot(s, i), v)

fn sdget(b: BufIx, i: QIx, rs: &RngArena): double = arrayptr_get_at(rs.g_buf, buf_slot(b, i))

fn sdset(b: BufIx, i: QIx, v: double, rs: &RngArena): void = arrayptr_set_at(rs.g_buf, buf_slot(b, i), v)

fn buf_of(s: RIx): BufIx = s

fn mp_rng_get_buf(s: RIx, i: QIx, rs: &RngArena): double = sdget(buf_of(s), i, rs)

fn mp_rng_set_buf(s: RIx, i: QIx, v: double, rs: &RngArena): void = sdset(buf_of(s), i, v, rs)

fn mp_rng_get_arr_pos(s: RIx, rs: &RngArena): int = arrayptr_get_at(rs.g_pos, s)

fn mp_rng_set_arr_pos(s: RIx, v: int, rs: &RngArena): void = arrayptr_set_at(rs.g_pos, s, v)

// Knuth mod_sum: (x + y) mod 1. Girdiler [0, 1) araligindadir (durum ve tohum adimlari), yani s in [0, 2):
// eski `s - (double)(int)s` ile bit bit ayni sonucu float->int donusumu (NaN/aralik disinda C'de tanimsiz)
// olmadan verir.
fn mod_sum(x: double, y: double): double = let
    val s = x + y
in
    if s >= 1.0 then s - 1.0 else s
end

fn is_odd(s: lint): bool = g0int_mod_lint(s, 2L) != 0L

fun rng_copy_state{j:nat | j <= KK} .<KK-j>. (self: RIx, aa: BufIx, j: int(j), rs: &RngArena): void =
    if j >= KK then
        ()
    else let
        val () = sdset(aa, j, mp_rng_get_u(self, j, rs), rs)
    in
        rng_copy_state(self, aa, j + 1, rs)
    end

fun rng_extend{nn:int | nn <= QUALITY}{j:int | KK <= j; j <= nn} .<nn-j>. (
    aa: BufIx,
    j: int(j),
    n_ix: int(nn),
    rs: &RngArena
): int(nn) =
    if j < n_ix then let
        val () = sdset(aa, j, mod_sum(sdget(aa, j - KK, rs), sdget(aa, j - LL, rs)), rs)
    in
        rng_extend(aa, j + 1, n_ix, rs)
    end else
        j

fun rng_refill_head{i:nat | i <= LL}{j:int | KK <= j; j <= QUALITY + i} .<LL-i>. (
    self: RIx,
    aa: BufIx,
    i: int(i),
    j: int(j),
    rs: &RngArena
): [r:int | KK <= r; r <= QUALITY + LL] int(r) =
    if i >= LL then
        j
    else let
        val () = mp_rng_set_u(self, i, mod_sum(sdget(aa, j - KK, rs), sdget(aa, j - LL, rs)), rs)
    in
        rng_refill_head(self, aa, i + 1, j + 1, rs)
    end

fun rng_refill_tail{i:int | LL <= i; i <= KK}{j:int | KK <= j; j <= QUALITY + i} .<KK-i>. (
    self: RIx,
    aa: BufIx,
    i: int(i),
    j: int(j),
    rs: &RngArena
): void =
    if i >= KK then
        ()
    else let
        val () = mp_rng_set_u(self, i, mod_sum(sdget(aa, j - KK, rs), mp_rng_get_u(self, i - LL, rs)), rs)
    in
        rng_refill_tail(self, aa, i + 1, j + 1, rs)
    end

// n: uretilecek sayi adedi (cagiranlarda sabit QUALITY ya da KK + KK - 1); tipte tasinir, yukseltme yok.
// n >= KK ise tampon [KK, n) araligi uzatilir ve sonraki indeks n'dir; degilse KK.
fn rng_extend_from{nn:nat | nn <= QUALITY}(aa: BufIx, n: int(nn), rs: &RngArena): [j:int | KK <= j; j <= QUALITY] int(j) =
    if n >= KK then rng_extend(aa, KK, n, rs) else KK

fn rng_double_get_array{nn:nat | nn <= QUALITY}(self: RIx, aa: BufIx, n: int(nn), rs: &RngArena): void = let
    val () = rng_copy_state(self, aa, 0, rs)
    val j_after2 = rng_extend_from(aa, n, rs)
    val j3 = rng_refill_head(self, aa, 0, j_after2, rs)
in
    rng_refill_tail(self, aa, LL, j3, rs)
end

fn seed_init_u(u_ptr: BufIx, ss_init: double, ulp: double, rs: &RngArena): void = let
    fnx loop_boot{j:nat | j <= KK} .<KK-j>. (j: int(j), ss: double, rs: &RngArena): void =
        if j >= KK then
            ()
        else let
            val () = sdset(u_ptr, j, ss, rs)
            val ss2 = ss + ss
            val ss_next =
                if ss2 >= 1.0 then
                    ss2 - (1.0 - 2.0 * ulp)
                else
                    ss2
        in
            loop_boot(j + 1, ss_next, rs)
        end

    val () = loop_boot(0, ss_init, rs)
    val () = sdset(u_ptr, 1, sdget(u_ptr, 1, rs) + ulp, rs)
in
    ()
end

fn seed_square_and_fold(u_ptr: BufIx, rs: &RngArena): void = let
    fnx loop_sq{j:nat | j < KK} .<j>. (j: int(j), rs: &RngArena): void =
        if j > 0 then let
            val () = sdset(u_ptr, j + j, sdget(u_ptr, j, rs), rs)
            val () = sdset(u_ptr, j + j - 1, 0.0, rs)
        in
            loop_sq(j - 1, rs)
        end else
            ()

    val () = loop_sq(KK - 1, rs)

    fnx loop_fold{j:nat | j <= KK + KK - 2} .<j>. (j: int(j), rs: &RngArena): void =
        if j >= KK then let
            val uj = sdget(u_ptr, j, rs)
            val () = sdset(u_ptr, j - (KK - LL), mod_sum(sdget(u_ptr, j - (KK - LL), rs), uj), rs)
            val () = sdset(u_ptr, j - KK, mod_sum(sdget(u_ptr, j - KK, rs), uj), rs)
        in
            loop_fold(j - 1, rs)
        end else
            ()

    val () = loop_fold(KK + KK - 2, rs)
in
    ()
end

fn seed_shift_odd(u_ptr: BufIx, rs: &RngArena): void = let
    fnx loop_shift{j:nat | j <= KK} .<j>. (j: int(j), rs: &RngArena): void =
        if j > 0 then let
            val () = sdset(u_ptr, j, sdget(u_ptr, j - 1, rs), rs)
        in
            loop_shift(j - 1, rs)
        end else
            ()

    val () = loop_shift(KK, rs)
    val ukk = sdget(u_ptr, KK, rs)
    val () = sdset(u_ptr, 0, ukk, rs)
    val () = sdset(u_ptr, LL, mod_sum(sdget(u_ptr, LL, rs), ukk), rs)
in
    ()
end

fn seed_outer_step(u_ptr: BufIx, s: lint, t: int, rs: &RngArena): @(lint, int) = let
    val () = seed_square_and_fold(u_ptr, rs)
    val () = if is_odd(s) then seed_shift_odd(u_ptr, rs)
    val s_next = g0int_div_lint(s, 2L)
    val t_next = if s != 0L then t else t - 1
in
    @(s_next, t_next)
end

// Olcu SEED_STEPS - i. s < 2^30 her adim yarilanir (en cok 30 adim), s = 0 olunca t her adim
// azalir (TT - 1 adim): gerekli en cok 36 adim; 64 tavan bir tasarim ihlalidir.
#define SEED_STEPS 64
fnx seed_outer_loop{i:nat | i <= SEED_STEPS} .<SEED_STEPS-i>. (
    i: int(i),
    u_ptr: BufIx,
    s: lint,
    t: int,
    rs: &RngArena
): void =
    if t > 0 then
        if i < SEED_STEPS then let
            val @(s_next, t_next) = seed_outer_step(u_ptr, s, t, rs)
        in
            seed_outer_loop(i + 1, u_ptr, s_next, t_next, rs)
        end else
            anth_die_void(DieContractViolation())
    else
        ()

fn seed_copy_to_ran_u(self: RIx, u_ptr: BufIx, rs: &RngArena): void = let
    fnx loop1{j:nat | j <= LL} .<LL-j>. (j: int(j), rs: &RngArena): void =
        if j >= LL then
            ()
        else let
            val () = mp_rng_set_u(self, j + KK - LL, sdget(u_ptr, j, rs), rs)
        in
            loop1(j + 1, rs)
        end

    val () = loop1(0, rs)

    fnx loop2{j:int | LL <= j; j <= KK} .<KK-j>. (j: int(j), rs: &RngArena): void =
        if j >= KK then
            ()
        else let
            val () = mp_rng_set_u(self, j - LL, sdget(u_ptr, j, rs), rs)
        in
            loop2(j + 1, rs)
        end

    val () = loop2(LL, rs)

    fnx loop_warm{j:nat | j <= 10} .<10-j>. (j: int(j), rs: &RngArena): void =
        if j >= 10 then
            ()
        else let
            val () = rng_double_get_array(self, u_ptr, KK + KK - 1, rs)
        in
            loop_warm(j + 1, rs)
        end

    val () = loop_warm(0, rs)
in
    ()
end

fn rng_double_set_seed(self: RIx, seed: lint, rs: &RngArena): void = let
    val u_ptr: BufIx = RNG_SCRATCH
    val ulp: double = (1.0 / 1073741824.0) / 4194304.0
    val seed_masked = g0int_mod_lint(seed, 1073741824L)
    val seed_dbl = g0int2float_lint_double(seed_masked + 2L)
    val ss_init: double = 2.0 * ulp * seed_dbl

    val () = seed_init_u(u_ptr, ss_init, ulp, rs)
    val () = seed_outer_loop(0, u_ptr, seed_masked, TT - 1, rs)
    val () = seed_copy_to_ran_u(self, u_ptr, rs)
    val () = mp_rng_set_arr_pos(self, RNG_NONE, rs)
in
    ()
end

fn rng_double_cycle(self: RIx, rs: &RngArena): double = let
    val () = rng_double_get_array(self, buf_of(self), QUALITY, rs)
    val () = mp_rng_set_buf(self, KK, ~1.0, rs)
    val () = mp_rng_set_arr_pos(self, 1, rs)
in
    mp_rng_get_buf(self, 0, rs)
end

// arr_pos saklanan bir int'tir (libmypaint: < 0 = tampon tuketildi, yoksa [1, KK] araliginda; KK'daki ~1.0
// nobetcisi okumayi orada durdurur). Okuma konumu bir kez [0, QUALITY) araligina ayristirilir; asan konum
// saklanan durum degismezinin ihlalidir (belirleyici durma).
fn next_live(r: RIx, rs: &RngArena): double = let
    val pos = mp_rng_get_arr_pos(r, rs)
in
    if pos < 0 then
        rng_double_cycle(r, rs)
    else let
        val @(ok, k) = ix_try(pos, QUALITY)
        val v = (if ok then mp_rng_get_buf(r, k, rs) else anth_die_dbl(DieContractViolation())): double
    in
        if v >= 0.0 then let
            val () = mp_rng_set_arr_pos(r, pos + 1, rs)
        in
            v
        end else
            rng_double_cycle(r, rs)
    end
end

// Tutamac tipli (aralik kaniti); yasama ise sahibin (brush.dats firca yuvasi) degismezidir: yuva rng'yi
// yalniz rng_double_new'den alir ve brush_destroy'da birakip RNG_NONE yapar. Olu yuvadan okuma bu
// degismezin ihlalidir: eski sessiz 0.0 yerine belirleyici durma.
implement rng_double_next(h, rs) =
    if arrayptr_get_at(rs.g_alive, h) != 0 then next_live(h, rs) else anth_die_dbl(DieContractViolation())

// Bos yuvayi arar (olcu: RNG_CAP - i); dolu ise tasarim ihlali (yuva sayisi BRUSH_CAP ile esittir).
fun find_slot{i:nat | i <= RNG_CAP} .<RNG_CAP-i>. (i: int(i), rs: &RngArena): RIx =
    if i < RNG_CAP then
        (if arrayptr_get_at(rs.g_alive, i) = 0 then i else find_slot(i + 1, rs))
    else
        anth_die_flat<RIx>(DieContractViolation())

implement rng_double_new(seed, rs) = let
    val r = find_slot(0, rs)
    val () = arrayptr_set_at(rs.g_alive, r, 1)
    val () = rng_double_set_seed(r, seed, rs)
in
    r
end

implement rng_double_free(h, rs) = (arrayptr_set_at(rs.g_alive, h, 0); arrayptr_set_at(rs.g_pos, h, RNG_NONE))

implement rand_gauss(h, rs) = let
    val s1 = rng_double_next(h, rs)
    val s2 = rng_double_next(h, rs)
    val s3 = rng_double_next(h, rs)
    val s4 = rng_double_next(h, rs)
    val sum = s1 + s2 + s3 + s4
    val res: double = sum * 1.73205080757 - 3.46410161514
in
    g0float2float_double_float(res)
end
