// src/win_wl/obj_pure.sats
// SAF: nesne tablosu. Istemci numaralari 1..OBJ_CAP-1 (1 = wl_display), sunucu numaralari SRV_BASE + 0..SRV_CAP-1 (kalem
// aygitlari). Bir numara ancak ObjFree iken verilir; yok edilen nesnenin numarasi bilesimcinin `delete_id`'sine kadar
// ObjZombie'dir ve verilmez: yoldaki eski olay yeni nesneye gidemez (wl.obj_* ispatlari). En kucuk bos numara verilir:
// protokol numaralarin aralik birakmadan artmasini ister.
staload "win_wl/wire_pure.sats"
staload "win_wl/proto_pure.sats"

#define OBJ_CAP 64
#define SRV_CAP 32
#define OBJ_ALL 96              // tablo: [0, OBJ_CAP) istemci, [OBJ_CAP, OBJ_ALL) sunucu
#define SRV_BASE 4278190080     // 0xff000000

datatype ObjLife =
    | ObjFree
    | ObjLive
    | ObjZombie

// eraser / pressure: yalniz kalem aracinda (zwp_tablet_tool_v2 type, capability).
typedef ObjEnt = @{iface = IfaceAny, life = ObjLife, eraser = bool, pressure = bool}
vtypedef ObjTab = arrayptr(ObjEnt, OBJ_ALL)

// Tel numarasinin tablo yeri; tabloda yeri yoksa ~1.
fun obj_ix(w: Word):<> [i:int | ~1 <= i; i < OBJ_ALL] int(i) = "ext#wl_obj_ix"

// Tablo doluysa (64 nesne) sonuc NULL nesnedir.
fun obj_new{k:int}(t: !ObjTab, iface: Iface(k)):<!wrt> OptId(k) = "ext#wl_obj_new"
// En az iki bos istemci numarasi var: ardisik iki obj_new basarilidir.
fun obj_room(t: !ObjTab):<> bool = "ext#wl_obj_room"
fun obj_null{k:int}(iface: Iface(k)):<> ObjAt(k, 0) = "ext#wl_obj_null"
fun obj_some{k:int}{w:nat}(o: ObjAt(k, w)):<> bool(w > 0) = "ext#wl_obj_some"
// Nesne yok edildi (istegi yazildi ya da sunucu tek kullanimlik nesneyi bitirdi): numara delete_id'ye dek verilmez.
fun obj_retire{k:int}(t: !ObjTab, o: ObjId(k)):<!wrt> void = "ext#wl_obj_retire"
// wl_display.delete_id: yalniz ObjZombie numara bosalir.
fun obj_deleted(t: !ObjTab, w: Word):<!wrt> void = "ext#wl_obj_deleted"
// Sunucunun actigi nesne (new_id olay argumani). Tabloda yeri yoksa kaydedilmez: olaylari boylariyla atlanir.
fun obj_server_new{k:int}(t: !ObjTab, w: Word, iface: Iface(k)):<!wrt> void = "ext#wl_obj_server_new"
