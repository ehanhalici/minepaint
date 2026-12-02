// src/sys/bounded_int.sats
// Tasmasi tipte kanitlanan tamsayi islemlerinin yuzu (G20'nin statik hali). Gerceklemesi sys/bounded_int.hats'tadir:
// kullanan birim o dosyayi #include eder (yuz + sablon govdeleri birlikte gelir); bu .sats tek basina ice alinmaz.
// `+`, `-`, `*`, tekli `~`, `/`, `mod` ve `%` indeksli int (int(i)) uzerinde asagidaki islemlere cozulur (oncelik 30 >
// prelude g1int_* 20): sonucun [INT_MIN, INT_MAX] icinde oldugunu (bolmede: bolen pozitif, bolunen dogal; sifira
// bolme ve INT_MIN / -1 tipte yok) cozucu her cagri yerinde kanitlamak zorundadir (`unsolved constraint` = derleme
// hatasi). Islemler bos argumanli sablondur (`fun{}`): sablon govdesinden (ui/scene.dats sahne sablonlari)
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

// --- Ekran araligi ayristiricilari (sys/screen_px.sats) ---
// X olayindan gelen tamsayi canvas/ui girisinde BIR kez aralik tipine cevrilir; aralik disi deger @(false, 0)'dir
// (gorunur ret: cagiran bool'u denetler ve reti veri olarak kabuga dondurur; sessiz kirpma yok).
staload "sys/screen_px.sats"

fun{} screen_extent_try(i: int):<> @(bool, ScreenExtent)
fun{} screen_pos_try(i: int):<> @(bool, ScreenPos)
fun{} wheel_step_try(i: int):<> @(bool, WheelStep)

overload +with bounded_add of 30
overload -with bounded_sub of 30
overload * with bounded_mul of 30
overload ~with bounded_neg of 30
overload / with bounded_div of 30
overload mod with bounded_nmod of 30
overload % with bounded_nmod of 30
