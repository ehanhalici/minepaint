// tests/preview/preview_glue.dats
// modul: canvas
// Onizleme halkasinin ve geometrisinin (src/canvas/preview_pure.dats) C surucusu icin ince sarmalayicilari: tamsayi kodlari
// alir (tipli indekse BIR kez ayristirir), sonuclari C geri cagrilariyla (pvc_*) verir. Senaryo ve referans model
// tests/preview/preview_main.c'dedir (tests/preview/run.sh derler).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
staload "canvas/surface_target.sats"
staload "canvas/stroke_pure.sats"
staload "canvas/preview_pure.sats"

extern fun pvc_path(start: int, n: int): void = "ext#pvc_path"
extern fun pvc_xy(x: float, y: float): void = "ext#pvc_xy"
extern fun pvc_quad(
    x0: float,
    y0: float,
    x1: float,
    y1: float,
    x2: float,
    y2: float,
    x3: float,
    y3: float
): void = "ext#pvc_quad"
extern fun pvc_plan(start: int, n: int, release: int): void = "ext#pvc_plan"
extern fun pvc_sample(x: float, y: float, p: float, t: double, dt: double): void = "ext#pvc_sample"

fn bool_code(b: bool): int = if b then 1 else 0

extern fun pvt_reset(pv: !Preview): void = "ext#pvt_reset"

implement pvt_reset(pv) = preview_reset(pv)

extern fun pvt_push(pv: !Preview, x: float, y: float, p: float, t: double): void = "ext#pvt_push"

implement pvt_push(pv, x, y, p, t) = preview_push(pv, x, y, p, t)

extern fun pvt_count(pv: !Preview): int = "ext#pvt_count"

implement pvt_count(pv) = preview_count(pv)

extern fun pvt_wanted(erase: int): int = "ext#pvt_wanted"

implement pvt_wanted(erase) =
    if erase > 0 then
        bool_code(preview_wanted(DrawErase()))
    else
        bool_code(preview_wanted(DrawPaint()))

extern fun pvt_advance(pv: !Preview, sx: float, sy: float): void = "ext#pvt_advance"

implement pvt_advance(pv, sx, sy) = preview_advance(pv, sx, sy)

// start ve n geri cagriyla verilir (imleci DEGISTIRMEZ); doner n.
extern fun pvt_path(pv: !Preview, sx: float, sy: float): int = "ext#pvt_path"

implement pvt_path(pv, sx, sy) = let
    val @{sx = _, sy = _, start = st, n = pn} = preview_path(pv, sx, sy)
    val () = pvc_path(st, pn)
in
    pn
end

// 1: pvc_xy yazildi, 0: j aralik disi.
extern fun pvt_point(pv: !Preview, sx: float, sy: float, j: int): int = "ext#pvt_point"

implement pvt_point(pv, sx, sy, j) = let
    val @(ok, jj) = ix_try(j, PREVIEW_CAP + 1)
in
    if ok then let
        val @(x, y) = preview_point(pv, preview_path(pv, sx, sy), jj)
        val () = pvc_xy(x, y)
    in
        1
    end else
        0
end

extern fun pvt_quad(pv: !Preview, sx: float, sy: float, j: int, r: float): int = "ext#pvt_quad"

implement pvt_quad(pv, sx, sy, j, r) = let
    val @(ok, jj) = ix_try(j, PREVIEW_CAP)
in
    if ok then let
        val q = preview_quad(pv, preview_path(pv, sx, sy), jj, r)
        val () = pvc_quad(q.x0, q.y0, q.x1, q.y1, q.x2, q.y2, q.x3, q.y3)
    in
        1
    end else
        0
end

extern fun pvt_fan(cx: float, cy: float, r: float, v: int): int = "ext#pvt_fan"

implement pvt_fan(cx, cy, r, v) = let
    val @(ok, vv) = ix_try(v, PREVIEW_FAN + 2)
in
    if ok then let
        val @(x, y) = preview_fan_vertex(cx, cy, r, vv)
        val () = pvc_xy(x, y)
    in
        1
    end else
        0
end

extern fun pvt_radius(b: float): float = "ext#pvt_radius"

implement pvt_radius(b) = preview_radius(b)

extern fun pvt_alpha(b: float): float = "ext#pvt_alpha"

implement pvt_alpha(b) = preview_alpha(b)

// Plan: pvc_plan(start, n, release); doner release.
extern fun pvt_plan(pv: !Preview, sx: float, sy: float, rx: float, ry: float): int = "ext#pvt_plan"

implement pvt_plan(pv, sx, sy, rx, ry) = let
    val pl = preview_catch_plan(pv, sx, sy, rx, ry)
    val @{path = path, release = rel} = pl
    val @{sx = _, sy = _, start = st, n = pn} = path
    val () = pvc_plan(st, pn, bool_code(rel))
in
    bool_code(rel)
end

// Yetisme ornegi j (kuyruk S'den); 1: pvc_sample yazildi, 0: j aralik disi.
extern fun pvt_catch(pv: !Preview, sx: float, sy: float, j: int): int = "ext#pvt_catch"

implement pvt_catch(pv, sx, sy, j) = let
    val @(ok, jj) = ix_try(j, PREVIEW_CAP)
in
    if ok then let
        val @(pt, dt) = preview_catch_point(pv, preview_path(pv, sx, sy), jj)
        val () = pvc_sample(pt.x, pt.y, pt.pressure, pt.time, dt)
    in
        1
    end else
        0
end

extern fun pvt_release(pv: !Preview, rx: float, ry: float, t: double): void = "ext#pvt_release"

implement pvt_release(pv, rx, ry, t) = let
    val @(pt, dt) = preview_release_point(pv, rx, ry, t)
in
    pvc_sample(pt.x, pt.y, pt.pressure, pt.time, dt)
end
