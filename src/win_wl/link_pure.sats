// src/win_wl/link_pure.sats
// SAF: baglanti kabugunun (win_wl/wl_link.dats) kararlari ve log metinleri.
staload "sys/screen_px.sats"
staload "sys/time_units.sats"
staload "win/win_event_pure.sats"
staload "win_wl/wire_pure.sats"
staload "win_wl/req_pure.sats"
staload "win_wl/keymap_pure.sats"
staload "win_wl/wl_pure.sats"

// Haritanin boyu; 0: bicim taninmiyor ya da KEYMAP_MAX'i asiyor (harita okunmaz).
fun keymap_len(w: Word):<> natLte(KEYMAP_MAX) = "ext#wl_keymap_len"
// Bicim tablosunun okunan boyu: okuma tamponuyla ayni tavan (4096 satir); fazlasi okunmaz (win_wl/gpu_pure.sats).
fun table_len(w: Word):<> natLte(IN_CAP) = "ext#wl_table_len"
fun extent_of(n: int):<> ScreenExtent = "ext#wl_extent_of"
// Olay, okundugu saatle.
fun ev_input(e: WlEv, now: ClockSec):<!wrt> WinInput = "ext#wl_ev_input"

// Bekleme butcesi: sessiz gecen tur (100 ms) ve bayt gelen tur ayri sayilir. Yalniz tur sayilsaydi parca parca gelen mesajlar
// butceyi beklemeden bitirirdi; yalniz sessizlik sayilsaydi hic susmayan bir bilesimci acilisi sonsuza dek tutardi.
#define IDLE_TURNS 50
#define BUSY_TURNS 100000
typedef Budget(i:int, b:int) = @{idle = int(i), busy = int(b)}
fun budget_left{i,b:nat | i <= IDLE_TURNS; b <= BUSY_TURNS}(b: Budget(i, b)):<> bool(i + b > 0) = "ext#wl_budget_left"
// Bir tur harcanir: toplam her turda azalir (bekleyisin olcusu). Ikisinden biri bitince butce biter.
fun budget_spend{i,b:nat | i <= IDLE_TURNS; b <= BUSY_TURNS; i + b > 0}(b: Budget(i, b), moved: bool):<> [i2,b2:nat | i2 <= i; b2 <= b; i2 + b2 < i + b] Budget(i2, b2) = "ext#wl_budget_spend"

// Paylasilan bellek adinin sayisi: surec numarasi (Linux: <= 2^22) ve deneme; ayni surecin denemeleri farkli sayi verir.
fun name_tag(pid: int, k: natLt(4)):<> natLte(33554432) = "ext#wl_name_tag"

// Imlec goruntusunun baytlari: (x, y) pikselinin yeri havuzun icindedir (tipte).
fun cursor_at{c,x,y:nat | 24 <= c; c <= 72; x < c; y < c}(c: int(c), x: int(x), y: int(y)):<> [i:nat | i + 4 <= CURSOR_BYTES] int(i)
    = "ext#wl_cursor_at"
fun cursor_draw(b: !Bytes(CURSOR_BYTES), c: [c:nat | 24 <= c; c <= 72] int(c)):<!wrt> void = "ext#wl_cursor_draw"

// Acilista beklenen durum. GoalLost: baglanti koptu, beklenmez.
datatype Goal =
    | GoalSynced        // globaller geldi
    | GoalConfigured    // ilk configure geldi
    | GoalGpu           // ekran karti geri bildirimi tamamlandi
datatype GoalFate =
    | GoalMet
    | GoalWaiting
    | GoalLost
fun goal_fate(r: &WlRec, g: Goal):<> GoalFate = "ext#wl_goal_fate"

fun lost_line(l: WlLost):<> string = "ext#wl_lost_line"
