// src/effect/need.dats
// Oturum satir retleri tamponu (effect/need.sats RejectBuf): cagiran (kabuk) baslangicta bir kez ayirir, okuma
// boyunca cekirdek yazar, kabuk okur ve loglar, kapanista birakilir. Indeks tipte [0, session_read_max).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "sys/buf.sats"
staload "effect/need.sats"

implement reject_buf_new() = arrayptr_make_elt<SessionReject>(i2sz(4096), RejectUnknownLine())

implement reject_buf_free(b) = arrayptr_free(b)

implement reject_buf_set(b, k, r) = b[k] := r

implement reject_buf_get(b, k) = b[k]
