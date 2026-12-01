// check_rules.py --selftest fiksturu (R3/R18). `beklenen: KURAL` isaretli satirlar raporlanmali.
// Bu dosya tip denetiminden gecmez ve gecmesi gerekmez (yalniz metin kurallari).
staload "sys/capability.sats"

praxi forged_axiom(): CAP(KIND_FS, 0) // beklenen: R3
fun leak_auth(): CAP_AUTH_LAYER // beklenen: R18
fn forge(): (CAP(KIND_LAYER, 0) | void) = (cap_mint(OWN_LAYER(), unit_p()) | ()) // beklenen: R18
