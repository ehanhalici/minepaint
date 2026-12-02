// src/ui/session.sats
// Oturum dosyasinin saf cekirdegi (gerceklemesi ui/session.dats): satir satir ayristirma/uygulama ve bicimleme.
// Etki (dosya/gunluk) kabuktadir (window/effects.dats); kabuk satiri kendi sabit tamponuna okur ve tipli yanitla
// (effect/need.sats Reply(nk_session_line, int(i))) buraya verir. Satir ya da istek basina tahsis yoktur.
staload "sys/buf.sats"
staload "effect/need.sats"
staload "ui/ui.sats"

// i. satir (tamponda) ayristirilir ve gecerliyse duruma uygulanir. n: simdiye dek yazilmis satir reti (n <= i);
// satir reddedilirse neden ret tamponunun n. yerine yazilir. Donus: yeni ret sayisi (n ya da n + 1).
fun session_load_line{i,n:nat | n <= i; i < session_read_max}(
    r: Reply(nk_session_line, int(i)),
    line: !SessionLine,
    n: int(n),
    rb: !RejectBuf,
    u: &UiState
):<!wrt> [m:int | n <= m; m <= n + 1] int(m) = "ext#session_load_line"

// i. dosya satirini tampona bicimler (session.dats satir sirasi); satir 256 bayta tam sigdiysa true.
fun session_format_line{i:nat | i < session_write_lines}(
    i: int(i),
    line: !SessionLine,
    u: &UiState
):<!wrt> bool = "ext#session_format_line"
