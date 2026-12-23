// src/win_wl/pump.sats
// Baglantinin bir turu: bekleyen istekler gonderilir, gelen baytlar alinir, butun tam mesajlar islenir (saf adim wl_step) ve
// adimin kabuga biraktigi is yapilir. Kopan baglanti bir kez loglanir; ondan sonra soket kullanilmaz.
staload "sys/capability.sats"
staload "sys/log_io.sats"
staload "win_wl/link_pure.sats"
staload "win_wl/wl_pure.sats"
staload "win_state.sats"

fun link_lose(logio: !LOG_IO | r: &WlRec, l: WlLost):<!exn,!ref,!wrt> void = "ext#wl_link_lose"
// ms: ilk bayt icin en uzun bekleme. Donus: bayt geldi mi.
fun link_pump(logio: !LOG_IO, cio: !WIN_IO(0) | l: !WinLinkState, ms: natLte(1000)):<!exn,!ref,!wrt> bool = "ext#wl_link_pump"
// Acilis: hedef duruma varana dek; toplam 5 saniye sessizlikte vazgecilir (link_pure.sats Budget).
fun link_settle(logio: !LOG_IO, cio: !WIN_IO(0) | l: !WinLinkState, g: Goal):<!exn,!ref,!wrt> bool = "ext#wl_link_settle"
