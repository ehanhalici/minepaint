// src/sys/nzfloat.sats
// Kayan sayi on kosullari INSA YOLUYLA (ATS statikleri float degerini bilmez): bolen, yaricap, yakinlastirma ve
// kaydirici araligi bu soyut tipte tasinir; tipin TEK gerceklemesi (assume) ve tek kurucu kumesi
// sys/nzfloat.dats'tadir. Kurucular yeni bir float islemi EKLEMEZ: kod tabaninda zaten var olan karsilastirma/kirpma
// ifadesinin aynisini (ayni islem, ayni sira, ayni literal) sahip dosyada yapar ve sonucun olgusunu tipe yazar.
//
// NzF(s) degismezi (x: tasidigi float; "ya da NaN" her sinifta gecerlidir, cunku mevcut korumalar NaN'i ayirmaz ve
// cikti bit bit ayni kalmalidir):
//   s >= 0 : x != +-0              (negatif, +-inf ya da NaN olabilir)        -> bolen olarak sifira bolme yok
//   s >= 1 : ayrica ~(x <= 0)       yani x > 0 ya da NaN                       -> PosF
//   s >= 2 : ayrica ~(x < 1)        yani x >= 1 ya da NaN
//   s = ~1 : 0 <= x <= 1 (IEEE karsilastirmasi; -0 dahil) ya da NaN  -> UnitF; BOLEN DEGILDIR (nzf_div s >= 0
//            ister, ~1 sinifi sifir icerir: tests/negative/float_unit_divisor.dats)
//   s = ~2 : x >= 0 (IEEE karsilastirmasi; -0 dahil) ya da NaN        -> NnF; bolen degildir (sifir icerir)
// Dayanilan IEEE-754 olgulari (binary32, en yakina yuvarlama, alt normal sayilar acik: derlemede -ffast-math /
// FTZ / DAZ yoktur): (a) sonlu x != y ise x - y != 0 (kademeli alttan tasma); (b) x > y ise x - y > 0;
// (c) yuvarlama monotondur; (d) a >= 0 ve b >= 0 ise a*b >= +0 ya da NaN (0*inf); (e) 1 + (>= +0) >= 1.
// NaN'a bolme NaN uretir, sifira bolme degildir; NaN'in float->int donusumundeki riski PX05 ayrica listeler.
//
// FLit(n, d): kod tabaninda kullanilan ondalik literallerin KAPALI tablosu; statik indeks literalin TAM degeridir
// (n / d, d > 0). Pozitiflik ve sira statik kisittir (cozucu). Literal metni <-> (n, d) baglantisini ve binary32
// yuvarlamasinin sirayi koruyup 0/1'i gecmedigini kural kapisi denetler (scripts/check_rules.py G03f): her kolun
// ondalik metni tam olarak n/d'dir; tablodaki degerler (0 ve 1 dahil) binary32'de kesin artan siradadir.

datatype FLit(int,int) =
    | FL_m2(~2, 1) of ()
    | FL_m1_8(~18, 10) of ()
    | FL_0(0, 1) of ()
    | FL_1e_6(1, 1000000) of ()
    | FL_1e_5(1, 100000) of ()
    | FL_1e_4(1, 10000) of ()
    | FL_0_001(1, 1000) of ()
    | FL_0_01(1, 100) of ()
    | FL_0_02(2, 100) of ()
    | FL_0_2(2, 10) of ()
    | FL_0_3(3, 10) of ()
    | FL_1(1, 1) of ()
    | FL_1_8(18, 10) of ()
    | FL_2(2, 1) of ()
    | FL_3_14159265(314159265, 100000000) of ()
    | FL_6(6, 1) of ()
    | FL_10(10, 1) of ()
    | FL_16(16, 1) of ()
    | FL_25(25, 1) of ()
    | FL_36(36, 1) of ()
    | FL_45(45, 1) of ()
    | FL_50(50, 1) of ()
    | FL_360(360, 1) of ()
    | FL_1000(1000, 1) of ()
    | FL_1024(1024, 1) of ()
    | FL_1000000(1000000, 1) of ()

// Literalin float degeri (kapsamli case+; ayni literal metni, yeni islem yok).
fun flit_val{n,d:int}(l: FLit(n, d)):<> float

abst@ype NzF(s:int) = float
typedef PosF = [s:int | s >= 1] NzF(s)
// Birim aralik [0, 1] (ya da NaN): libmypaint'in sertlik/renk kirpmasi; ayri sinif, bolen olamaz.
typedef UnitF = NzF(~1)
// Negatif olmayan (ya da NaN): libmypaint'in "tanimca negatif olamayan nicelik" kirpmasi (dab sayisi, hiz, opaklik,
// sertlik, basinc); ayri sinif, bolen olamaz.
typedef NnF = NzF(~2)

// Okuma ve bolme (bolen tipte sifir degil). Kayan bolmenin TEK yeri bu sahiptir: baska birimin uretilen C'sinde
// float/double bolme yoktur (scripts/check_tailcall.py T004; tests/tailcall_fixtures/intop_fdiv_bad.dats ve
// intop_unproved_float_div.dats bunun negatif fiksturleridir).
fun nzf_val{s:int}(x: NzF(s)):<> float
fun nzf_div{s:nat}(a: float, b: NzF(s)):<> float
// Pozitif literal double bolen: `a / <literal>` (double; literal metni flit_val kolunun `f` soneksiz halidir, G03f).
// Pozitif ondalik literal double'a yuvarlaninca pozitif kalir (degerler alttan tasma sinirindan cok buyuk).
fun dlit_div{n,d:pos}(a: double, l: FLit(n, d)):<> double

// Double aralik bolmesi (xi2 basinc normalizasyonu `if range <= 0 then 1 else range` korumasi): bolenin sinifi
// sahipte karsilastirmayla kurulur ve kol olarak doner. RangeNonPos: range <= 0, bolen 1.0 (sonuc num / 1.0);
// RangePos: range > 0, bolen range; RangeNaN: iki karsilastirma da yanlis (range NaN), bolen range (NaN, sifir
// degil; sonuc NaN, bugunku bitlerle ayni: num / range). Uc kol da sifira bolmez.
datatype DRange =
    | RangePos of ()
    | RangeNonPos of ()
    | RangeNaN of ()

fun dbl_range_div(num: double, range: double):<> @(DRange, double)
// `num / den`, den >= 1 sahipte karsilastirmayla kurulur: den >= 1 degilse (NaN dahil) bolen 1.0 (sonuc num / 1.0 = num).
// sys/fmath powf dogru yuvarlama yolu (bolen x + 1 ya da x + 2, x in [1, 2): her zaman >= 2; ikinci kol ulasilmaz).
fun dbl_div_ge1(num: double, den: double):<> double

// --- Kurucular: her biri cagiran yerde bugun yazili olan ifadenin aynisidir ---
// Pozitif literal (n > 0).
fun posf_lit{n,d:pos}(l: FLit(n, d)):<> NzF(1)
// Statik pozitif tamsayinin float'i: `g0int2float_int_float(n)` (cagri yerlerindeki i2f / g0int2float ile ayni C
// donusumu). 1 <= n <= 2^24: donusum kesindir (binary32 24 bit anlamli), sonuc tam n >= 1 (NaN olamaz).
fun posf_of_pos{n:pos | n <= 16777216}(n: int(n)):<> NzF(2)
// `if x < lo then lo else x` (lo > 0).
fun posf_floor{n,d:pos}(x: float, lo: FLit(n, d)):<> NzF(1)
// `if x < 1.0f then 1.0f else x`.
fun geone_floor(x: float):<> NzF(2)
// `if x > hi then hi else x` (x pozitif, hi > 0).
fun posf_cap{s:int | s >= 1}{n,d:pos}(x: NzF(s), hi: FLit(n, d)):<> NzF(1)
// `if x < lo then lo else if x > hi then hi else x` (lo > 0, hi > 0).
fun posf_clamp{n1,d1,n2,d2:pos}(x: float, lo: FLit(n1, d1), hi: FLit(n2, d2)):<> NzF(1)
// `hi - lo` (lo < hi; tam deger sirasi statik, binary32 sirasi G03f).
fun posf_span{n1,n2:int}{d1,d2:pos | n1 * d2 < n2 * d1}(
    lo: FLit(n1, d1),
    hi: FLit(n2, d2)
):<> NzF(1)
// `1.0f + a * (x - 1.0f)` (a > 0, x >= 1): sonuc >= 1 ya da NaN.
fun geone_affine{s1,s2:int | s1 >= 1; s2 >= 2}(a: NzF(s1), x: NzF(s2)):<> NzF(2)
// `if x < 0.0f then 0.0f else if x > 1.0f then 1.0f else x` (libmypaint birim kirpmasi; motor tanimi).
fun unitf_clamp(x: float):<> UnitF
// `if x < 0.0f then 0.0f else x` (libmypaint negatif olmayan nicelik kirpmasi; motor tanimi).
fun nnf_floor0(x: float):<> NnF
// `1.0f - h` (0 <= h <= 1 ya da NaN): 0 <= 1 - h <= 1 (uc noktalar kesin, yuvarlama monoton; h = -0 -> 1) ya da NaN.
fun unitf_compl(h: UnitF):<> UnitF
// `1.0f / d` (d >= 1 ya da NaN; +inf dahil): 0 <= 1 / d <= 1 (1 / 1 = 1 kesin, pozitif bolum, yuvarlama monoton; d = +inf
// -> +0) ya da NaN. Bolen tipte sifir degil (s >= 2).
fun unitf_recip{s:int | s >= 2}(d: NzF(s)):<> UnitF
// `fm_fabsf(x)` (sys/fmath.dats govdesi `if x <= 0 then 0 - x else x`): degismez govdenin karsilastirmasiyla kurulur:
// x <= 0 kolunda 0 - x >= +0 (-0 -> +0, -inf -> +inf, olgu (c)); diger kolda ~(x <= 0), yani x > 0 ya da NaN.
fun nnf_abs(x: float):<> NnF
// `l + x` (l > 0 literal, x >= 0 ya da NaN): sonuc >= l > 0 ya da NaN (olgu (c); +inf + l = +inf).
fun posf_lit_plus{n,d:pos}(l: FLit(n, d), x: NnF):<> NzF(1)
// `a / b` (a > 0, b > 0, ikisi de NaN olabilir): bolum isareti pozitiftir, yuvarlama monotondur (olgu (c)): sonuc >= +0
// (alttan tasmada +0, a sonlu / b = +inf ise +0) ya da NaN (inf / inf, NaN). Bolen tipte sifir degil (s2 >= 1).
fun posf_ratio{s1,s2:int | s1 >= 1; s2 >= 1}(a: NzF(s1), b: NzF(s2)):<> NnF
// Anti-alias en iyi yaricapi `r - ((1.0f - h) * r) / 2.0f` (r > 0, 0 <= h <= 1): sonuc >= r/2 > 0 ya da NaN.
fun posf_aa_opt{s:int | s >= 1}(r: NzF(s), h: UnitF):<> NzF(1)
// `@(m / 2.0f, a + m / 2.0f)` (a > 0, m > 0): ikinci bilesen >= a > 0 ya da NaN (m/2 >= +0, olgu (c)).
fun posf_plus_half{s1,s2:int | s1 >= 1; s2 >= 1}(a: NzF(s1), m: NzF(s2)):<> @(float, NzF(1))

// --- Kayan -> tamsayi: TEK sahip (C float->int donusumu yalniz bu dosyada). Koruma ve donusum ayni govdededir:
// donusum yalniz koruma karsilastirmasinin dogru kolunda yapilir (tanimli: sonlu ve araliktaki deger), sonucun araligi
// donus tipindedir; cagiran ikisini ayiramaz. m, hi <= 2^24: tamsayi sinir float'ta kesin temsil edilir.
// Aralik reti: -m <= x <= m ise @(true, trunc(x)) (tipte [-m, m]); NaN / sonsuz / aralik disi @(false, 0).
fun float_trunc_try{m:nat | m <= 16777216}(
    x: float,
    m: int(m)
):<> @(bool, [k:int | ~m <= k; k <= m] int(k))
// Taban (floor) donusumu: floorf(x) sonlu ve -m <= floorf(x) <= m ise @(true, floor(x)) (tipte [-m, m]; negatif kesirde
// sifirdan UZAGA, yani -0.5 -> -1); NaN / sonsuz / aralik disi @(false, 0). Donusum fm_floorf sonucu uzerindedir
// (sys/fmath.sats; libm floorf ile tum girdilerde bit bit ayni). m <= 2^30 + 1024 (1073742848; float'ta kesin): her tamsayi sinir float'ta en cok bu degere yuvarlanir, yani
// donusum int araligindadir ve kabul <-> floor(x) in [-m, m] kesindir (en yakina yuvarlama monotondur).
fun float_floor_try{m:nat | m <= 1073742848}(
    x: float,
    m: int(m)
):<> @(bool, [k:int | ~m <= k; k <= m] int(k))
// Doyurmali taban: bool = "NaN degil". NaN -> @(false, 0); floor(x) < -m (-inf dahil) -> @(true, -m); floor(x) > m (+inf dahil)
// -> @(true, m); degilse @(true, floor(x)). Sonuc tipte [-m, m]; float_floor_try ile ayni sinir ve donusum kosulu.
fun float_floor_sat{m:nat | m <= 1073742848}(
    x: float,
    m: int(m)
):<> @(bool, [k:int | ~m <= k; k <= m] int(k))
// Doyurmali kesme: 0 <= x < hi ise trunc(x); x >= hi ise hi; x < 0 ya da NaN ise 0. Sonuc tipte [0, hi].
fun float_trunc_sat{hi:pos | hi <= 16777216}(x: float, hi: int(hi)):<> natLte(hi)

// Koruma kurucu: @(karsilastirmanin sonucu, deger). Karsilastirma cagiranin bugunku korumasidir; deger yalniz
// tipin olgusunu kuran kolda x'tir, diger kolda (kullanilmamasi gereken) pozitif literal 1'dir (ix_try kalibi).
// `x > k` (k >= 0): true kolunda x > k >= 0.
fun posf_gt_test{n:nat}{d:pos}(x: float, k: FLit(n, d)):<> @(bool, NzF(1))
// `x <= k` (k >= 0): false kolunda ~(x <= k), yani x > k >= 0 ya da NaN.
fun posf_le_test{n:nat}{d:pos}(x: float, k: FLit(n, d)):<> @(bool, NzF(1))
// `x < k` (k > 0): false kolunda ~(x < k), yani x >= k > 0 ya da NaN.
fun posf_lt_test{n,d:pos}(x: float, k: FLit(n, d)):<> @(bool, NzF(1))
// `x = 0.0f`: false kolunda x != +-0 (ya da NaN).
fun nzf_eq0_test(x: float):<> @(bool, NzF(0))
// `x0 = x1`: false kolunda x1 - x0 != +-0 (olgu (a); NaN girdide NaN).
fun nzf_diff_test(x1: float, x0: float):<> @(bool, NzF(0))
