// src/sys/mem_io.sats
// G25 ayirici sayaclari: ATS tahsislerinin tamami (ATS_MEMALLOC_USER) src/sys/memalloc.c'deki tek sayan
// ayiricidan gecer. Gerceklemeler sys/libc.dats'tadir (C baglamalari orada).
// Sinir: X11/GL/libc ic tahsisleri sayilmaz; sayac sizintiyi SINAR, sizintisizligi ispatlamaz (G07, G08).
staload "sys/log_io.sats"
staload "sys/fs_io.sats"

// Canli (serbest birakilmamis) ATS blok sayisi: [0, INT_MAX] (alt tasma ayiricida durdurulur; C sayaci INT_MAX'a
// doyurularak int dondurulur: memalloc.c mp_mem_live_blocks).
fun mem_live_blocks(): [n:nat | n <= 2147483647] int(n)
// MINEPAINT_MEMCHECK=1: stderr'e tek satir {"level":"info","event":"mem_live","blocks":N,"bytes":M}.
// MINEPAINT_MEMCHECK=2: once her canli blok icin {"level":"info","event":"mem_live_block",...} (site =
// tahsis eden fonksiyonun donus adresi; addr2line ile cozulur), sonra ayni ozet satiri. Baska deger: sessiz.
// MINEPAINT_MEMCHECK=3: 1 ile ayni ozet satiri; ek olarak mem_alloc_mark satirlari.
// Ortam degiskeni FS_IO ile, yazim LOG_IO ile yapilir; sys/effect_root.dats env_close cagirir.
fun mem_live_report(pfl: !LOG_IO, pff: !FS_IO |): void
// MINEPAINT_MEMCHECK=3 iken stderr'e {"level":"info","event":"mem_allocs","phase":<phase>,"calls":N}: N = surecin
// basindan beri basarili ATS tahsis cagrisi sayisi (azalmaz; memalloc.c). Baska degerde sessiz. Olay dongusu
// (window/events.dats) donguden once ve sonra yazar: iki N esitse dongu icinde hic tahsis yapilmamistir.
fun mem_alloc_mark(pfl: !LOG_IO, pff: !FS_IO | phase: string): void
