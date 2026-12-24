// src/win/win_event_pure.sats
// SAF VERI YUZU (etki kaniti yok): pencere sisteminden gelen olayin TARAFSIZ bicimi. Pencere arka ucu (src/win_x11,
// src/win_wl) ham olayi sinirda BIR kez buna cozer (win/win.sats win_decode); saf adim (window/step_pure.sats) yalniz bunu
// gorur ve hangi pencere sisteminde calistigini bilmez.
staload "sys/screen_px.sats"
staload "sys/time_units.sats"
staload "window/input.sats"

datatype WinEvKind =
    | WevConfigure
    | WevClient
    | WevKeyPress
    | WevKeyRelease
    | WevPen
    | WevButtonPress
    | WevButtonRelease
    | WevMotion
    | WevOther
    | WevOutOfRange
    | WevFocusOut
    | WevExpose

// Tus sinirda bir kez ad'a cozulur.
datatype KeyName =
    | KeyEscape
    | KeySpace
    | KeyUndo
    | KeyRedo
    | KeyOtherName

// Pencere yoneticisinin istegi: pencereyi kapat (X11: WM_DELETE_WINDOW; Wayland: xdg_toplevel.close), baska bir ileti ya da
// "oturum kapanabilir, ayarlari simdi yaz" (yalniz Windows: WM_QUERYENDSESSION; program acik kalir, oturum kapanmayabilir).
datatype ClientMsg =
    | ClientClose
    | ClientOtherMsg
    | ClientSave

// Cozulmus olay. Alanlarin anlami ture gore: Configure w/h = yeni pencere genislik/yukseklik; isaretci olaylari x/y =
// pencere koordinati (fiziksel piksel); button = basilan ya da birakilan tus (tuvale ve arayuze gitmeyen tus BtnNone);
// held = hareketteki basili tus (saf adim okumaz: hareketin jesti basmada sabitlenir); key/key_time = KeyPress/KeyRelease;
// client = Client verisi; Pen = kalem ornegi (veri arka uctadir, win_pen_sample okur); FocusOut (odak kaybi) ve Expose
// (pencere icerigi kayboldu) alan tasimaz. now = olay okundugu andaki saat (ClockSec; CLOCK_IO, kabukta okunur; kare
// zamanlamasi, arayuz animasyonu ve kalem zaman asimi icin).
// etime = olayin pencere sistemindeki zamani (EventSec; isaretci olaylarinin 32 bit milisaniyesi / 1000, sinirda BIR kez
// cozulur; baska turde 0.0). Iki taban sys/time_units.sats etiketli kayitlaridir: birinin yerine digeri derlenmez. Vurus
// zamani YALNIZ bundan gelir: kuyrukta birikmis hareket olaylari okuma anindan degil olusma anindan zamanlanir. Sayac 32
// bit oldugundan ~49.7 gunde sarar: sarmada ya da geri giden zamanda vurus ici gecen sure negatif olur ve
// canvas/stroke_pure.dats segment_of onu 0.1 ms'ye kirpar (mevcut kirpma).
// Kullanilmayan alanlar sifir/varsayilan degerdir ve o turde okunmaz.
// Boyut ve konum dis veridir; arka uc onlari BIR kez aralik tiplerine ayristirir (sys/screen_px.sats: boyut
// [0, SCREEN_PX_MAX], konum [-SCREEN_PX_MAX, SCREEN_PX_MAX]). Aralik disi deger olayi WevOutOfRange yapar: saf adim olayi
// uygulamaz ve kabuk tek satir loglar (FollowRejectInput, event_reject_line). Bu araliklardan saf adimin tamsayi
// aritmetigi (kenar cubugu konumu, tuval genisligi) tasmasiz kanitlanir.
typedef WinInput = @{
    kind = WinEvKind,
    x = ScreenPos,
    y = ScreenPos,
    w = ScreenExtent,
    h = ScreenExtent,
    button = MouseBtn,
    held = HeldButton,
    key = KeyName,
    key_time = ulint,
    // Yazilan karakter (KeyPress): 0-9, a-f ASCII kodu, 8 geri, 13 enter; baska tus 0 (ayarlar penceresi hex alani).
    ch = int,
    client = ClientMsg,
    now = ClockSec,
    etime = EventSec
}

fun win_input_blank(k: WinEvKind, now: ClockSec):<> WinInput = "ext#win_input_blank"

// Kuyruktaki siradaki olaya tuketmeden bakis (bosluk tusu otomatik tekrari): present = kuyrukta en az bir olay vardi;
// is_press / key / key_time yalniz present iken anlamlidir.
typedef PeekInfo = @{
    present = bool,
    is_press = bool,
    key = KeyName,
    key_time = ulint
}

// Bekleyen olay sayisi dis veridir ve sinirda dogal sayiya ayristirilmis haliyle gelir: @(false, 0) = negatif sayi (ret).
// Dolgu degeri bayrakla tipte bagli: bayrak `bool(b)`, deger `int(n)`, b || n == 0 (sys/arena.hats NatTry ile ayni sekil).
typedef PendingCount = [b:bool][n:nat | b || n == 0] @(bool(b), int(n))
