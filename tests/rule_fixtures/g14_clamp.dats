// check_rules.py --selftest fiksturu (G14a/G14b/G14c). `beklenen: KURAL` isaretli satirlar raporlanmali.
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"

fn fx_silent(x: int): int = airlock_nat(imax(0, x)) // beklenen: G14a G14b

fn fx_silent2(x: int): int = airlock_nat( // beklenen: G14a
    max(0, x)) // beklenen: G14b

fn fx_max(x: int): int = max(0, x) // beklenen: G14b

fn fx_lower(x: int): int = if x < 0 then 0 else x // beklenen: G14b

fn fx_upper(x: int, m: int): int = if x > m then m else x // beklenen: G14b

fn fx_range(c: int): int = if c < 1 then 1 else if c > 100 then 100 else c // beklenen: G14b

fn fx_justified(x: int): int =
    (* clamp: yerlesim durumu, kullanici girdisi degil *)
    if x < 0 then 0 else x

fn fx_justified_same(x: int): int = imax(0, x) (* clamp: ayni satirda gerekce *)

// kirpma degil: farkli sabit dondurur (ret dali)
fn fx_reject(x: int): int = if x < 0 then ~1 else x

// kirpma degil: iki degiskenin buyugu
fn fx_bigger(a: int, b: int): int = max(a, b)

fn fx_logs(): void = let
    val () = prerr("event=load status=rejected reason=bad_line fallback=ignore_line")
    val () = prerr("event=load status=rejected reason=bad_line") // beklenen: G14c
    val () = prerr("event=load status=rejected fallback=defaults") // beklenen: G14c
    val () = prerr("{\"event\":\"x\",\"status\":\"rejected\",\"reason\":\"r\",\"fallback\":\"f\"}")
    val () = prerr("{\"event\":\"x\",\"status\":\"rejected\",\"reason\":\"r\"}") // beklenen: G14c
    // status=rejected yorumda: sayilmaz
in () end
