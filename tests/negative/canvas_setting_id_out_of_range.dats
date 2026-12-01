// G09/G27: canvas firca ayari kimligi tipli indekstir (setting_id.sats SettingIx < 65): ham 65 kodu
// cv_set_brush_setting'e verilemez (eski setting_of calisma zamani durusu yerine derleme hatasi).
// modul: ui
// beklenen: unsolved constraint: .*S2Ecst\(<\)
staload "canvas/canvas.sats"

fn bad{n,nb:int}(c: CanvasIn(n), ca: !CanvasArena(n, nb)): void =
    cv_set_brush_setting(c, 65, 1.0f, ca)
