// src/draw_engine/rng.dats
// Knuth's Lagged Fibonacci Double RNG ported to native ATS2
// E.3: durum tipli `arrayref` arenasindadir; tutamac Ix(RNG_CAP). Ham ptr ve sinir hava kilidi yok.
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
#define RNG_U_SLOTS 80
#define RNG_BUF_SLOTS 171

typedef RIx = Ix(RNG_CAP)
typedef BufIx = Ix(RNG_BUFS)

// Durum: g_u[h*10+i] (u), g_buf[b*19+i] (buf; b = h veya gecici RNG_SCRATCH), g_pos[h] (arr_pos).
val g_alive = arrayref_make_elt<int>(i2sz(RNG_CAP), 0)
val g_pos = arrayref_make_elt<int>(i2sz(RNG_CAP), RNG_NONE)
val g_u = arrayref_make_elt<double>(i2sz(RNG_U_SLOTS), 0.0)
val g_buf = arrayref_make_elt<double>(i2sz(RNG_BUF_SLOTS), 0.0)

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

fn mp_rng_get_u(s: RIx, i: UIx): double = g_u[u_slot(s, i)]

fn mp_rng_set_u(s: RIx, i: UIx, v: double): void = g_u[u_slot(s, i)] := v

fn sdget(b: BufIx, i: QIx): double = g_buf[buf_slot(b, i)]

fn sdset(b: BufIx, i: QIx, v: double): void = g_buf[buf_slot(b, i)] := v

fn buf_of(s: RIx): BufIx = s

fn mp_rng_get_buf(s: RIx, i: QIx): double = sdget(buf_of(s), i)

fn mp_rng_set_buf(s: RIx, i: QIx, v: double): void = sdset(buf_of(s), i, v)

fn mp_rng_get_arr_pos(s: RIx): int = g_pos[s]

fn mp_rng_set_arr_pos(s: RIx, v: int): void = g_pos[s] := v

// Knuth mod_sum: (x + y) mod 1. Girdiler [0, 1) araligindadir (durum ve tohum adimlari), yani s in [0, 2):
// eski `s - (double)(int)s` ile bit bit ayni sonucu float->int donusumu (NaN/aralik disinda C'de tanimsiz)
// olmadan verir.
fn mod_sum(x: double, y: double): double = let
    val s = x + y
in
    if s >= 1.0 then s - 1.0 else s
end

fn is_odd(s: lint): bool = g0int_mod_lint(s, 2L) != 0L

fun rng_copy_state{j:nat | j <= KK} .<KK-j>. (self: RIx, aa: BufIx, j: int(j)): void =
    if j >= KK then
        ()
    else let
        val () = sdset(aa, j, mp_rng_get_u(self, j))
    in
        rng_copy_state(self, aa, j + 1)
    end

fun rng_extend{nn:int | nn <= QUALITY}{j:int | KK <= j; j <= nn} .<nn-j>. (
    aa: BufIx,
    j: int(j),
    n_ix: int(nn)
): int(nn) =
    if j < n_ix then let
        val () = sdset(aa, j, mod_sum(sdget(aa, j - KK), sdget(aa, j - LL)))
    in
        rng_extend(aa, j + 1, n_ix)
    end else
        j

fun rng_refill_head{i:nat | i <= LL}{j:int | KK <= j; j <= QUALITY + i} .<LL-i>. (
    self: RIx,
    aa: BufIx,
    i: int(i),
    j: int(j)
): [r:int | KK <= r; r <= QUALITY + LL] int(r) =
    if i >= LL then
        j
    else let
        val () = mp_rng_set_u(self, i, mod_sum(sdget(aa, j - KK), sdget(aa, j - LL)))
    in
        rng_refill_head(self, aa, i + 1, j + 1)
    end

fun rng_refill_tail{i:int | LL <= i; i <= KK}{j:int | KK <= j; j <= QUALITY + i} .<KK-i>. (
    self: RIx,
    aa: BufIx,
    i: int(i),
    j: int(j)
): void =
    if i >= KK then
        ()
    else let
        val () = mp_rng_set_u(self, i, mod_sum(sdget(aa, j - KK), mp_rng_get_u(self, i - LL)))
    in
        rng_refill_tail(self, aa, i + 1, j + 1)
    end

// n: uretilecek sayi adedi (cagiranlarda sabit QUALITY ya da KK + KK - 1); tipte tasinir, yukseltme yok.
// n >= KK ise tampon [KK, n) araligi uzatilir ve sonraki indeks n'dir; degilse KK.
fn rng_extend_from{nn:nat | nn <= QUALITY}(aa: BufIx, n: int(nn)): [j:int | KK <= j; j <= QUALITY] int(j) =
    if n >= KK then rng_extend(aa, KK, n) else KK

fn rng_double_get_array{nn:nat | nn <= QUALITY}(self: RIx, aa: BufIx, n: int(nn)): void = let
    val () = rng_copy_state(self, aa, 0)
    val j_after2 = rng_extend_from(aa, n)
    val j3 = rng_refill_head(self, aa, 0, j_after2)
in
    rng_refill_tail(self, aa, LL, j3)
end

fn seed_init_u(u_ptr: BufIx, ss_init: double, ulp: double): void = let
    fnx loop_boot{j:nat | j <= KK} .<KK-j>. (j: int(j), ss: double): void =
        if j >= KK then
            ()
        else let
            val () = sdset(u_ptr, j, ss)
            val ss2 = ss + ss
            val ss_next =
                if ss2 >= 1.0 then
                    ss2 - (1.0 - 2.0 * ulp)
                else
                    ss2
        in
            loop_boot(j + 1, ss_next)
        end

    val () = loop_boot(0, ss_init)
    val () = sdset(u_ptr, 1, sdget(u_ptr, 1) + ulp)
in
    ()
end

fn seed_square_and_fold(u_ptr: BufIx): void = let
    fnx loop_sq{j:nat | j < KK} .<j>. (j: int(j)): void =
        if j > 0 then let
            val () = sdset(u_ptr, j + j, sdget(u_ptr, j))
            val () = sdset(u_ptr, j + j - 1, 0.0)
        in
            loop_sq(j - 1)
        end else
            ()

    val () = loop_sq(KK - 1)

    fnx loop_fold{j:nat | j <= KK + KK - 2} .<j>. (j: int(j)): void =
        if j >= KK then let
            val uj = sdget(u_ptr, j)
            val () = sdset(u_ptr, j - (KK - LL), mod_sum(sdget(u_ptr, j - (KK - LL)), uj))
            val () = sdset(u_ptr, j - KK, mod_sum(sdget(u_ptr, j - KK), uj))
        in
            loop_fold(j - 1)
        end else
            ()

    val () = loop_fold(KK + KK - 2)
in
    ()
end

fn seed_shift_odd(u_ptr: BufIx): void = let
    fnx loop_shift{j:nat | j <= KK} .<j>. (j: int(j)): void =
        if j > 0 then let
            val () = sdset(u_ptr, j, sdget(u_ptr, j - 1))
        in
            loop_shift(j - 1)
        end else
            ()

    val () = loop_shift(KK)
    val ukk = sdget(u_ptr, KK)
    val () = sdset(u_ptr, 0, ukk)
    val () = sdset(u_ptr, LL, mod_sum(sdget(u_ptr, LL), ukk))
in
    ()
end

fn seed_outer_step(u_ptr: BufIx, s: lint, t: int): @(lint, int) = let
    val () = seed_square_and_fold(u_ptr)
    val () = if is_odd(s) then seed_shift_odd(u_ptr)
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
    t: int
): void =
    if t > 0 then
        if i < SEED_STEPS then let
            val @(s_next, t_next) = seed_outer_step(u_ptr, s, t)
        in
            seed_outer_loop(i + 1, u_ptr, s_next, t_next)
        end else
            anth_die_void(DieContractViolation())
    else
        ()

fn seed_copy_to_ran_u(self: RIx, u_ptr: BufIx): void = let
    fnx loop1{j:nat | j <= LL} .<LL-j>. (j: int(j)): void =
        if j >= LL then
            ()
        else let
            val () = mp_rng_set_u(self, j + KK - LL, sdget(u_ptr, j))
        in
            loop1(j + 1)
        end

    val () = loop1(0)

    fnx loop2{j:int | LL <= j; j <= KK} .<KK-j>. (j: int(j)): void =
        if j >= KK then
            ()
        else let
            val () = mp_rng_set_u(self, j - LL, sdget(u_ptr, j))
        in
            loop2(j + 1)
        end

    val () = loop2(LL)

    fnx loop_warm{j:nat | j <= 10} .<10-j>. (j: int(j)): void =
        if j >= 10 then
            ()
        else let
            val () = rng_double_get_array(self, u_ptr, KK + KK - 1)
        in
            loop_warm(j + 1)
        end

    val () = loop_warm(0)
in
    ()
end

fn rng_double_set_seed(self: RIx, seed: lint): void = let
    val u_ptr: BufIx = RNG_SCRATCH
    val ulp: double = (1.0 / 1073741824.0) / 4194304.0
    val seed_masked = g0int_mod_lint(seed, 1073741824L)
    val seed_dbl = g0int2float_lint_double(seed_masked + 2L)
    val ss_init: double = 2.0 * ulp * seed_dbl

    val () = seed_init_u(u_ptr, ss_init, ulp)
    val () = seed_outer_loop(0, u_ptr, seed_masked, TT - 1)
    val () = seed_copy_to_ran_u(self, u_ptr)
    val () = mp_rng_set_arr_pos(self, RNG_NONE)
in
    ()
end

fn rng_double_cycle(self: RIx): double = let
    val () = rng_double_get_array(self, buf_of(self), QUALITY)
    val () = mp_rng_set_buf(self, KK, ~1.0)
    val () = mp_rng_set_arr_pos(self, 1)
in
    mp_rng_get_buf(self, 0)
end

// arr_pos saklanan bir int'tir (libmypaint: < 0 = tampon tuketildi, yoksa [1, KK] araliginda; KK'daki ~1.0
// nobetcisi okumayi orada durdurur). Okuma konumu bir kez [0, QUALITY) araligina ayristirilir; asan konum
// saklanan durum degismezinin ihlalidir (belirleyici durma).
fn next_live(r: RIx): double = let
    val pos = mp_rng_get_arr_pos(r)
in
    if pos < 0 then
        rng_double_cycle(r)
    else let
        val @(ok, k) = ix_try(pos, QUALITY)
        val v = (if ok then mp_rng_get_buf(r, k) else anth_die_dbl(DieContractViolation())): double
    in
        if v >= 0.0 then let
            val () = mp_rng_set_arr_pos(r, pos + 1)
        in
            v
        end else
            rng_double_cycle(r)
    end
end

// Tutamac tipli (aralik kaniti); yasama ise sahibin (brush.dats firca yuvasi) degismezidir: yuva rng'yi
// yalniz rng_double_new'den alir ve brush_destroy'da birakip RNG_NONE yapar. Olu yuvadan okuma bu
// degismezin ihlalidir: eski sessiz 0.0 yerine belirleyici durma.
implement rng_double_next(h) =
    if g_alive[h] != 0 then next_live(h) else anth_die_dbl(DieContractViolation())

// Bos yuvayi arar (olcu: RNG_CAP - i); dolu ise tasarim ihlali (yuva sayisi BRUSH_CAP ile esittir).
fun find_slot{i:nat | i <= RNG_CAP} .<RNG_CAP-i>. (i: int(i)): RIx =
    if i < RNG_CAP then
        (if g_alive[i] = 0 then i else find_slot(i + 1))
    else
        anth_die_flat<RIx>(DieContractViolation())

implement rng_double_new(seed) = let
    val r = find_slot(0)
    val () = g_alive[r] := 1
    val () = rng_double_set_seed(r, seed)
in
    r
end

implement rng_double_free(h) = (g_alive[h] := 0; g_pos[h] := RNG_NONE)

implement rand_gauss(h) = let
    val s1 = rng_double_next(h)
    val s2 = rng_double_next(h)
    val s3 = rng_double_next(h)
    val s4 = rng_double_next(h)
    val sum = s1 + s2 + s3 + s4
    val res: double = sum * 1.73205080757 - 3.46410161514
in
    g0float2float_double_float(res)
end
