// G07/G25/G27: surec omurlu durum dogrusal sahiplidir. Canvas arenasi (firca arenasini da tasir) kapanista
// canvas_arena_free ile birakilmadan kapsam disina dusurulemez: sizinti derleme hatasidir (eskiden arenalar dosya
// duzeyinde `val` idi ve cikista hic serbest birakilmiyordu).
// modul: app
// beklenen: linear dynamic variable \[ca\$[0-9]+\(-1\)\] needs to be consumed .*S2Ecst\(CanvasArena\)
staload "draw_engine/brush_view.sats"
staload "canvas/canvas.sats"

fn leak{nb:pos}(ba: BrushArena(nb)): void = let
    val ca = canvas_arena_new(ba)
in
    ()
end
