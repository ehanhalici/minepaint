#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
staload "draw_engine/setting_id.sats"
#include "sys/airlock.hats"
#include "sys/arena.hats"

// Ters tablo (veri): indeks -> varyant. Sira setting_ix ile ayni.
// Ters tablo (indeks -> varyant) dosya duzeyinde degil yigin dizisidir: tahsis yok (G25), her cagrida kurulur.
fn setting_tab_at(k: Ix(65)): SettingId = let
    var tab = @[@{v = SettingId}][65](
        @{v = SetOpaque()},
        @{v = SetOpaqueMultiply()},
        @{v = SetOpaqueLinearize()},
        @{v = SetRadiusLogarithmic()},
        @{v = SetHardness()},
        @{v = SetSoftness()},
        @{v = SetAntiAliasing()},
        @{v = SetDabsPerBasicRadius()},
        @{v = SetDabsPerActualRadius()},
        @{v = SetDabsPerSecond()},
        @{v = SetGridmapScale()},
        @{v = SetGridmapScaleX()},
        @{v = SetGridmapScaleY()},
        @{v = SetRadiusByRandom()},
        @{v = SetSpeed1Slowness()},
        @{v = SetSpeed2Slowness()},
        @{v = SetSpeed1Gamma()},
        @{v = SetSpeed2Gamma()},
        @{v = SetOffsetByRandom()},
        @{v = SetOffsetY()},
        @{v = SetOffsetX()},
        @{v = SetN21()},
        @{v = SetN22()},
        @{v = SetN23()},
        @{v = SetN24()},
        @{v = SetN25()},
        @{v = SetN26()},
        @{v = SetN27()},
        @{v = SetN28()},
        @{v = SetN29()},
        @{v = SetN30()},
        @{v = SetSlowTracking()},
        @{v = SetSlowTrackingPerDab()},
        @{v = SetTrackingNoise()},
        @{v = SetColorH()},
        @{v = SetColorS()},
        @{v = SetColorV()},
        @{v = SetN37()},
        @{v = SetChangeColorH()},
        @{v = SetChangeColorL()},
        @{v = SetN40()},
        @{v = SetChangeColorV()},
        @{v = SetN42()},
        @{v = SetN43()},
        @{v = SetPaintMode()},
        @{v = SetN45()},
        @{v = SetN46()},
        @{v = SetN47()},
        @{v = SetN48()},
        @{v = SetN49()},
        @{v = SetEraser()},
        @{v = SetStrokeThreshold()},
        @{v = SetStrokeDurationLog()},
        @{v = SetStrokeHoldtime()},
        @{v = SetN54()},
        @{v = SetN55()},
        @{v = SetEllipticalDabRatio()},
        @{v = SetEllipticalDabAngle()},
        @{v = SetDirectionFilter()},
        @{v = SetLockAlpha()},
        @{v = SetColorize()},
        @{v = SetPosterize()},
        @{v = SetPosterizeNum()},
        @{v = SetSnapToPixel()},
        @{v = SetPressureGainLog()}
    )
    val e = tab[k]
in
    e.v
end

implement setting_try(i) = let
    val @(ok, k) = ix_try(i, 65)
in
    @(ok, setting_tab_at(k))
end

implement setting_of(i) = let
    val @(ok, v) = setting_try(i)
in
    if ok then
        v
    else
        anth_die_box{SettingId}(DieContractViolation())
end

// Tam kapsamli tablo: varyant basina bir kol (veri tablosu; R17 istisnasi).
implement setting_ix(s) =
    case+ s of
    | SetOpaque() => 0
    | SetOpaqueMultiply() => 1
    | SetOpaqueLinearize() => 2
    | SetRadiusLogarithmic() => 3
    | SetHardness() => 4
    | SetSoftness() => 5
    | SetAntiAliasing() => 6
    | SetDabsPerBasicRadius() => 7
    | SetDabsPerActualRadius() => 8
    | SetDabsPerSecond() => 9
    | SetGridmapScale() => 10
    | SetGridmapScaleX() => 11
    | SetGridmapScaleY() => 12
    | SetRadiusByRandom() => 13
    | SetSpeed1Slowness() => 14
    | SetSpeed2Slowness() => 15
    | SetSpeed1Gamma() => 16
    | SetSpeed2Gamma() => 17
    | SetOffsetByRandom() => 18
    | SetOffsetY() => 19
    | SetOffsetX() => 20
    | SetN21() => 21
    | SetN22() => 22
    | SetN23() => 23
    | SetN24() => 24
    | SetN25() => 25
    | SetN26() => 26
    | SetN27() => 27
    | SetN28() => 28
    | SetN29() => 29
    | SetN30() => 30
    | SetSlowTracking() => 31
    | SetSlowTrackingPerDab() => 32
    | SetTrackingNoise() => 33
    | SetColorH() => 34
    | SetColorS() => 35
    | SetColorV() => 36
    | SetN37() => 37
    | SetChangeColorH() => 38
    | SetChangeColorL() => 39
    | SetN40() => 40
    | SetChangeColorV() => 41
    | SetN42() => 42
    | SetN43() => 43
    | SetPaintMode() => 44
    | SetN45() => 45
    | SetN46() => 46
    | SetN47() => 47
    | SetN48() => 48
    | SetN49() => 49
    | SetEraser() => 50
    | SetStrokeThreshold() => 51
    | SetStrokeDurationLog() => 52
    | SetStrokeHoldtime() => 53
    | SetN54() => 54
    | SetN55() => 55
    | SetEllipticalDabRatio() => 56
    | SetEllipticalDabAngle() => 57
    | SetDirectionFilter() => 58
    | SetLockAlpha() => 59
    | SetColorize() => 60
    | SetPosterize() => 61
    | SetPosterizeNum() => 62
    | SetSnapToPixel() => 63
    | SetPressureGainLog() => 64
