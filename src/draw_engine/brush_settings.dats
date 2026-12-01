// Brush ayar metaverisi: tipli sabit tablo (brushsettings_fill.hats). Erisim tipli Ix(65) ile (aralik derleme zamaninda).
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/airlock.hats"
#include "sys/arena.hats"
#include "./brushsettings_gen.hats"
staload "draw_engine/brush_settings.sats"

#include "./brushsettings_fill.hats"

implement minepaint_brush_setting_def(id) = (settings_tab_at(id)).def
