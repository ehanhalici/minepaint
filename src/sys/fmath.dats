// src/sys/fmath.dats
// Matematik islevlerinin gerceklemesi (yuz: sys/fmath.sats). Hedef MATEMATIKSEL DOGRULUK: her islev, alaninda gercek
// degerin en yakina-cifte yuvarlanmis binary32'sini verir (libm referans degildir; tests/fmath MPFR'a karsi denetler).
// fm_expf, fm_logf, fm_powf: CORE-MATH projesinden (https://core-math.gitlabpages.inria.fr/, MIT; tam metin ve telif
//   satirlari THIRD_PARTY_NOTICES) tasinmistir: binary32/exp/expf.c (c) 2023-2025 Alexei Sibidanov, binary32/log/logf.c
//   (c) 2023-2026 Alexei Sibidanov ve Paul Zimmermann, binary32/pow/powf.c (c) 2022-2025 Alexei Sibidanov ve Paul
//   Zimmermann.
// fm_hypotf (fma'siz kesin TwoSum + izgara sinamasi), fm_fmodf (kesin uzun bolme), fm_floorf, fm_fabsf: port degil, kanit
//   yorumlarda.
// Bit kopyasi yoktur: CORE-MATH'in tamsayi okumalari yerine us ve anlamli 2'nin kuvvetleriyle kesin olcekleme
// (fx_frexp), 2^n kesin tablo carpimi (pow2i), tablo indeksleri nzfloat'in tek float -> int sahibiyle (float_trunc_try),
// "dusuk 28 bit sifir" sinamalari Veltkamp izgarasiyla (grid25) yapilir.
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "sys/nzfloat.sats"
staload "sys/fmath.sats"

// Derleyici yerlesigi: -mfma (cmake/c_sysflags.txt, zorunlu) altinda tek vfmadd komutu; libm'e dusmez, errno yazmaz.
extern fun mp_fma(a: double, b: double, c: double):<> double = "mac#__builtin_fma"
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

fn expf_core(x: float):<> float = let
    val z = g0float2float_float_double(x)
    val a = 1.4426950408889634 * z
    val kd = (a + 105553116266496.0) - 105553116266496.0
    val @(ok, k) = float_trunc_try(g0float2float_double_float(kd * 64.0), 9600)
in
    if ok then let
        val kp = k + 9600
        val sv = ex_tb(kp mod 64) * pow2i(kp / 64 - 150)
        val ia = ~kd
        val h = a + ia
        val h2 = h * h
        val r =
            ((1.0 + h * 0.6931471805202393) + h2 * (0.2402288551437867 + h * 0.05550459682799693))
                * sv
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

fn logf_core(x: float):<> float = let
    val @(t, e) = fx_frexp(g0float2float_float_double(x))
    val @(ok, j) = float_trunc_try(g0float2float_double_float((t - 1.0) * 64.0 + 0.5), 65)
in
    if ~ok then
        0.0f
    else if j < 0 then
        0.0f
    else if j > 64 then
        0.0f
    else let
        val z = t * lg_tr(j) - 1.0
        val z2 = z * z
        val tlj = lg_tl(j)
        val r =
            ((e * 0.6931471805599453 + tlj) + z * 1.0000000014444432)
                + z2 * (~0.5000150201101822 + z * 0.3332912677830366)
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
// fm_powf: DOGRU YUVARLANMIS x^y, CORE-MATH cr_powf'tan (binary32/pow/powf.c, MIT, Copyright (c) 2022-2025 Alexei
// Sibidanov ve Paul Zimmermann; THIRD_PARTY_NOTICES) tasindi; bit okuma yok: us ve anlamli aritmetik (fx_frexp), 2^n
// tablodan (pow2i), dusuk bit sinamalari Veltkamp izgarasiyla (grid25). Alan (UnitF x UnitF) disindaki kollar yok:
// negatif x, tamsayi/tek y sinamalari, |x| = 1 disi sonsuzlar, tasma/alttan tasma (0 < x < 1, 0 < y < 1: x <= x^y < 1,
// -149 <= y log2 x < 0, yani hizli yolda -2400 < z <= 0) ve is_exact (asagidaki kanit: alanda kesin orta nokta yok).
// CORE-MATH powf ix[j] ~ 1 / (1 + j / 32)
fn pw_ix{i:nat | i < 33}(i: int(i)):<> double =
    case+ i of
    | 0 => 1.0
    | 1 => 0.9696969696960878
    | 2 => 0.9411764705873793
    | 3 => 0.9142857142869616
    | 4 => 0.8888888888905058
    | 5 => 0.8648648648668313
    | 6 => 0.8421052631601924
    | 7 => 0.8205128205154324
    | 8 => 0.8000000000029104
    | 9 => 0.7804878048773389
    | 10 => 0.7619047619082266
    | 11 => 0.7441860465114587
    | 12 => 0.7272727272720658
    | 13 => 0.711111111108039
    | 14 => 0.6956521739120944
    | 15 => 0.6808510638293228
    | 16 => 0.6666666666642413
    | 17 => 0.6530612244896474
    | 18 => 0.6399999999994179
    | 19 => 0.6274509803915862
    | 20 => 0.6153846153829363
    | 21 => 0.6037735849022283
    | 22 => 0.5925925925912452
    | 23 => 0.5818181818176527
    | 24 => 0.571428571427532
    | 25 => 0.5614035087710363
    | 26 => 0.551724137927522
    | 27 => 0.5423728813548223
    | 28 => 0.5333333333328483
    | 29 => 0.5245901639354997
    | 30 => 0.5161290322575951
    | 31 => 0.5079365079363924
    | _i => 0.5

// lix[j][0]
fn pw_lix0{i:nat | i < 33}(i: int(i)):<> double =
    case+ i of
    | 0 => 0.0
    | 1 => ~0.04443359375
    | 2 => ~0.08740234375
    | 3 => ~0.12890625
    | 4 => ~0.169921875
    | 5 => ~0.208984375
    | 6 => ~0.248046875
    | 7 => ~0.28515625
    | 8 => ~0.322265625
    | 9 => ~0.357421875
    | 10 => ~0.392578125
    | 11 => ~0.42578125
    | 12 => ~0.458984375
    | 13 => ~0.4921875
    | 14 => 0.4765625
    | 15 => 0.4453125
    | 16 => 0.4140625
    | 17 => 0.384765625
    | 18 => 0.35546875
    | 19 => 0.328125
    | 20 => 0.298828125
    | 21 => 0.271484375
    | 22 => 0.2451171875
    | 23 => 0.21875
    | 24 => 0.1923828125
    | 25 => 0.1669921875
    | 26 => 0.1416015625
    | 27 => 0.1171875
    | 28 => 0.09326171875
    | 29 => 0.0693359375
    | 30 => 0.0458984375
    | 31 => 0.022705078125
    | _i => 0.0

// lix[j][1]
fn pw_lix1{i:nat | i < 33}(i: int(i)):<> double =
    case+ i of
    | 0 => 0.0
    | 1 => 0.000039474390234438854
    | 2 => ~0.00006049750165153175
    | 3 => ~0.0003767669429982701
    | 4 => ~0.0000031264396881159154
    | 5 => ~0.0004689906256694731
    | 6 => 0.0001193615603508767
    | 7 => ~0.0002459688576559096
    | 8 => 0.0003375301178861461
    | 9 => ~0.00013012961939581666
    | 10 => 0.0002607022278003286
    | 11 => ~0.00048350470242596976
    | 12 => ~0.0004472436386093797
    | 13 => 0.00033440366409270264
    | 14 => ~0.00012445605898105753
    | 15 => 0.0000986483213785352
    | 16 => 0.0009749992735953246
    | 17 => 0.0005245308844637542
    | 18 => 0.0006750602239631808
    | 19 => ~0.0005503419728077132
    | 20 => 0.0007321568549714691
    | 21 => 0.0005951704286000489
    | 22 => ~0.000004689666748853101
    | 23 => ~0.00010971352597172757
    | 24 => 0.00026226543977164556
    | 25 => 0.00011779833296210864
    | 26 => 0.0004174423632430148
    | 27 => 0.00016945063520646333
    | 28 => ~0.00015231435983065282
    | 29 => ~0.0000732750599339986
    | 30 => ~0.0000947478881873323
    | 31 => 0.000014998374755498776
    | _i => 0.0

// tb[j] = 2^(j / 16)
fn pw_tb{i:nat | i < 16}(i: int(i)):<> double =
    case+ i of
    | 0 => 1.0
    | 1 => 1.0442737824274138
    | 2 => 1.0905077326652577
    | 3 => 1.1387886347566916
    | 4 => 1.189207115002721
    | 5 => 1.241857812073484
    | 6 => 1.2968395546510096
    | 7 => 1.3542555469368927
    | 8 => 1.4142135623730951
    | 9 => 1.4768261459394993
    | 10 => 1.5422108254079407
    | 11 => 1.6104903319492543
    | 12 => 1.681792830507429
    | 13 => 1.7562521603732995
    | 14 => 1.8340080864093424
    | _i => 1.9152065613971474

// ch[i][0] (dogru yol log2 cift-double katsayilari)
fn pw_chh{i:nat | i < 13}(i: int(i)):<> double =
    case+ i of
    | 0 => 2.8853900817779268
    | 1 => 0.9617966939259756
    | 2 => 0.5770780163555853
    | 3 => 0.4121985831111324
    | 4 => 0.3205988979753255
    | 5 => 0.26230818925246924
    | 6 => 0.22195308322397042
    | 7 => 0.19235933776779732
    | 8 => 0.16972889712828465
    | 9 => 0.15185945002402543
    | 10 => 0.13749878152691522
    | 11 => 0.12347055433477307
    | _i => 0.13806280141791244

// ch[i][1]
fn pw_chl{i:nat | i < 13}(i: int(i)):<> double =
    case+ i of
    | 0 => 0.00000000000000004071054748191002
    | 1 => 0.00000000000000005057761609823965
    | 2 => 0.000000000000000052552074957089844
    | 3 => 0.000000000000000012966716928545934
    | 4 => 0.000000000000000022721007160373763
    | 5 => ~0.000000000000000013180082845309455
    | 6 => ~0.00000000000000000703730411210251
    | 7 => 0.000000000000000013451966316321192
    | 8 => ~0.000000000000000004892356301506132
    | 9 => 0.0000000000000000011034764462533595
    | 10 => ~0.000000000000000010236531880234422
    | 11 => ~0.0000000000000000022899638320795317
    | _i => 0.00000000000000000812205453916993

// ce[i][0] (dogru yol 2^x cift-double katsayilari)
fn pw_ceh{i:nat | i < 18}(i: int(i)):<> double =
    case+ i of
    | 0 => 1.0
    | 1 => 0.6931471805599453
    | 2 => 0.24022650695910072
    | 3 => 0.05550410866482158
    | 4 => 0.009618129107628477
    | 5 => 0.0013333558146428443
    | 6 => 0.0001540353039338161
    | 7 => 0.000015252733804059841
    | 8 => 0.0000013215486790144314
    | 9 => 0.00000010178086009239703
    | 10 => 0.000000007054911620796934
    | 11 => 0.00000000044455382718682324
    | 12 => 0.000000000025678436021925767
    | 13 => 0.0000000000013691488868804127
    | 14 => 0.00000000000006778715106350512
    | 15 => 0.000000000000003132431569193972
    | 16 => 0.00000000000000013594238037092167
    | _i => 0.000000000000000005542771640076379

// ce[i][1]
fn pw_cel{i:nat | i < 18}(i: int(i)):<> double =
    case+ i of
    | 0 => 0.000000000000000000000000000006210306603644812
    | 1 => 0.000000000000000023190468138467075
    | 2 => ~0.000000000000000009493931257207092
    | 3 => ~0.0000000000000000031658222912778202
    | 4 => 0.00000000000000000028324649708472296
    | 5 => 0.00000000000000000001392811665254468
    | 6 => 0.000000000000000000011765991431639673
    | 7 => ~0.00000000000000000000080442948550066915
    | 8 => ~0.00000000000000000000006293372509344185
    | 9 => ~0.0000000000000000000000013006186993534895
    | 10 => ~0.0000000000000000000000001659037271615654
    | 11 => ~0.0000000000000000000000000005296718261089315
    | 12 => 0.0000000000000000000000000006132224146744111
    | 13 => ~0.000000000000000000000000000028921457069199386
    | 14 => ~0.000000000000000000000000000006174675424236808
    | 15 => 0.00000000000000000000000000000019136583918642863
    | 16 => ~0.00000000000000000000000000000000823812497323582
    | _i => ~0.00000000000000000000000000000000004787321441390354

// Cift-double carpimlar (CORE-MATH muldd / mulddd; fma tek yuvarlama).
fn muldd(xh: double, xl: double, ch: double, cl: double):<> @(double, double) = let
    val ahlh = ch * xl
    val alhh = cl * xh
    val ahhh = ch * xh
    val ahhl0 = mp_fma(ch, xh, ~ahhh)
    val ahhl = ahhl0 + (alhh + ahlh)
    val h = ahhh + ahhl
in
    @(h, (ahhh - h) + ahhl)
end

fn mulddd(xh: double, xl: double, ch: double):<> @(double, double) = let
    val ahlh = ch * xl
    val ahhh = ch * xh
    val ahhl0 = mp_fma(ch, xh, ~ahhh)
    val ahhl = ahhl0 + ahlh
    val h = ahhh + ahhl
in
    @(h, (ahhh - h) + ahhl)
end

// polydd: Horner, i = n - 2 .. 0 (CORE-MATH while(--i >= 0)); ch katsayi tablosu indeksi i.
fun polydd_log{i:int | ~1 <= i; i < 12} .<i+1>. (
    xh: double,
    xl: double,
    ch: double,
    cl: double,
    i: int(i)
):<> @(double, double) =
    if i < 0 then
        @(ch, cl)
    else let
        val @(mh, ml) = muldd(xh, xl, ch, cl)
        val ci = pw_chh(i)
        val th = mh + ci
        val tl = (ci - th) + mh
    in
        polydd_log(xh, xl, th, ml + (tl + pw_chl(i)), i - 1)
    end

fun polydd_exp{i:int | ~1 <= i; i < 17} .<i+1>. (
    xh: double,
    xl: double,
    ch: double,
    cl: double,
    i: int(i)
):<> @(double, double) =
    if i < 0 then
        @(ch, cl)
    else let
        val @(mh, ml) = muldd(xh, xl, ch, cl)
        val ci = pw_ceh(i)
        val th = mh + ci
        val tl = (ci - th) + mh
    in
        polydd_exp(xh, xl, th, ml + (tl + pw_cel(i)), i - 1)
    end

// Dogru yol (CORE-MATH as_powf_accurate2, is_exact = 0): 0 < x < 1 (alt normal dahil), 0 < y < 1. Gercek x^y'nin
// cift-double yaklasimi eh + el (goreli hata ~2^-90). is_exact'siz: alanda x^y hicbir zaman kesin orta nokta degildir.
// Kanit: x = m 2^e (m tek, e >= -149), y = n / 2^k (n tek, n < 2^k). x^y = w 2^c (w tek) ise m^n = w^(2^k), w = m^y < m
// < 2^24: x^y en cok 24 bitliktir (normal araliktaki orta nokta 25 bit ister); alt normal orta nokta tek * 2^-150 ister,
// c = e y = -150 -> e = -150 / y < -150, celiski. Kesin float sonuclarda eh'nin bir ulp itilmesi yuvarlamayi degistirmez.
fn powf_accurate(x: float, y: float):<> float = let
    val yd = g0float2float_float_double(y)
    val @(t, ex) = fx_frexp(g0float2float_float_double(x))
    val k = t > 1.4142135623730951
    val o: double = if k then 2.0 else 1.0
    val kd: int = if k then 1 else 0
    val ed: double = g0float_add(g0int2float_int_double(kd), ex)
    val xm: double = g0float_sub(t, o)
    val xp: double = g0float_add(t, o)
    val zh = dbl_div_ge1(xm, xp)
    val zl = dbl_div_ge1(mp_fma(zh, ~xp, xm), xp)
    val @(z2h, z2l) = muldd(zh, zl, zh, zl)
    val @(p2h, p2l) = polydd_log(z2h, z2l, pw_chh(12), pw_chl(12), 11)
    val @(z3h, z3l) = muldd(zh, zl, p2h, p2l)
    val @(z4h, z4l) = mulddd(z3h, z3l, yd)
    val ey = ed * yd
    val eh0 = ey + z4h
    val el0 = ((ey - eh0) + z4h) + z4l
    val ee: double = (eh0 + 6755399441055744.0) - 6755399441055744.0
    val @(eh1, el1) = polydd_exp(eh0 - ee, el0, pw_ceh(17), pw_cel(17), 16)
    // eh1 in [2^-0.5, 2^0.5]: 25 bitlik izgara uzerindeyse ve el1 anlamliysa el1 yonune bir double ulp (1 ustu 2^-52, alti 2^-53)
    val ulp_dn: double =
        if eh1 > 1.0 then
            0.0000000000000002220446049250313
        else
            0.00000000000000011102230246251565
    val ulp_up: double =
        if eh1 >= 1.0 then
            0.0000000000000002220446049250313
        else
            0.00000000000000011102230246251565
    val big_el: bool =
        (el1 > 0.00000000000000000000000000040389678347315804)
            + (el1 < ~0.00000000000000000000000000040389678347315804)
    val eh2: double =
        if (grid25(eh1) = eh1) * big_el then
            if el1 < 0.0 then
                g0float_sub(eh1, ulp_dn)
            else
                g0float_add(eh1, ulp_up)
        else
            eh1
    val @(ok, ei) = float_trunc_try(g0float2float_double_float(ee), 160)
in
    if ok then
        if ei <= 159 then
            g0float2float_double_float(g0float_mul(eh2, pow2i(ei)))
        else
            0.0f
    else
        0.0f
end

// Hizli yol (CORE-MATH cr_powf govdesi): log2 x ~ e + log2(t) tablo + derece 7 polinom, z = 16 y log2 x, 2^(z / 16) tablo
// + derece 6. rr'nin hata siniri 468 double ulp: rr bir izgara noktasina 468 2^-52 rr'den yakinsa (orijinal bit
// sinamasinin ust kumesi; daha cok girdi dogru yola gider) dogru yol.
fn powf_core(x: float, y: float):<> float = let
    val yd = g0float2float_float_double(y)
    val @(t, ex) = fx_frexp(g0float2float_float_double(x))
    val @(okj, j) = float_trunc_try(g0float2float_double_float((t - 1.0) * 32.0 + 0.5), 33)
in
    if ~okj then
        0.0f
    else if j < 0 then
        0.0f
    else if j > 32 then
        0.0f
    else let
        val k: int = if j > 13 then 1 else 0
        val ed: double = g0float_add(g0int2float_int_double(k), ex)
        val z = mp_fma(t, pw_ix(j), ~1.0)
        val z2 = z * z
        val z4 = z2 * z2
        val c6 = 0.20617758474822143 + z * ~0.1804151705675918
        val c4a = 0.28853899623008594 + z * ~0.24044915938489397
        val c2 = 0.4808983469635712 + z * ~0.36067376022317404
        val c0a = 1.4426950408889634 + z * ~0.7213475204444817
        val c0b = c0a + z2 * c2
        val c4 = c4a + z2 * c6
        val c0 = c0b + z4 * c4
        val l = z * c0 - pw_lix1(j)
        val y16 = yd * 16.0
        val zt = (ed - pw_lix0(j)) * y16
        val zz = l * y16 + zt
    in
        if (zz < 0.000000014901161193847656) * (zz > ~0.000000014901161193847656) then
            g0float2float_double_float(1.0 + zz)
        else let
            val ia0 = (zz + 6755399441055744.0) - 6755399441055744.0
            val ia: double = if ia0 > zz then ia0 - 1.0 else ia0
            val h = mp_fma(l, y16, g0float_sub(zt, ia))
            val @(oki, il) = float_trunc_try(g0float2float_double_float(ia), 2400)
        in
            if ~oki then
                0.0f
            else if il > 0 then
                0.0f
            else let
                val ilp = il + 2400
                val s = pw_tb(ilp mod 16) * pow2i(ilp / 16 - 150)
                val h2 = h * h
                val e0 = 0.043321698784995886 + h * 0.0009383847928200837
                val e2 = 0.000013550807712983854 + h * 0.00000014676119301623784
                val e4 = 0.000000001271309415715539 + h * 0.000000000009382438953978075
                val ec = e0 + h2 * (e2 + h2 * e4)
                val w = s * h
                val rr = s + w * ec
                val dg = rr - grid25(rr)
                val bnd = rr * 0.00000000000010391687510491465
            in
                if (dg <= bnd) * (dg >= ~bnd) then
                    powf_accurate(x, y)
                else
                    g0float2float_double_float(rr)
            end
        end
    end
end

// Kollar (IEEE 754 pow, alanda): x = 1 -> 1 (y NaN olsa da); y = +-0 -> 1 (x NaN olsa da); y = 1 -> x (NaN ve -0
// aynen); y NaN -> x + y; x NaN -> x + x; x = +-0 (0 < y < 1) -> +0; kalan 0 < x < 1, 0 < y < 1 dogru yuvarlanmis.
implement fm_powf(x, y) = let
    val xv = nzf_val(x)
    val yv = nzf_val(y)
in
    if xv = 1.0f then
        1.0f
    else if yv = 0.0f then
        1.0f
    else if yv = 1.0f then
        xv
    else if yv != yv then
        xv + yv
    else if xv != xv then
        xv + xv
    else if xv = 0.0f then
        0.0f
    else
        powf_core(xv, yv)
end
