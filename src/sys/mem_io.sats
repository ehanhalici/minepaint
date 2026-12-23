// src/sys/mem_io.sats
// Bellek etkisi: baslangictan SONRA yeni bellek istemek MEM_IO kanitini odunc alir. Kanit yalniz env_open'da dogar
// (sys/effect_root.dats), yani imzasinda MEM_IO olmayan bir islev kosarken bellek isteyemez; istenen yerlerin tablosu
// scripts/check_tailcall.py T006'dadir. Istek basarisiz olabilir: sonuc TIPTEDIR (MemGot: istenen boy ya da
// sifir oge) ve denetlenmeden kullanilamaz; surec bellek bitince durmaz.
staload "sys/capability.sats"

stadef MEM_IO = ENV_IO(3)

// Istenen dizi: adres NULL degilse n ogelidir, NULL ise SIFIR ogelidir.
vtypedef MemGot(a:t@ype, n:int) = [l:agez][m:nat | (l > null && m == n) || (l == null && m == 0)] arrayptr(a, l, m)

// Sifirli sozcuk dizisi (calloc(3); gerceklemesi sys/libc.dats). arrayptr_free ile birakilir.
fun uint_try{n:pos}(mio: !MEM_IO | n: size_t(n)):<!exn,!ref,!wrt> MemGot(uint, n) = "ext#uint_try"
