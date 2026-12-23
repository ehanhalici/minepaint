// src/win_wl/gpu_pure.sats
// SAF: linux-dmabuf geri bildirimindeki bicim tablosu. Tablo 16 baytlik satirlardir: bicim (32 bit), 4 bayt bos, duzen
// ("modifier", 64 bit). Yalniz XRGB8888 satirlari tutulur; bilesimci hangi satirlari kabul ettigini satir numaralariyla
// (tranche_formats, 16 bit) bildirir. MOD_N'i asan satir atlanir: sonuc yalniz daha az secenektir.
staload "win_wl/wire_pure.sats"

#define MOD_N 64
// Kareler baglantinin ana aygitinda ayrildigindan butun kademelerin (tranche) bicimleri birlesir; `use`: kabul edildi.
typedef ModEnt = @{ix = natLt(65536), hi = Word, lo = Word, use = bool}
vtypedef ModTab = arrayptr(ModEnt, MOD_N)

// Donus: tutulan satir sayisi; tutulanlar t'nin basindadir ve hicbiri henuz kabul edilmemistir.
fun gpu_scan{n:nat | n <= IN_CAP}(b: !Bytes(n), n: int(n), t: !ModTab):<!wrt> natLte(MOD_N) = "ext#wl_gpu_scan"
// [at, at + len) baytlarindaki satir numaralari kabul edildi. c: gpu_scan'in dondurdugu sayi.
fun gpu_mark{at,len:nat | at + len <= IN_CAP}(
    b: !Bytes(IN_CAP), at: int(at), len: int(len), t: !ModTab, c: natLte(MOD_N)
):<!wrt> void = "ext#wl_gpu_mark"
fun mod_at(t: !ModTab, i: natLt(MOD_N)):<> ModEnt = "ext#wl_mod_at"
// DRM_FORMAT_MOD_INVALID: duzeni surucu bilir, acikca soylenmez.
fun mod_implicit(hi: Word, lo: Word):<> bool = "ext#wl_mod_implicit"
