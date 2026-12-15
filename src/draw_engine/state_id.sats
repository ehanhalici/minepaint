// Brush state identity. Tags 0..43 are the state slots.
datatype BrushState =
    | StX
    | StY
    | StPressure
    | StPartialDabs
    | StN4 (* libmypaint STATE_ACTUAL_RADIUS: ham durum dizisinde degil, tipli yuvada (brush.dats g_radius) *)
    | StN5
    | StN6
    | StN7
    | StN8
    | StN9
    | StN10
    | StN11
    | StN12
    | StN13
    | StActualX
    | StActualY
    | StNormDxSlow
    | StNormDySlow
    | StNormSpeed1Slow
    | StNormSpeed2Slow
    | StStroke
    | StStrokeStarted
    | StCustomInput (* libmypaint STATE_CUSTOM_INPUT: custom girdisinin yavaslatilmis degeri (brush.dats custom_input_follow) *)
    | StN23
    | StActualEllipticalDabRatio
    | StActualEllipticalDabAngle
    | StN26
    | StN27
    | StN28
    | StN29
    | StViewzoom
    | StViewrotation
    | StN32
    | StN33
    | StN34
    | StFlip
    | StN36
    | StN37
    | StN38
    | StN39
    | StDabsPerBasicRadius
    | StDabsPerActualRadius
    | StDabsPerSecond
    | StN43

// Tag kodlari yalniz bu sinirda: ix = tipli indeks (derleme zamaninda < 44). Ham int'ten ayristirici yoktur.
typedef StateIx = [k:nat | k < 44] int(k)

fun state_ix(id: BrushState):<> StateIx = "ext#"
