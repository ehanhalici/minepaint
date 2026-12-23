// G22/G27: X olayi yanitini (Reply(nk_event, WinInput)) bekleyen saf olay adimina bakis yaniti verilemez; yuk tipi ayni
// (WinInput) olsa bile tur indeksi eslesmelidir.
// modul: window
// beklenen: unsolved constraint: .*S2Eeqeq\(S2Eintinf\(5\); S2Eintinf\(4\)\)
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "effect/need.sats"
staload "window/input.sats"
staload "canvas/canvas.sats"
staload "ui/ui.sats"
staload "win/win_event_pure.sats"
staload "window/step_pure.sats"

fn bad{n,nb:int}(
    m: &AppModel,
    r: Reply(nk_peek, WinInput),
    c: CanvasIn(n),
    ca: !CanvasArena(n, nb),
    inp: !InputState,
    u: &UiState
): EventPlan = app_on_event(m, r, c, ca, inp, u)
