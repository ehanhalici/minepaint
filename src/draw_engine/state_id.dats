#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "draw_engine/state_id.sats"
#include "sys/airlock.hats"
#include "sys/arena.hats"

// Ters tablo (veri): indeks -> varyant. Sira state_ix ile ayni.
// Ters tablo (indeks -> varyant) dosya duzeyinde degil yigin dizisidir: tahsis yok (G25), her cagrida kurulur.
fn state_tab_at(k: Ix(44)): BrushState = let
    var tab = @[@{v = BrushState}][44](
        @{v = StX()},
        @{v = StY()},
        @{v = StPressure()},
        @{v = StPartialDabs()},
        @{v = StActualRadius()},
        @{v = StN5()},
        @{v = StN6()},
        @{v = StN7()},
        @{v = StN8()},
        @{v = StN9()},
        @{v = StN10()},
        @{v = StN11()},
        @{v = StN12()},
        @{v = StN13()},
        @{v = StActualX()},
        @{v = StActualY()},
        @{v = StNormDxSlow()},
        @{v = StNormDySlow()},
        @{v = StNormSpeed1Slow()},
        @{v = StNormSpeed2Slow()},
        @{v = StStroke()},
        @{v = StStrokeStarted()},
        @{v = StN22()},
        @{v = StN23()},
        @{v = StActualEllipticalDabRatio()},
        @{v = StActualEllipticalDabAngle()},
        @{v = StN26()},
        @{v = StN27()},
        @{v = StN28()},
        @{v = StN29()},
        @{v = StViewzoom()},
        @{v = StViewrotation()},
        @{v = StN32()},
        @{v = StN33()},
        @{v = StN34()},
        @{v = StFlip()},
        @{v = StN36()},
        @{v = StN37()},
        @{v = StN38()},
        @{v = StN39()},
        @{v = StDabsPerBasicRadius()},
        @{v = StDabsPerActualRadius()},
        @{v = StDabsPerSecond()},
        @{v = StN43()}
    )
    val e = tab[k]
in
    e.v
end

implement state_try(i) = let
    val @(ok, k) = ix_try(i, 44)
in
    @(ok, state_tab_at(k))
end

// Tam kapsamli tablo: varyant basina bir kol (veri tablosu; R17 istisnasi).
implement state_ix(s) =
    case+ s of
    | StX() => 0
    | StY() => 1
    | StPressure() => 2
    | StPartialDabs() => 3
    | StActualRadius() => 4
    | StN5() => 5
    | StN6() => 6
    | StN7() => 7
    | StN8() => 8
    | StN9() => 9
    | StN10() => 10
    | StN11() => 11
    | StN12() => 12
    | StN13() => 13
    | StActualX() => 14
    | StActualY() => 15
    | StNormDxSlow() => 16
    | StNormDySlow() => 17
    | StNormSpeed1Slow() => 18
    | StNormSpeed2Slow() => 19
    | StStroke() => 20
    | StStrokeStarted() => 21
    | StN22() => 22
    | StN23() => 23
    | StActualEllipticalDabRatio() => 24
    | StActualEllipticalDabAngle() => 25
    | StN26() => 26
    | StN27() => 27
    | StN28() => 28
    | StN29() => 29
    | StViewzoom() => 30
    | StViewrotation() => 31
    | StN32() => 32
    | StN33() => 33
    | StN34() => 34
    | StFlip() => 35
    | StN36() => 36
    | StN37() => 37
    | StN38() => 38
    | StN39() => 39
    | StDabsPerBasicRadius() => 40
    | StDabsPerActualRadius() => 41
    | StDabsPerSecond() => 42
    | StN43() => 43
