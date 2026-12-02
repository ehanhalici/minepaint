// src/draw_engine/rng.dats
// Knuth's Lagged Fibonacci Double RNG ported to native ATS2
// Durum dogrusal RngArena kaydindadir (rng.sats; sahibi firca arenasi); tutamac Ix(RNG_CAP), okuma konumu RngPos.
// Ham ptr, sinir hava kilidi ve olumcul dal yok: her indeks ve dongu siniri tipte kanitlidir.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"

staload "sys/libc.sats"
staload "draw_engine/rng.sats"

#define KK RNG_KK
#define LL 7
#define QUALITY 19
#define TT 7

#define RNG_NONE (~1)
#define RNG_BUFS 9
#define RNG_SCRATCH 8
// Ilk kullanimda kurulan uretecin tohumu (eski brush.dats jitter_rng: rng_double_new(1)).
#define RNG_SEED 1

// Tipli indeksler (prelude natLt(n) = [i:nat | i < n] int(i)).
typedef RIx = natLt(RNG_CAP)
typedef BufIx = natLt(RNG_BUFS)

// Durum (RngArena, rng.sats): g_u[h*10+i] (u), g_buf[b*19+i] (buf; b = h veya gecici RNG_SCRATCH), g_pos[h]
// (arr_pos). Ilk degerler eski dosya duzeyindeki tablolarla aynidir.
implement rng_arena_new() =
    @{
        g_alive = arrayptr_make_elt<bool>(i2sz(RNG_CAP), false),
        g_pos = arrayptr_make_elt<RngPos>(i2sz(RNG_CAP), RNG_NONE),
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
):<> [s:nat | s < RNG_U_SLOTS] int(s) = h * KK + i

fn buf_slot{h:nat | h < RNG_BUFS}{i:nat | i < QUALITY}(
    h: int(h),
    i: int(i)
):<> [s:nat | s < RNG_BUF_SLOTS] int(s) = h * QUALITY + i

// Erisim indeksleri tipte aralik icindedir: u icin [0, KK), buf icin [0, QUALITY). Knuth dongulerinin
// j - KK / j - LL / i - LL ofsetleri dongu niceleyicilerindeki sinirlarla derleme zamaninda kanitlanir.
typedef UIx = natLt(KK)
typedef QIx = natLt(QUALITY)

fn mp_rng_get_u(s: RIx, i: UIx, rs: &RngArena):<> double = arrayptr_get_at(rs.g_u, u_slot(s, i))

fn mp_rng_set_u(s: RIx, i: UIx, v: double, rs: &RngArena):<!wrt> void =
    arrayptr_set_at(rs.g_u, u_slot(s, i), v)

fn sdget(b: BufIx, i: QIx, rs: &RngArena):<> double = arrayptr_get_at(rs.g_buf, buf_slot(b, i))

fn sdset(b: BufIx, i: QIx, v: double, rs: &RngArena):<!wrt> void =
    arrayptr_set_at(rs.g_buf, buf_slot(b, i), v)

fn buf_of(s: RIx):<> BufIx = s

fn mp_rng_get_buf(s: RIx, i: QIx, rs: &RngArena):<> double = sdget(buf_of(s), i, rs)

fn mp_rng_set_buf(s: RIx, i: QIx, v: double, rs: &RngArena):<!wrt> void = sdset(buf_of(s), i, v, rs)

fn mp_rng_get_arr_pos(s: RIx, rs: &RngArena):<> RngPos = arrayptr_get_at(rs.g_pos, s)

fn mp_rng_set_arr_pos(s: RIx, v: RngPos, rs: &RngArena):<!wrt> void =
    arrayptr_set_at(rs.g_pos, s, v)

// Knuth mod_sum: (x + y) mod 1. Girdiler [0, 1) araligindadir (durum ve tohum adimlari), yani s in [0, 2):
// eski `s - (double)(int)s` ile bit bit ayni sonucu float->int donusumu (NaN/aralik disinda C'de tanimsiz)
// olmadan verir.
fn mod_sum(x: double, y: double):<> double = let
    val s = x + y
in
    if s >= 1.0 then s - 1.0 else s
end

// Tek mi: s != 2 * floor(s / 2) (half bolme yapar, tasmaz; toplam sinirli: s < 2^30).
fn is_odd{s:nat | s < 1073741824}(s: int(s)):<> bool = s != half(s) + half(s)

fun rng_copy_state{j:nat | j <= KK} .<KK-j>. (
    self: RIx,
    aa: BufIx,
    j: int(j),
    rs: &RngArena
):<!wrt> void =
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
):<!wrt> int(nn) =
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
):<!wrt> [r:int | KK <= r; r <= QUALITY + LL] int(r) =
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
):<!wrt> void =
    if i >= KK then
        ()
    else let
        val () = mp_rng_set_u(
            self,
            i,
            mod_sum(sdget(aa, j - KK, rs), mp_rng_get_u(self, i - LL, rs)),
            rs
        )
    in
        rng_refill_tail(self, aa, i + 1, j + 1, rs)
    end

// n: uretilecek sayi adedi (cagiranlarda sabit QUALITY ya da KK + KK - 1); tipte tasinir, yukseltme yok.
// n >= KK ise tampon [KK, n) araligi uzatilir ve sonraki indeks n'dir; degilse KK.
fn rng_extend_from{nn:nat | nn <= QUALITY}(
    aa: BufIx,
    n: int(nn),
    rs: &RngArena
):<!wrt> [j:int | KK <= j; j <= QUALITY] int(j) = if n >= KK then rng_extend(aa, KK, n, rs) else KK

fn rng_double_get_array{nn:nat | nn <= QUALITY}(
    self: RIx,
    aa: BufIx,
    n: int(nn),
    rs: &RngArena
):<!wrt> void = let
    val () = rng_copy_state(self, aa, 0, rs)
    val j_after2 = rng_extend_from(aa, n, rs)
    val j3 = rng_refill_head(self, aa, 0, j_after2, rs)
in
    rng_refill_tail(self, aa, LL, j3, rs)
end

fn seed_init_u(u_ptr: BufIx, ss_init: double, ulp: double, rs: &RngArena):<!wrt> void = let
    fnx loop_boot{j:nat | j <= KK} .<KK-j>. (j: int(j), ss: double, rs: &RngArena):<!wrt> void =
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

fn seed_square_and_fold(u_ptr: BufIx, rs: &RngArena):<!wrt> void = let
    fnx loop_sq{j:nat | j < KK} .<j>. (j: int(j), rs: &RngArena):<!wrt> void =
        if j > 0 then let
            val () = sdset(u_ptr, j + j, sdget(u_ptr, j, rs), rs)
            val () = sdset(u_ptr, j + j - 1, 0.0, rs)
        in
            loop_sq(j - 1, rs)
        end else
            ()

    val () = loop_sq(KK - 1, rs)

    fnx loop_fold{j:nat | j <= KK + KK - 2} .<j>. (j: int(j), rs: &RngArena):<!wrt> void =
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

fn seed_shift_odd(u_ptr: BufIx, rs: &RngArena):<!wrt> void = let
    fnx loop_shift{j:nat | j <= KK} .<j>. (j: int(j), rs: &RngArena):<!wrt> void =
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

fn seed_outer_step{s:nat | s < 1073741824}(u_ptr: BufIx, s: int(s), rs: &RngArena):<!wrt> void = let
    val () = seed_square_and_fold(u_ptr, rs)
in
    if is_odd(s) then seed_shift_odd(u_ptr, rs)
end

// Knuth ran_start dis dongusu: `for (s = seed, t = TT - 1; t; ) { ...; if (s) s >>= 1; else t--; }`. Sonlanma tipte:
// sozluk sirali olcu <s, t>; s > 0 iken s yarilanir (t ayni), s = 0 iken t azalir. Adim sayisi bit_uzunlugu(s) + t
// (tohum < 2^30 icin en cok 36); sayac/tavan yoktur.
fun seed_outer_loop{s,t:nat | s < 1073741824; t < TT} .<s,t>. (
    u_ptr: BufIx,
    s: int(s),
    t: int(t),
    rs: &RngArena
):<!wrt> void =
    if t > 0 then let
        val () = seed_outer_step(u_ptr, s, rs)
    in
        if s > 0 then
            seed_outer_loop(u_ptr, half(s), t, rs)
        else
            seed_outer_loop(u_ptr, s, t - 1, rs)
    end else
        ()

fn seed_copy_to_ran_u(self: RIx, u_ptr: BufIx, rs: &RngArena):<!wrt> void = let
    fnx loop1{j:nat | j <= LL} .<LL-j>. (j: int(j), rs: &RngArena):<!wrt> void =
        if j >= LL then
            ()
        else let
            val () = mp_rng_set_u(self, j + KK - LL, sdget(u_ptr, j, rs), rs)
        in
            loop1(j + 1, rs)
        end

    val () = loop1(0, rs)

    fnx loop2{j:int | LL <= j; j <= KK} .<KK-j>. (j: int(j), rs: &RngArena):<!wrt> void =
        if j >= KK then
            ()
        else let
            val () = mp_rng_set_u(self, j - LL, sdget(u_ptr, j, rs), rs)
        in
            loop2(j + 1, rs)
        end

    val () = loop2(LL, rs)

    fnx loop_warm{j:nat | j <= 10} .<10-j>. (j: int(j), rs: &RngArena):<!wrt> void =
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

// Tohum tipte [0, 2^30): Knuth'un `seed & (MM - 1)` maskesi kimliktir, tohum + 2 int'te tasamaz.
fn rng_double_set_seed{s:nat | s < 1073741824}(
    self: RIx,
    seed: int(s),
    rs: &RngArena
):<!wrt> void = let
    val u_ptr: BufIx = RNG_SCRATCH
    // ulp = 2^-52 = (1 / 2^30) / 2^22 (eski bolme ifadesi; iki bolme de kesindi). Kesin ondalik yazim: bolme yok,
    // ayni double (C ayristirmasi kesin degeri temsil eder).
    val ulp: double = 0.0000000000000002220446049250313080847263336181640625
    val seed_dbl = g0int2float_int_double(seed + 2)
    val ss_init: double = 2.0 * ulp * seed_dbl

    val () = seed_init_u(u_ptr, ss_init, ulp, rs)
    val () = seed_outer_loop(u_ptr, seed, TT - 1, rs)
    val () = seed_copy_to_ran_u(self, u_ptr, rs)
    val () = mp_rng_set_arr_pos(self, RNG_NONE, rs)
in
    ()
end

fn rng_double_cycle(self: RIx, rs: &RngArena):<!wrt> double = let
    val () = rng_double_get_array(self, buf_of(self), QUALITY, rs)
    val () = mp_rng_set_buf(self, KK, ~1.0, rs)
    val () = mp_rng_set_arr_pos(self, 1, rs)
in
    mp_rng_get_buf(self, 0, rs)
end

// Okuma konumu tipte [~1, KK] (RngPos). libmypaint ran_arr_next: `*ptr >= 0 ? *ptr++ : ran_arr_cycle()`;
// rng_double_cycle tamponun KK. elemanina ~1.0 nobetcisini yazar ve konumu 1 yapar, tampona baska yazan yoktur
// (tohumlama gecici RNG_SCRATCH tamponunu kullanir). Bu yuzden konum KK'ya ulastiginda okunacak deger nobetcidir ve
// sonuc yeni turdur: konum KK'da dogrudan tur uretilir (nobetci okunsa da ayni dal secilirdi).
fn next_live(r: RIx, rs: &RngArena):<!wrt> double = let
    val pos = mp_rng_get_arr_pos(r, rs)
in
    if pos < 0 then
        rng_double_cycle(r, rs)
    else if pos < KK then let
        val v = mp_rng_get_buf(r, pos, rs)
    in
        if v >= 0.0 then let
            val () = mp_rng_set_arr_pos(r, pos + 1, rs)
        in
            v
        end else
            rng_double_cycle(r, rs)
    end else
        rng_double_cycle(r, rs)
end

// Olu yuva (hic kurulmamis ya da birakilmis) ilk okumada tohum RNG_SEED ile kurulur: eski jitter_rng'nin
// "ilk kullanimda rng_double_new(1)" yolunun aynisi (yasama bayragi once, sonra tohum).
implement rng_double_next(h, rs) =
    if arrayptr_get_at(rs.g_alive, h) then
        next_live(h, rs)
    else let
        val () = arrayptr_set_at(rs.g_alive, h, true)
        val () = rng_double_set_seed(h, RNG_SEED, rs)
    in
        next_live(h, rs)
    end

implement rng_double_free(h, rs) =
    (arrayptr_set_at(rs.g_alive, h, false); arrayptr_set_at(rs.g_pos, h, RNG_NONE))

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
