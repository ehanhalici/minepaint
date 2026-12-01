// G09/G27: uretecin saklanan okuma konumu tipte [~1, KK] (RngPos): bozuk konum temsil edilemez, okuma yeniden
// denetlemez (eski next_live calisma zamani denetimi + olumcul dal kaldirildi).
// modul: draw_engine
// beklenen: unsolved constraint: .*S2Ecst\(<=\); S2EVar\([0-9]+->S2Eintinf\(11\)\)
staload "draw_engine/rng.sats"

fn bad(): RngPos = 11
