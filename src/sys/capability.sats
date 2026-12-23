// src/sys/capability.sats
// Etki kanitlarinin iki soyut view'u. Genel bir "kanit uret" islevi (cap_mint) ve yetki onermesi YOKTUR: her view'un
// temsili yalniz kaynagi acan sahip dosyada `assume` ile acilir (G03: ad -> tek sahip dosya) ve orada yerel bir
// dataview'dur; kanit yalniz o dosyadaki acilis islevleri uretir, kapanis islevleri tuketir. Baska her yerde view
// soyuttur: uydurulamaz (tests/negative/effect_forge_fs.dats, effect_forge_gl.dats), sessizce dusurulemez
// (dogrusal; effect_drop_outside_owner.dats) ve turler karistirilamaz (statik tur indeksi; effect_kind_mix.dats,
// x_io_with_fs_io.dats, gl_without_cap.dats, effect_owner_wrong_view.dats).
//
//   WIN_IO(k)  sahibi window/window.dats      X_IO = WIN_IO(0) (display_open), GFX_IO = WIN_IO(1) (gfx_start)
//   ENV_IO(k)  sahibi sys/effect_root.dats    LOG_IO = ENV_IO(0), CLOCK_IO = ENV_IO(1), FS_IO = ENV_IO(2),
//                                                 MEM_IO = ENV_IO(3) (env_open)
//
// Kanitlar derlemede silinir (calisma zamani temsili yok). Sahip icinde NE ZAMAN uretildigi (yalniz kaynak gercekten
// acildiginda) sahibin acilis islevinin govdesiyle korunur.

absview WIN_IO(k:int)
absview ENV_IO(k:int)
