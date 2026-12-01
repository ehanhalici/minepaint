// src/sys/mem_io.sats
// G25 ayirici sayaclari: ATS tahsislerinin tamami (ATS_MEMALLOC_USER) src/sys/memalloc.c'deki tek sayan
// ayiricidan gecer. Gerceklemeler sys/libc.dats'tadir (C baglamalari orada).
// Sinir: X11/GL/libc ic tahsisleri sayilmaz; sayac sizintiyi SINAR, sizintisizligi ispatlamaz (G07, G08).
staload "sys/log_io.sats"
staload "sys/fs_io.sats"

// Canli (serbest birakilmamis) ATS blok sayisi; negatif olmaz (alt tasma ayiricida durdurulur).
fun mem_live_blocks(): [n:nat] int(n)
// Canli ATS bloklarinin kullanici bayt toplami (baslik haric).
fun mem_live_bytes(): [n:nat] lint(n)
// MINEPAINT_MEMCHECK=1: stderr'e tek satir {"level":"info","event":"mem_live","blocks":N,"bytes":M}.
// MINEPAINT_MEMCHECK=2: once her canli blok icin {"level":"info","event":"mem_live_block",...} (site =
// tahsis eden fonksiyonun donus adresi; addr2line ile cozulur), sonra ayni ozet satiri. Baska deger: sessiz.
// Ortam degiskeni FS_IO ile, yazim LOG_IO ile yapilir; sys/effect_root.dats env_close cagirir.
fun mem_live_report(pfl: !LOG_IO, pff: !FS_IO | ): void
