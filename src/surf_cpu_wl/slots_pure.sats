// src/surf_cpu_wl/slots_pure.sats
// SAF: ekran tamponu yerlerinin secimi ve eksik bolgeleri. Her tampon KENDI eksik bolgesini tasir: son yazildigindan beri
// goruntude degisen her piksel onun icindedir. Tampon yazilmadan once eksigi ile bu karenin degisimi kopyalanir.
staload "win/image_box.sats"
staload "gfx_cpu/frame_pure.sats"
staload "win_wl/wl_pure.sats"

// Yerin bu karedeki durumu (goruntunun boyuna gore).
datatype SlotUse =
    | UseEmpty        // bellek yok
    | UseReady        // dogru boy, bilesimcide degil
    | UseHeld         // dogru boy, bilesimcide
    | UseOld          // eski boy, bilesimcide degil: birakilabilir
    | UseOldHeld      // eski boy, bilesimcide
fun slot_use(here: bool, same: bool, busy: bool):<> SlotUse = "ext#wl_slot_use"

typedef Uses = @[SlotUse][BUF_N]
// Yeni tampon acilsin mi, nereye: hazir tampon yokken ve dogru boyda ikiden az tampon varken ilk bos yer. BUF_N: hicbiri.
fun slot_to_make(u: &Uses):<> natLte(BUF_N) = "ext#wl_slot_to_make"
// Yazilacak tampon (BUF_N: hepsi bilesimcide, kare atlanir).
fun slot_ready(u: &Uses):<> natLte(BUF_N) = "ext#wl_slot_ready"

// Secim bir yer mi (BUF_N: hicbiri).
fun slot_real{k:int}(k: int(k)):<> bool(k < BUF_N) = "ext#wl_slot_real"

// Kare gonderilmeli mi: degisen piksel var ya da onaylanmamis configure bekliyor.
fun send_due(owed: Clip, a: Clip, b: Clip, pend: bool):<> bool = "ext#wl_send_due"
// Karenin degisimi a ve b dikdortgenlerindedir. Tampona c, a, b goruntuden kopyalandiysa eksigi kalmaz; yoksa eksigi c u a u b olur.
fun slot_missing(c: Clip, a: Clip, b: Clip, copied: bool):<> Clip = "ext#wl_slot_missing"
// Bilesimciye bildirilen hasar: gonderilemeyen karelerin borcu ve bu karenin degisimi, goruntunun icinde.
typedef FrameDmg = @{p = Dmg, q = Dmg}
fun frame_dmg{w,h,n:int | 0 < w; w <= IMAGE_SIDE; 0 < h; h <= IMAGE_SIDE}(owed: Clip, a: Clip, b: Clip, d: ImageDim(w, h, n)):<> FrameDmg
    = "ext#wl_frame_dmg"
// Gonderilen kareden sonra borc kalmaz; gonderilemeyen karenin degisimi borca eklenir.
fun owed_next(owed: Clip, a: Clip, b: Clip, sent: bool):<> Clip = "ext#wl_owed_next"
fun clip_full{w,h,n:int | 0 < w; w <= IMAGE_SIDE; 0 < h; h <= IMAGE_SIDE}(d: ImageDim(w, h, n)):<> Clip = "ext#wl_clip_full"
