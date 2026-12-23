// src/sys/mem_io.sats
// Bellek etkisi: baslangictan SONRA yeni bellek istemek MEM_IO kanitini odunc alir. Kanit yalniz env_open'da dogar
// (sys/effect_root.dats), yani imzasinda MEM_IO olmayan bir islev kosarken bellek isteyemez; istenen yerlerin tablosu
// scripts/check_tailcall.py T006'dadir. Istek basarisiz olabilir: sonuc TIPTEDIR (gfx_cpu/mem.sats: istenen boy ya da
// sifir oge) ve denetlenmeden kullanilamaz; surec bellek bitince durmaz.
staload "sys/capability.sats"

stadef MEM_IO = ENV_IO(3)
