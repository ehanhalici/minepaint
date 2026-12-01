// G09/G27: egri nokta sayisi tipte CurveN'dir (0 ya da [2, 64]): tek noktali egri (eski anth_require(n != 1))
// ve 64'u asan sayi yukleme yuzune verilemez.
// modul: draw_engine
// beklenen: unsolved constraint: .*S2Ecst\(!=\); S2EVar\([0-9]+->S2Eintinf\(1\)\)
staload "draw_engine/brush_view.sats"
staload "draw_engine/brush_load.sats"
staload "draw_engine/setting_id.sats"
staload "draw_engine/input_id.sats"

fn bad{b,n:nat | b < n}(b: BrushId(b), ba: !BrushArena(n)): void =
    draw_engine_brush_set_mapping_n(b, SetOpaque(), InPressure(), 1, ba)
