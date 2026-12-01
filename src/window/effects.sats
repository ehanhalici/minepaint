// src/window/effects.sats
// Kabugun etki yorumlayicisi (G22): cekirdegin tipli istegini `Need(k)` dosya sistemi ve gunluk kanitlariyla
// yerine getirir ve ayni turden yaniti `Answer(k)` dondurur. FS_IO/LOG_IO yalniz kabukta (window) tutulur.
staload "sys/fs_io.sats"
staload "sys/log_io.sats"
staload "effect/need.sats"

fun perform{k:int}(fsio: !FS_IO, logio: !LOG_IO | n: Need(k)): Answer(k) = "ext#effect_perform"
// Kaydetme bastirildiginda (SavePolicy != SaveAllowed) nedeni tek satir olarak kaydeder; SaveAllowed satir yazmaz.
// Oturum log metinlerinin tamami effects.dats icindedir.
fun report_save_suppressed(logio: !LOG_IO | p: SavePolicy): void = "ext#report_save_suppressed"
