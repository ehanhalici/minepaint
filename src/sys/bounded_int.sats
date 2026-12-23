// src/sys/bounded_int.sats
// Tasmasi tipte kanitlanan tamsayi islemlerinin yuzu (G20'nin statik hali). Gerceklemesi sys/bounded_int.hats'tadir:
// kullanan birim o dosyayi #include eder (yuz + sablon govdeleri birlikte gelir); bu .sats tek basina ice alinmaz.
// `+`, `-`, `*`, tekli `~`, `/`, `mod` ve `%` indeksli int (int(i)) uzerinde asagidaki islemlere cozulur (oncelik 30 >
// prelude g1int_* 20): sonucun [INT_MIN, INT_MAX] icinde oldugunu (bolmede: bolen pozitif, bolunen dogal; sifira
// bolme ve INT_MIN / -1 tipte yok) cozucu her cagri yerinde kanitlamak zorundadir (`unsolved constraint` = derleme
// hatasi). Islemler bos argumanli sablondur (`fun{}`): baska sablonlarin govdesinden
// cagrildiklarinda da ornekleme biriminde cozulurler.

stadef INT_MIN = ~2147483648
stadef INT_MAX = 2147483647

fun{} bounded_add{i,j:int | INT_MIN <= i + j; i + j <= INT_MAX}(x: int(i), y: int(j)):<> int(i + j)
fun{} bounded_sub{i,j:int | INT_MIN <= i - j; i - j <= INT_MAX}(x: int(i), y: int(j)):<> int(i - j)
fun{} bounded_mul{i,j:int | INT_MIN <= i * j; i * j <= INT_MAX}(x: int(i), y: int(j)):<> int(i * j)
fun{} bounded_neg{i:int | INT_MIN <= ~i; ~i <= INT_MAX}(x: int(i)):<> int(~i)
// Bolme: bolunen dogal, bolen pozitif (sifira bolme ve INT_MIN / -1 yok). Sonuc statik `i / j`'dir; sabit bolende
// cozucu bolumun araligini kendisi cikarir (ornek: {i:nat | i < 12} icin i / 6 < 2).
fun{} bounded_div{i:nat}{j:pos}(x: int(i), y: int(j)):<> [q:int | q == i / j] int(q)
// Kalan: bolunen dogal, bolen pozitif; sonuc tipte [0, j).
fun{} bounded_nmod{i:nat}{j:pos}(x: int(i), y: int(j)):<> [r:nat | r < j] int(r)

// Taban bolmesi (isaretli bolunen, sabit pozitif bolen): sonuc q, bolen * q <= x < bolen * q + bolen ile belirlidir
// (sifira degil EKSI SONSUZA yuvarlar: -1 / 64 = -1). Tile (1024 piksel) ve 64x64 blok koordinati icin; sabit bolende
// dogrusal kisit, cozucu kanitlar.
fun{} bounded_fdiv64{i:int | INT_MIN <= i; i <= INT_MAX}(
    x: int(i)
):<> [q:int | 64 * q <= i; i < 64 * q + 64] int(q)
fun{} bounded_fdiv1024{i:int | INT_MIN <= i; i <= INT_MAX}(
    x: int(i)
):<> [q:int | 1024 * q <= i; i < 1024 * q + 1024] int(q)
// Kirpma: lo <= hi iken sonuc tipte [lo, hi]; x <= lo -> lo, x >= hi -> hi, degilse x (sessiz kirpma: cagiran anlami
// yorumda belirtir).
fun{} bounded_clamp{i,lo,hi:int | lo <= hi}(
    x: int(i),
    lo: int(lo),
    hi: int(hi)
):<> [k:int | lo <= k; k <= hi] int(k)

// En kucuk / en buyuk: sonuc iki degerden biridir ve ikisini de sinirlar (tipte).
fun{} bounded_min{i,j:int}(x: int(i), y: int(j)):<> [k:int | k <= i; k <= j; k == i || k == j] int(k)
fun{} bounded_max{i,j:int}(x: int(i), y: int(j)):<> [k:int | k >= i; k >= j; k == i || k == j] int(k)

// --- Genis (64 bit) carpim ---
// C karsiligi `long long`dur: `long` Windows'ta 32 bittir, `long long` C99'dan beri her sistemde en az 64 bit.
// int carpimi int'e sigmayan yerler icin (gfx_cpu/edge_pure). Sonuc tipte [-2^53, 2^53] icindedir: 64 bitte tasmaz ve
// binary64'e donusumu kesindir. Carpim dogrusal olmadigindan deger MUL kanitiyla verilir (cozucu yalniz p'yi gorur).
stadef WIDE_MAX = 9007199254740992
fun{} wide_mul{i,j,p:int | ~WIDE_MAX <= p; p <= WIDE_MAX}(pf: MUL(i, j, p) | x: int(i), y: int(j)):<> llint(p)

// --- Ekran araligi ayristiricilari (sys/screen_px.sats) ---
// Pencere olayindan gelen tamsayi canvas/ui girisinde BIR kez aralik tipine cevrilir; aralik disi deger @(false, 0)'dir
// (gorunur ret: cagiran bool'u denetler ve reti veri olarak kabuga dondurur; sessiz kirpma yok).
staload "sys/screen_px.sats"

// Ret kolunda dolgu degeri bayrakla tipte bagli (b || k == 0; deger her uc aralikta da 0'dir).
typedef ScreenExtentTry = [b:bool][k:nat | k <= SCREEN_PX_MAX; b || k == 0] @(bool(b), int(k))
typedef ScreenPosTry =
    [b:bool][k:int | ~SCREEN_PX_MAX <= k; k <= SCREEN_PX_MAX; b || k == 0] @(bool(b), int(k))
typedef WheelStepTry = [b:bool][k:int | ~1 <= k; k <= 1; b || k == 0] @(bool(b), int(k))

fun{} screen_extent_try(i: int):<> ScreenExtentTry
fun{} screen_pos_try(i: int):<> ScreenPosTry
fun{} wheel_step_try(i: int):<> WheelStepTry

overload +with bounded_add of 30
overload -with bounded_sub of 30
overload * with bounded_mul of 30
overload ~with bounded_neg of 30
overload / with bounded_div of 30
overload mod with bounded_nmod of 30
overload % with bounded_nmod of 30
