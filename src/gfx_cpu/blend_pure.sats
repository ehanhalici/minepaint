// src/gfx_cpu/blend_pure.sats
// SAF: tile pikseline karisim ve onun ispati. Gerceklemesi blend_pure.hats'tadir (sablon; dongu govdesinde satir ici
// acilir, boylece derleyici donguyu vektorlestirir).
//
//   c' = (cq * s + 128 * c * (65536 - s) + 2^22) / 2^23        (tek yuvarlama: en yakina)
//
// cq / 128 hedef renk (0..255), s / 65536 kapsamadir. TIPTE kanitlanan: ara deger int'e sigar (en cok 32640 * 65536 +
// 2^22 < 2^31), sonuc [0, 255] icindedir ve r', g', b' <= a' (on-carpilmis degismez korunur). s = 0 iken c' = c (CBMC:
// tests/proofs/kern_gfx_cpu.c), yani kapsama disi piksel degismez.
staload "gfx_cpu/px.sats"

// Kanitli carpim: sonucun int'e sigdigi MUL kanitindan gelir (carpim dogrusal degildir; cozucu yalniz p'yi gorur).
fun{} mul_bounded{i,j,p:int | ~2147483648 <= p; p <= 2147483647}(pf: MUL(i, j, p) | x: int(i), y: int(j)):<> int(p)

// c <= hi ve k >= 0 ise 0 <= c * k <= hi * k.
prfun mul_mono{c,hi:nat | c <= hi}{k:nat}{p,q:int}(pf: MUL(c, k, p), qf: MUL(hi, k, q)): [0 <= p; p <= q] void

fun{} blend_px{ca,cr,cg,cb:nat | ca <= CQ_MAX; cr <= ca; cg <= ca; cb <= ca}{s:nat | s <= COVER_MAX}{a,r,g,b:nat |
    a <= 255;
    r <= a;
    g <= a;
    b <= a
}(d: TilePixelI(a, r, g, b), c: SrcI(ca, cr, cg, cb), s: int(s)):<> TilePixel
