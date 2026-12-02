// src/draw_engine/brush_settings.sats
// Brush ayar metaverisi yuzu: ayar kimligine gore varsayilan taban deger (draw_engine/brush_settings.dats).

// Ayar indeksi tipte [0, 65) araligindadir (cagiran tipli SettingIx dongusu); calisma zamani denetimi yok.
fun minepaint_brush_setting_def{i:nat | i < 65}(
    id: int(i)
):<> float = "ext#minepaint_brush_setting_def"
