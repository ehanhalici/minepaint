// src/surf_dx_win32/surf_state.sats
// Direct3D 11 + Win32: cizim yuzeyi (gfx/gfx_win.sats GfxWin). Yuzey aygiti acar ve gfx_win_attach ile cizim durumuna TASIR;
// tasindiktan sonra yeri bostur (GPU_NONE). Hic baglanmadan kapanan yuzey aygiti kendisi birakir.
staload "gfx_state.sats"

datavtype GfxSurface = DX_SURF of (GpuSlot)
