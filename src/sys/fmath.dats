// src/sys/fmath.dats
// Matematik islevlerinin gerceklemesi (yuz: sys/fmath.sats). Hedef MATEMATIKSEL DOGRULUK: her islev, alaninda gercek
// degerin en yakina-cifte yuvarlanmis binary32'sini verir (libm referans degildir; tests/fmath MPFR'a karsi denetler).
// fm_expf, fm_logf: CORE-MATH projesinden (https://core-math.gitlabpages.inria.fr/, MIT; tam metin ve telif satirlari
//   THIRD_PARTY_NOTICES) tasinmistir: binary32/exp/expf.c (c) 2023-2025 Alexei Sibidanov, binary32/log/logf.c
//   (c) 2023-2026 Alexei Sibidanov ve Paul Zimmermann.
// powf_unit (dogru yuvarlama DEGIL, sadik: < 1 ulp; ikisinin double hizli yolu exp(e log b)), fm_hypotf (fma'siz kesin
//   TwoSum + izgara sinamasi), fm_fmodf (kesin uzun bolme), fm_floorf, fm_fabsf: port degil, kanit yorumlarda.
// Bit kopyasi yoktur: CORE-MATH'in tamsayi okumalari yerine us ve anlamli 2'nin kuvvetleriyle kesin olcekleme
// (fx_frexp), 2^n kesin tablo carpimi (pow2i), tablo indeksleri nzfloat'in tek float -> int sahibiyle (float_trunc_try),
// "dusuk 28 bit sifir" sinamalari Veltkamp izgarasiyla (grid25) yapilir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/nzfloat.sats"
staload "sys/fmath.sats"

// Derleyici yerlesigi: -fno-math-errno (cmake/c_sysflags.txt) altinda libm geri donusu olmadan tek vsqrtss komutu.
extern fun mp_sqrtf(x: float):<> float = "mac#__builtin_sqrtf"
extern fun mp_sqrt(x: double):<> double = "mac#__builtin_sqrt"

implement fm_sqrtf(x) = mp_sqrtf(x)

// x <= 0 -> 0 - x (-0 -> +0, -inf -> +inf; 0 - x kesin), degilse x (> 0 ya da NaN). Sonuc NaN degilse tam |x|.
implement fm_fabsf(x) = if x <= 0.0f then 0.0f - x else x

// |x| < 2^23 ve x != 0: x + 2^23 (ya da x - 2^23) [2^23, 2^24) araliginda, adim 1: en yakin tamsayiya yuvarlanir;
// geri cikarma kesindir. Yuvarlama yukari gittiyse 1 eksilt. Negatif sonuc en cok -1'dir (-0 uretilmez); (0, 1)
// araligi +0 verir. -0 / +0, |x| >= 2^23 ve +-inf oldugu gibi doner; NaN x + x ile sessizlesir (yuk ve isaret korunur).
implement fm_floorf(x) =
    if x != x then
        x + x
    else if x = 0.0f then
        x
    else if x >= 8388608.0f then
        x
    else if x <= ~8388608.0f then
        x
    else if x > 0.0f then let
        val t = (x + 8388608.0f) - 8388608.0f
    in
        if t > x then t - 1.0f else t
    end else let
        val t = (x - 8388608.0f) + 8388608.0f
    in
        if t > x then t - 1.0f else t
    end

// 2^(16 (j - 10)), j < 20 (kesin double).
fn pow2_16{j:nat | j < 20}(j: int(j)):<> double =
    case+ j of
    | 0 => 0.00000000000000000000000000000000000000000000000068422776578360209
    | 1 => 0.000000000000000000000000000000000000000000044841550858394146
    | 2 => 0.0000000000000000000000000000000000000029387358770557188
    | 3 => 0.00000000000000000000000000000000019259299443872359
    | 4 => 0.000000000000000000000000000012621774483536189
    | 5 => 0.00000000000000000000000082718061255302767
    | 6 => 0.000000000000000000054210108624275222
    | 7 => 0.0000000000000035527136788005009
    | 8 => 0.00000000023283064365386963
    | 9 => 0.0000152587890625
    | 10 => 1.0
    | 11 => 65536.0
    | 12 => 4294967296.0
    | 13 => 281474976710656.0
    | 14 => 18446744073709551616.0
    | 15 => 1208925819614629174706176.0
    | 16 => 79228162514264337593543950336.0
    | 17 => 5192296858534827628530496329220096.0
    | 18 => 340282366920938463463374607431768211456.0
    | _j => 22300745198530623141535718272648361505980416.0

// 2^b, b < 16 (kesin double).
fn pow2_lo{b:nat | b < 16}(b: int(b)):<> double =
    case+ b of
    | 0 => 1.0
    | 1 => 2.0
    | 2 => 4.0
    | 3 => 8.0
    | 4 => 16.0
    | 5 => 32.0
    | 6 => 64.0
    | 7 => 128.0
    | 8 => 256.0
    | 9 => 512.0
    | 10 => 1024.0
    | 11 => 2048.0
    | 12 => 4096.0
    | 13 => 8192.0
    | 14 => 16384.0
    | _b => 32768.0

// 2^n, -160 <= n <= 159 (kesin double): n + 160 = 16 a + b.
fn pow2i{n:int | ~160 <= n; n <= 159}(n: int(n)):<> double = let
    val np = n + 160
in
    pow2_16(np / 16) * pow2_lo(np mod 16)
end

// v >= 2^s ise v 2^-s, e + s (kesin).
fn fx_up(v: double, e: double, thr: double, mul: double, s: double):<> @(double, double) =
    if v >= thr then @(v * mul, e + s) else @(v, e)

// v < 2^(1 - s) ise v 2^s, e - s (kesin).
fn fx_dn(v: double, e: double, thr: double, mul: double, s: double):<> @(double, double) =
    if v < thr then @(v * mul, e - s) else @(v, e)

// 2^-149 <= v < 2^128 (pozitif sonlu float'in double'i) icin @(t, e): v = t 2^e, 1 <= t < 2, e tamsayi double
// (-149 <= e <= 127). Ac gozlu ikili arama: yukari 64..1 (en cok 127), asagi 128..1 (en cok 255); carpimlar 2'nin
// kuvvetiyle, kesin. CORE-MATH'in us/anlamli bit alanlarinin aritmetik karsiligi (alt normaller ayni yoldan).
fn fx_frexp(v: double):<> @(double, double) =
    if v >= 1.0 then let
        val @(v1, e1) =
            fx_up(v, 0.0, 18446744073709551616.0, 0.0000000000000000000542101086242752217, 64.0)
        val @(v2, e2) = fx_up(v1, e1, 4294967296.0, 0.00000000023283064365386963, 32.0)
        val @(v3, e3) = fx_up(v2, e2, 65536.0, 0.0000152587890625, 16.0)
        val @(v4, e4) = fx_up(v3, e3, 256.0, 0.00390625, 8.0)
        val @(v5, e5) = fx_up(v4, e4, 16.0, 0.0625, 4.0)
        val @(v6, e6) = fx_up(v5, e5, 4.0, 0.25, 2.0)
    in
        fx_up(v6, e6, 2.0, 0.5, 1.0)
    end else let
        val @(v1, e1) = fx_dn(
            v,
            0.0,
            0.000000000000000000000000000000000000005877471754111438,
            340282366920938463463374607431768211456.0,
            128.0
        )
        val @(v2, e2) =
            fx_dn(v1, e1, 0.00000000000000000010842021724855044, 18446744073709551616.0, 64.0)
        val @(v3, e3) = fx_dn(v2, e2, 0.0000000004656612873077393, 4294967296.0, 32.0)
        val @(v4, e4) = fx_dn(v3, e3, 0.000030517578125, 65536.0, 16.0)
        val @(v5, e5) = fx_dn(v4, e4, 0.0078125, 256.0, 8.0)
        val @(v6, e6) = fx_dn(v5, e5, 0.125, 16.0, 4.0)
        val @(v7, e7) = fx_dn(v6, e6, 0.5, 4.0, 2.0)
    in
        fx_dn(v7, e7, 1.0, 2.0, 1.0)
    end

// r'nin en yakin "25 bitlik izgara" noktasi (float'lar ve float orta noktalari; |r| < 2^129): |r| >= 2^-126 Veltkamp
// bolmesi (c = 2^28 + 1; Boldo: r'nin 25 bite en yakin yuvarlamasi), |r| < 2^-126 alt normal izgara 2^-150
// ((r + 1.5 2^-98) - 1.5 2^-98; Sterbenz). Normal double r icin grid25(r) = r <-> r'nin dusuk 28 anlamli biti sifir.
fn grid25(r: double):<> double =
    if (r < 0.000000000000000000000000000000000000011754943508222875)
        * (r > ~0.000000000000000000000000000000000000011754943508222875)
    then
        (r + 0.000000000000000000000000000004733165431326071)
            - 0.000000000000000000000000000004733165431326071
    else let
        val cr = g0float_mul(r, 268435457.0)
    in
        g0float_add(g0float_sub(r, cr), cr)
    end

// ----------------------------------------------------------------------------------------------------------------
// fm_expf: CORE-MATH cr_expf (binary32/exp/expf.c). a = x / ln2 (double), K = round(64 a) (kaydirma hilesi; kesin
// tamsayi double), 2^(K/64) = tb[K mod 64] 2^(K div 64) (kesin), h = a - K/64; derece 3 polinom, yuvarlama sinamasi
// (ub = RN(r), lb = RN(r - 1.45e-10 r) esit degilse derece 5, iln2 iki parcali dogru yol). Gelen x icin |K| <= 9536.
// CORE-MATH expf tb[i] = 2^(i / 64) (bit desenlerinin degeri, kesin)
fn ex_tb{i:nat | i < 64}(i: int(i)):<> double =
    case+ i of
    | 0 => 1.0
    | 1 => 1.0108892860517005
    | 2 => 1.0218971486541166
    | 3 => 1.0330248790212284
    | 4 => 1.0442737824274138
    | 5 => 1.0556451783605572
    | 6 => 1.0671404006768237
    | 7 => 1.0787607977571199
    | 8 => 1.0905077326652577
    | 9 => 1.102382583307841
    | 10 => 1.1143867425958924
    | 11 => 1.1265216186082418
    | 12 => 1.1387886347566916
    | 13 => 1.1511892299529827
    | 14 => 1.1637248587775775
    | 15 => 1.1763969916502812
    | 16 => 1.189207115002721
    | 17 => 1.202156731452703
    | 18 => 1.215247359980469
    | 19 => 1.22848053610687
    | 20 => 1.241857812073484
    | 21 => 1.255380757024691
    | 22 => 1.2690509571917332
    | 23 => 1.2828700160787783
    | 24 => 1.2968395546510096
    | 25 => 1.3109612115247644
    | 26 => 1.3252366431597413
    | 27 => 1.339667524053303
    | 28 => 1.3542555469368927
    | 29 => 1.3690024229745905
    | 30 => 1.383909881963832
    | 31 => 1.3989796725383112
    | 32 => 1.4142135623730951
    | 33 => 1.42961333839197
    | 34 => 1.4451808069770467
    | 35 => 1.460917794180647
    | 36 => 1.4768261459394993
    | 37 => 1.4929077282912648
    | 38 => 1.5091644275934228
    | 39 => 1.5255981507445384
    | 40 => 1.5422108254079407
    | 41 => 1.559004400237837
    | 42 => 1.5759808451078865
    | 43 => 1.593142151342267
    | 44 => 1.6104903319492543
    | 45 => 1.6280274218573478
    | 46 => 1.645755478153965
    | 47 => 1.6636765803267364
    | 48 => 1.681792830507429
    | 49 => 1.7001063537185235
    | 50 => 1.718619298122478
    | 51 => 1.7373338352737062
    | 52 => 1.7562521603732995
    | 53 => 1.7753764925265212
    | 54 => 1.7947090750031072
    | 55 => 1.8142521755003989
    | 56 => 1.8340080864093424
    | 57 => 1.8539791250833855
    | 58 => 1.8741676341103
    | 59 => 1.8945759815869656
    | 60 => 1.9152065613971474
    | 61 => 1.9360617934922943
    | 62 => 1.9571441241754002
    | _i => 1.978456026387951

// exp hizli yolu (double girdi; fm_expf ve powf_unit ortak): @(ok, sv, ia, r), sv = 2^(K/64), ia = -K/64, r ~ e^z.
// CORE-MATH yuvarlama sinamasinin siniri: e^z (1 - 1.45e-10) <= r <= e^z (|z| <= 104; a = z log2 e'nin yuvarlamasi
// |a| 2^-53 kadar ekler). ok: |K| <= 9600 (|z| <= 104 icin hep dogru); degilse k = 0 ve r anlamsiz.
fn exp_fast(z: double):<> @(bool, double, double, double) = let
    val a = 1.4426950408889634 * z
    val kd = (a + 105553116266496.0) - 105553116266496.0
    val @(ok, k) = float_trunc_try(g0float2float_double_float(kd * 64.0), 9600)
    val kp = k + 9600
    val sv = ex_tb(kp mod 64) * pow2i(kp / 64 - 150)
    val ia = ~kd
    val h = a + ia
    val h2 = h * h
in
    @(ok, sv, ia, ((1.0 + h * 0.6931471805202393) + h2 * (0.2402288551437867 + h * 0.05550459682799693)) * sv)
end

fn expf_core(x: float):<> float = let
    val z = g0float2float_float_double(x)
    val @(ok, sv, ia, r) = exp_fast(z)
in
    if ok then let
        val ub = g0float2float_double_float(r)
        val lb = g0float2float_double_float(r - r * 0.000000000145)
    in
        if ub != lb then let
            val hh = (1.442695040255785 * z + ia) + 0.0000000006331784189566044 * z
            val hh2 = hh * hh
            val w = sv * hh
            val pa = 0.6931471805599453 + hh * 0.24022650695910072
            val pb = 0.05550410866402609 + hh * 0.009618129107500536
            val pc = 0.001333362331326638 + hh * 0.00015403602972146417
        in
            g0float2float_double_float(sv + w * (pa + hh2 * (pb + hh2 * pc)))
        end else
            ub
    end else
        0.0f
end

// Kollar (CORE-MATH sirasiyla): |x| < 0x1.93813ep-16 -> 1 + z (1 + z / 2); NaN -> x + x; +inf -> +inf; -inf -> +0;
// x < -0x1.9d1d8p+6 -> alt normal sinir formulu; x > 0x1.62e42ep+6 -> +inf; kalan cekirdek.
implement fm_expf(x) =
    if (x < 0.00002405076338618528f) * (x > ~0.00002405076338618528f) then let
        val z = g0float2float_float_double(x)
    in
        g0float2float_double_float(1.0 + z * (1.0 + z * 0.5))
    end else if x != x then
        x + x
    else if x > 88.72283172607422f then
        x * 340282346638528859811704183484516925440.0f
    else if x < ~103.27880859375f then let
        val z = g0float2float_float_double(x)
        val y =
            0.000000000000000000000000000000000000000000001401298464324817
                + (z + 103.27892990343184)
                    * 0.0000000000000000000000000000000000000000000010108231726433641
        val ym: double =
            if y < 0.0000000000000000000000000000000000000000000003503246160812043 then
                0.0000000000000000000000000000000000000000000003503246160812043
            else
                y
    in
        if x < ~340282346638528859811704183484516925440.0f then
            0.0f
        else
            g0float2float_double_float(ym)
    end else
        expf_core(x)

// ----------------------------------------------------------------------------------------------------------------
// fm_logf: CORE-MATH cr_logf (binary32/log/logf.c). x = 2^e t (fx_frexp), j = round(64 (t - 1)) (0..64), z = t tr[j] - 1;
// log x ~ e ln2 + tl[j] + z b0 + z^2 (b1 + z b2); yuvarlama sinamasi (ub = RN(r), lb = RN(r + 0x1.f06p-33)) basarisizsa
// derece 8 dogru yol; |x - 1| < 2^-10 ise z + f; r'nin dusuk 28 biti sifirsa (grid25(r) = r) dr ile 64 kat duzeltme.
// CORE-MATH logf tr[j] ~ 1 / (1 + j / 64)
fn lg_tr{i:nat | i < 65}(i: int(i)):<> double =
    case+ i of
    | 0 => 1.0
    | 1 => 0.9846153855323792
    | 2 => 0.969696968793869
    | 3 => 0.9552238807082176
    | 4 => 0.9411764703691006
    | 5 => 0.9275362323969603
    | 6 => 0.9142857138067484
    | 7 => 0.9014084506779909
    | 8 => 0.8888888880610466
    | 9 => 0.876712329685688
    | 10 => 0.8648648653179407
    | 11 => 0.8533333335071802
    | 12 => 0.8421052638441324
    | 13 => 0.8311688303947449
    | 14 => 0.8205128200352192
    | 15 => 0.8101265821605921
    | 16 => 0.8000000007450581
    | 17 => 0.7901234570890665
    | 18 => 0.7804878056049347
    | 19 => 0.7710843365639448
    | 20 => 0.7619047611951828
    | 21 => 0.7529411762952805
    | 22 => 0.744186045601964
    | 23 => 0.7356321830302477
    | 24 => 0.7272727265954018
    | 25 => 0.7191011235117912
    | 26 => 0.7111111115664244
    | 27 => 0.7032967042177916
    | 28 => 0.6956521738320589
    | 29 => 0.6881720423698425
    | 30 => 0.6808510646224022
    | 31 => 0.673684211447835
    | 32 => 0.666666666045785
    | 33 => 0.6597938146442175
    | 34 => 0.6530612241476774
    | 35 => 0.6464646458625793
    | 36 => 0.6400000005960464
    | 37 => 0.6336633656173944
    | 38 => 0.627450980246067
    | 39 => 0.6213592234998941
    | 40 => 0.615384615957737
    | 41 => 0.6095238104462624
    | 42 => 0.6037735845893621
    | 43 => 0.5981308408081532
    | 44 => 0.5925925932824612
    | 45 => 0.5871559642255306
    | 46 => 0.5818181820213795
    | 47 => 0.5765765774995089
    | 48 => 0.5714285708963871
    | 49 => 0.5663716811686754
    | 50 => 0.5614035092294216
    | 51 => 0.5565217398107052
    | 52 => 0.551724137738347
    | 53 => 0.5470085479319096
    | 54 => 0.5423728805035353
    | 55 => 0.5378151256591082
    | 56 => 0.533333333209157
    | 57 => 0.5289256200194359
    | 58 => 0.5245901644229889
    | 59 => 0.5203252024948597
    | 60 => 0.5161290317773819
    | 61 => 0.5120000001043081
    | 62 => 0.5079365074634552
    | 63 => 0.5039370078593493
    | _i => 0.5

// CORE-MATH logf tl[j] ~ -log(tr[j])
fn lg_tl{i:nat | i < 65}(i: int(i)):<> double =
    case+ i of
    | 0 => ~0.000000000000035
    | 1 => 0.01550418560460768
    | 2 => 0.030771659598041262
    | 3 => 0.04580953591484388
    | 4 => 0.060624622049230484
    | 5 => 0.07522342068457975
    | 6 => 0.08961215921352109
    | 7 => 0.10379679371071239
    | 8 => 0.11778303658767103
    | 9 => 0.13157635674094637
    | 10 => 0.14518200932059394
    | 11 => 0.15860502997287676
    | 12 => 0.17185025611171698
    | 13 => 0.18492233942529956
    | 14 => 0.19782574391196148
    | 15 => 0.2105647692528338
    | 16 => 0.2231435503828522
    | 17 => 0.23556607093438212
    | 18 => 0.2478361629732237
    | 19 => 0.25995752545552514
    | 20 => 0.27193371641492936
    | 21 => 0.28376817336344023
    | 22 => 0.29546421411616175
    | 23 => 0.3070250364881339
    | 24 => 0.3184537320498222
    | 25 => 0.32975328648884833
    | 26 => 0.34092658633027395
    | 27 => 0.3519764218474708
    | 28 => 0.36290549380574877
    | 29 => 0.37371641072487166
    | 30 => 0.3844116977461438
    | 31 => 0.39499380687295393
    | 32 => 0.40546510903945193
    | 33 => 0.41582789482353383
    | 34 => 0.426084395834734
    | 35 => 0.4362367677062056
    | 36 => 0.4462871016970619
    | 37 => 0.456237434616602
    | 38 => 0.46608973015739485
    | 39 => 0.47584590454978676
    | 40 => 0.4855078148503432
    | 41 => 0.4950772652844173
    | 42 => 0.5045560112762293
    | 43 => 0.5139457516260683
    | 44 => 0.5232481426003596
    | 45 => 0.53246479729783
    | 46 => 0.5415972820834634
    | 47 => 0.5506471163519167
    | 48 => 0.5596157888667103
    | 49 => 0.5685047357891911
    | 50 => 0.5773153642198814
    | 51 => 0.5860490437811823
    | 52 => 0.5947071080959038
    | 53 => 0.6032908497500271
    | 54 => 0.6118015426775647
    | 55 => 0.6202404104794182
    | 56 => 0.6286086596551698
    | 57 => 0.6369074618877882
    | 58 => 0.6451379604422272
    | 59 => 0.6533012734679021
    | 60 => 0.6613984831766526
    | 61 => 0.6694306537388675
    | 62 => 0.6773988245230937
    | 63 => 0.6853040031279882
    | _i => 0.6931471805599103

// log hizli yolu (fm_logf ve powf_unit ortak): @(ok, e, z, z2, tl[j], r), r ~ log x. CORE-MATH yuvarlama sinamasinin
// siniri: r <= log x <= r + 0x1.f06p-33 (mutlak; pozitif sonlu x). ok: 0 <= j <= 64 (pozitif sonlu x icin hep dogru).
fn log_fast(x: float):<> @(bool, double, double, double, double, double) = let
    val @(t, e) = fx_frexp(g0float2float_float_double(x))
    val @(ok, j) = float_trunc_try(g0float2float_double_float((t - 1.0) * 64.0 + 0.5), 65)
in
    if ok * (j >= 0) * (j <= 64) then let
        val z = t * lg_tr(j) - 1.0
        val z2 = z * z
        val tlj = lg_tl(j)
    in
        @(
            true,
            e,
            z,
            z2,
            tlj,
            ((e * 0.6931471805599453 + tlj) + z * 1.0000000014444432)
                + z2 * (~0.5000150201101822 + z * 0.3332912677830366)
        )
    end else
        @(false, 0.0, 0.0, 0.0, 0.0, 0.0)
end

fn logf_core(x: float):<> float = let
    val @(ok, e, z, z2, tlj, r) = log_fast(x)
in
    if ~ok then
        0.0f
    else let
        val ub = g0float2float_double_float(r)
        val lb = g0float2float_double_float(r + 0.00000000022572521629626863)
    in
        if ub != lb then let
            val fa = ~0.5 + z * 0.3333333333337377
            val fb = ~0.25000000000064687 + z * 0.1999999917184808
            val fc = ~0.16666665689564816 + z * 0.14291141156288886 + z2 * ~0.12505426680916787
            val f = z2 * (fa + z2 * (fb + z2 * fc))
            val dx = x - 1.0f
        in
            if (dx < 0.0009765625f) * (dx > ~0.0009765625f) then
                g0float2float_double_float(z + f)
            else let
                val f1 = f - 0.0000000000000018641886737243033 * e
                val f2 = f1 + z
                val f3 = f2 + (tlj - ~0.000000000000035)
                val el = e * 0.6931471805599472
                val r2 = el + f3
            in
                if grid25(r2) = r2 then let
                    val dr = (el - r2) + f3
                in
                    g0float2float_double_float(r2 + dr * 64.0)
                end else
                    g0float2float_double_float(r2)
            end
        end else
            ub
    end
end

// Alan disi (negatif) girdi tipte yok. +-0 -> -inf; +inf -> x; NaN -> x + x; 1 -> +0; kalan (alt normal dahil) cekirdek.
implement fm_logf{s}(x) = let
    val v = nzf_val(x)
in
    if v != v then
        v + v
    else if v = 0.0f then
        ~340282346638528859811704183484516925440.0f * 2.0f
    else if v > 340282346638528859811704183484516925440.0f then
        v
    else if v = 1.0f then
        0.0f
    else
        logf_core(v)
end

// ----------------------------------------------------------------------------------------------------------------
// fm_fmodf: kesin uzun bolme (double). t = y 2^j (kesin), 2 t > r olana dek yukari; sonra her adimda r >= t ise r - t
// (t <= r < 2 t: Sterbenz, kesin) ve t / 2 (0.5 ile carpim, kesin). Son r < y kesin fmod degeridir ve binary32'de
// temsil edilir. x <= 2^128, y >= 2^-149: j <= 277 < 300 (metrik siniri).
fun fmod_up{j:nat | j <= 300} .<300-j>. (
    r: double,
    t: double,
    j: int(j)
):<> [k:nat | k <= 300] @(double, int(k)) =
    if t + t <= r then
        if j < 300 then
            fmod_up(r, t + t, j + 1)
        else
            @(t, j)
    else
        @(t, j)

fun fmod_dn{j:nat | j <= 300} .<j>. (r: double, t: double, j: int(j)):<> double = let
    val r1 = if r >= t then r - t else r
in
    if j > 0 then fmod_dn(r1, t * 0.5, j - 1) else r1
end

// NaN: x NaN ise x + x, degilse y NaN ise y + y (libm x * y ile ayni sessiz NaN); x = +inf -> x - x (varsayilan NaN, libm
// (x * y) / (x * y) gibi); y = +inf -> x; x < y -> x (-0 dahil); kalan kesin uzun bolme.
implement fm_fmodf{s1,s2}(x, y) = let
    val xv = nzf_val(x)
    val yv = nzf_val(y)
in
    if xv != xv then
        xv + xv
    else if yv != yv then
        yv + yv
    else if xv > 340282347000000000000000000000000000000.0f then
        xv - xv
    else if yv > 340282347000000000000000000000000000000.0f then
        xv
    else if xv < yv then
        xv
    else let
        val xd = g0float2float_float_double(xv)
        val @(t, j) = fmod_up(xd, g0float2float_float_double(yv), 0)
    in
        g0float2float_double_float(fmod_dn(xd, t, j))
    end
end

// ----------------------------------------------------------------------------------------------------------------
// fm_hypotf: dogru yuvarlanmis sqrt(x^2 + y^2) (IEEE 754 hypot, en yakina-cifte). Sonlu kol, kanit:
// (1) xd = x, yd = y (kesin); x2 = xd * xd, y2 = yd * yd KESIN: 24 bitlik anlamlinin karesi 48 bit; 2^-149 <= |x| < 2^128
//     ise 2^-298 <= x2 < 2^256 (double normal araligi; x = 0 ise x2 = 0).
// (2) TwoSum: s = x2 + y2, e = (x2 - (s - b)) + (y2 - b), b = s - x2: s + e = x2 + y2 KESIN (Knuth; tasma yok, s < 2^257).
// (3) r = sqrt(s) (vsqrtsd, dogru yuvarlanmis): v = sqrt(s + e) gercek sonuc; |r - v| <= 2^-52 v (s'in ve sqrt'in iki
//     yuvarlamasi). x = y = 0 ise r = v = 0; degilse v >= 2^-149.
// (4) m (kodda mg): r'nin "25 bitlik izgara"daki en yakin noktasi; izgara = floatlar ve float orta noktalari (g = float ulp / 2
//     aralikli). r >= 2^-126: Veltkamp bolmesi m = (r - c r) + c r, c = 2^28 + 1 (Boldo: m, r'nin 53 - 28 = 25 bite en
//     yakin yuvarlamasidir; c r < 2^158 tasmaz). r < 2^-126 (alt normal float bolgesi, izgara 2^-150 tamsayi katlari):
//     m = (r + S) - S, S = 1.5 * 2^-98 (r + S, ulp'si 2^-150 olan [2^-98, 2^-97) ikilisinde; cikarma Sterbenz ile kesin).
//     Her iki durumda |r - m| <= g / 2, m >= 2^-149 (v >= 2^-149 iken) ve m^2 KESIN (m <= 25 bit ya da k 2^-150, k < 2^24).
// (5) sgn = isaret(v - m) = isaret(s + e - m^2) = isaret((s - m^2) + e): |r - m| <= g/2 ve r ~ v'den s / m^2
//     [0.64, 1.78] icinde, Sterbenz: s - m^2 kesin; iki double'in toplaminin isareti, yuvarlanmis toplaminin isaretidir
//     (yuvarlama isareti korur; sifir yalniz tam toplam sifirsa, kademeli alttan tasma). Bu yuzden sgn kesin.
// (6) Sonuc = RN_float(m + sgn t), t = m 2^-40: |v - m| <= g / 2 + 2^-52 v < g. m float ise v ondan g'den az uzakta ->
//     RN(v) = m; m orta nokta ise v, m'nin sgn tarafinda ve o taraftaki ilk float'tan (g uzakta) once -> RN(v) o float,
//     v = m ise esitlik -> cift. m + sgn t (0 < t << g) ayni tarafta, ayni yuvarlamayi verir; sgn = 0 iken (float) m
//     donanimin cifte-esitlik kurali. Tasma: v >= 2^128 (1 - 2^-25) -> +inf ayni kuraldan (m = 2^128 izgara noktasi).
// Ozel degerler (IEEE 754 hypot): bir arguman +-inf ise +inf (diger NaN, sinyal NaN dahil, olsa da); degilse NaN -> x + x
// ya da y + y (girdi NaN'i sessizlesmis).
implement fm_hypotf(x, y) = let
    val fmax = 340282347000000000000000000000000000000.0f
in
    if (x <= fmax) * (x >= ~fmax) * (y <= fmax) * (y >= ~fmax) then let
        val xd = g0float2float_float_double(x)
        val yd = g0float2float_float_double(y)
        val x2 = xd * xd
        val y2 = yd * yd
        val s = x2 + y2
        val b = s - x2
        val e = (x2 - (s - b)) + (y2 - b)
        val r = mp_sqrt(s)
        val mg: double =
            if r < 0.000000000000000000000000000000000000011754943508222875 then
                (r + 0.000000000000000000000000000004733165431326071)
                    - 0.000000000000000000000000000004733165431326071
            else let
                val cr = r * 268435457.0
            in
                (r - cr) + cr
            end
        val m2: double = g0float_mul(mg, mg)
        val d: double = (s - m2) + e
        val t: double = g0float_mul(mg, 0.0000000000009094947017729282)
    in
        if d > 0.0 then
            g0float2float_double_float(g0float_add(mg, t))
        else if d < 0.0 then
            g0float2float_double_float(g0float_sub(mg, t))
        else
            g0float2float_double_float(mg)
    end else if (x > fmax) + (x < ~fmax) then
        fm_fabsf(x)
    else if (y > fmax) + (y < ~fmax) then
        fm_fabsf(y)
    else if x != x then
        x + x
    else
        y + y
end

// ----------------------------------------------------------------------------------------------------------------
// powf_unit(b, e) = b^e, b, e UnitF (opaque_linearized: b = 1 - alpha, e = 1 / dpp). Dogru yuvarlama IDDIA EDILMEZ;
// sonuc sadiktir (|sonuc - b^e| < 1 ulp: b^e'yi kusatan iki float'tan biri). Genel kol (0 < b < 1, 0 < e < 1) double'da
// y = exp(e log b), sonra float'a tek yuvarlama. Hata (el argumani; [SINIR] tests/proofs/proofs.list fmath.powf_unit):
//  (1) l = log_fast(b): |l - log b| <= 0x1.f06p-33 < 2.27e-10 (mutlak; CORE-MATH logf yuvarlama sinamasi siniri).
//  (2) t = RN(e l): |t - e log b| <= e 2.27e-10 + |t| 2^-53 < 2.28e-10 (e <= 1, |t| <= 103.3: b >= 2^-149).
//  (3) y = exp_fast(t): |y - e^t| <= 1.45e-10 e^t (CORE-MATH expf siniri; |t| <= 104, ok hep dogru); e^t / b^e
//      in [e^-2.28e-10, e^2.28e-10]. Toplam |y - b^e| <= 3.8e-10 b^e < 2^-31 b^e.
//  (4) float'a RN: b^e >= b >= 2^-149 ve b^e < 1. Normal bolgede ulp(b^e) >= 2^-24 b^e (|y - b^e| < 2^-7 ulp), alt
//      normal bolgede (b^e < 2^-126) |y - b^e| < 2^-157 < 2^-8 ulp: RN(y), b^e'den en cok 1/2 + 2^-7 ulp uzakta, yani
//      b^e'yi kusatan iki float'tan biridir (< 1 ulp).
// Kollar (IEEE 754 pow ile ayni): b = 1 -> 1 (e NaN olsa da); e = +-0 -> 1 (b NaN olsa da); e = 1 -> b
// (NaN ve -0 aynen); e NaN -> b + e; b NaN -> b + b; b = +-0 (0 < e < 1) -> +0. Sonuc [0, 1]'e oturtulur (unitf_clamp;
// sadik sonuc zaten [b, 1] icinde: kirpma bitleri degistirmez, NaN aynen gecer).
implement powf_unit(b, e) = let
    val x = nzf_val(b)
    val y = nzf_val(e)
in
    unitf_clamp(
        if x = 1.0f then
            1.0f
        else if y = 0.0f then
            1.0f
        else if y = 1.0f then
            x
        else if y != y then
            x + y
        else if x != x then
            x + x
        else if x = 0.0f then
            0.0f
        else let
            val @(_, _, _, _, _, l) = log_fast(x)
            val @(_, _, _, r) = exp_fast(g0float2float_float_double(y) * l)
        in
            g0float2float_double_float(r)
        end
    )
end
