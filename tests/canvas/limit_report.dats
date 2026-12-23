// tests/canvas/limit_report.dats
// modul: window
// Hareket basina dab tavaninin (MAX_DABS_PER_MOTION) uctan uca kare raporu: GERCEK canvas arenasinin ret verisi
// (cv_take_rejects / cv_take_input_reject) kabugun kare sonu raporuyla ayni yoldan (window/step_pure.sats
// frame_reject_kind_at sirasi, frame_reject_due, frame_reject_line) satira cevrilir; satir C yazicisina gider (kabukta
// LOG_IO log_error). Surucu: tests/canvas/dab_limit_report.c. Kapsam disi kalan tek katman: kabugun
// window/events.dats report_frame_rejects govdesindeki log_error cagrisi ve World kutusundan okuma (X/GL kabugu).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
staload "canvas/canvas.sats"
staload "ui/ui.sats"
staload "window/step_pure.sats"

extern fun limit_report_log(line: string): void = "ext#limit_report_log"

// Kabugun report_reject'i ile ayni karar ve metin.
fn report_reject(rj: FrameRejects, k: RejectKind): void =
    if frame_reject_due(rj, k) then
        limit_report_log(frame_reject_line(k))
    else
        ()

fun report_from{k:nat | k <= FRAME_REJECT_KINDS} .<FRAME_REJECT_KINDS-k>. (
    rj: FrameRejects,
    k: int(k)
): void =
    if k < FRAME_REJECT_KINDS then (
        report_reject(rj, frame_reject_kind_at(k));
        report_from(rj, k + 1)
    ) else
        ()

// Kare sonu: canvas retleri okunur (bayraklar temizlenir) ve rapor sirasiyla yazilir. Arayuz retleri bu testte yoktur.
extern fun limit_report_frame{n,nb:int}(ca: !CanvasArena(n, nb)): void = "ext#limit_report_frame"

implement limit_report_frame(ca) =
    report_from(
        @{
            canvas = cv_take_rejects(ca),
            canvas_input = cv_take_input_reject(ca),
            history_overflow = cv_take_history_overflow(ca),
            canvas_memory = cv_take_memory_short(ca),
            surface_memory = false,
            ui = @{panel_size = false, wheel_input = false, text_clip = false}
        },
        0
    )
