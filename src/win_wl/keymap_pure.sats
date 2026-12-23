// src/win_wl/keymap_pure.sats
// SAF: bilesimcinin gonderdigi tus haritasinin (xkb_v1 metni) ayristiricisi ve tus cozumu. Metin dis veridir: her bayt dizisi
// icin okuma sinir icinde kalir, dongu biter (her sozcuk en az bir bayt ilerler) ve sonuc tanimlidir.
//
// Uygulamanin bildigi tuslar az oldugundan yalniz onlar cikarilir (KeyCls). Tus basina 4 grup (klavye duzeni) ve 2 seviye
// (Shift'siz, Shift'li) tutulur. Tel uzerindeki tus kodu evdev'dir; haritadaki kod 8 fazlasidir.
staload "win_wl/wire_pure.sats"
staload "win/win_event_pure.sats"

#define KEYMAP_MAX 1048576   // daha buyuk harita reddedilir (yaygin duzenler ~64 KB)
#define KEY_CODES 256
#define KEY_GROUPS 4
#define KEY_ENTS 1024        // KEY_CODES * KEY_GROUPS

// Tus sinifi: rakam, a-f ve z ASCII kodu; 8 geri, 13 enter, 27 Escape, 32 bosluk; 0 baska.
typedef KeyCls = natLte(127)
typedef KeyEnt = @{c0 = KeyCls, c1 = KeyCls}
vtypedef KeyTab = arrayptr(KeyEnt, KEY_ENTS)
// Ayristirma sirasinda tus adlari (<AE01> gibi, en cok 4 bayt, sozcuge paketli; 0 = ad yok).
vtypedef KeyNames = arrayptr(Word, KEY_CODES)

// Haritada Escape ve bosluk bulunduysa kullanilir; degilse tablo ABD tus konumlariyla doldurulur.
datatype KeymapFate =
    | KeymapUsed
    | KeymapFallback

fun keymap_parse{n:nat | n <= KEYMAP_MAX}(
    b: &(@[Byte][n]),
    n: int(n),
    names: !KeyNames,
    t: !KeyTab
):<!wrt> KeymapFate = "ext#wl_keymap_parse"
fun keymap_us(t: !KeyTab):<!wrt> void = "ext#wl_keymap_us"

// Basilan tusun adi ve yazdigi karakter. mods: Shift 1 + Control 4; group: etkin duzen.
// Etkin duzende sinifi olmayan tus icin oteki duzenlere bakilir (Kiril duzeninde Ctrl+Z).
typedef KeyHit = @{name = KeyName, ch = natLte(127)}
fun key_hit(t: !KeyTab, key: Word, mods: natLte(5), group: Word):<> KeyHit = "ext#wl_key_hit"
