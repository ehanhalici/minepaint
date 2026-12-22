// check_rules.py --selftest fiksturu (R3/R18). `beklenen: KURAL` isaretli satirlar raporlanmali.
// Bu dosya tip denetiminden gecmez ve gecmesi gerekmez (yalniz metin kurallari).
staload "sys/capability.sats"

praxi forged_axiom(): ENV_IO(2) // beklenen: R3
fun leak_auth(): CAP_AUTH_WINDOW // beklenen: R18
fn forge(): (WIN_IO(1) | void) = (EFF_GFX() | ()) // beklenen: R18
