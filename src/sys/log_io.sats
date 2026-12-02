// src/sys/log_io.sats
// Hata gunlugu etkisi: stderr'e yazmak LOG_IO kanitini odunc alir (kural R11: stderr yazimi yalniz libc.dats).
// Kanit window_create_and_run'da uretilir.
staload "sys/capability.sats"

stadef LOG_IO = ENV_IO(0)

fun log_error(pf: !LOG_IO | msg: string):<!exn,!ref,!wrt> void = "ext#log_error"
