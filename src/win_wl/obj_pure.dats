// src/win_wl/obj_pure.dats
// SAF: nesne tablosu (yuz: win_wl/obj_pure.sats).
#define ATS_DYNLOADFLAG 0
#include "share/atspre_define.hats"
#include "share/atspre_staload.hats"
#include "sys/bounded_int.hats"
#include "sys/narrow.hats"
staload "win_wl/wire_pure.sats"
staload "win_wl/proto_pure.sats"
staload "win_wl/obj_pure.sats"

implement obj_ix(w) =
    if w < 64u then
        uint2int_exact(w)
    else if w < 4278190080u then
        ~1
    else let
        val k = w - 4278190080u
    in
        if k < 32u then uint2int_exact(k) + OBJ_CAP else ~1
    end

fn is_free(e: ObjEnt):<> bool =
    case+ e.life of
    | ObjFree() => true
    | ObjLive() => false
    | ObjZombie() => false

fn ent_live{k:int}(iface: Iface(k)):<> ObjEnt = @{iface = iface, life = ObjLive(), eraser = false, pressure = false}

// 1'den baslayan ilk bos yer; yoksa OBJ_CAP. Olcu OBJ_CAP - i.
fun first_free{i:nat | i <= OBJ_CAP} .<OBJ_CAP - i>. (t: !ObjTab, i: int(i)):<> [j:int | i <= j; j <= OBJ_CAP] int(j) =
    if i < OBJ_CAP then (if is_free(t[i]) then i else first_free(t, i + 1)) else OBJ_CAP

implement obj_new(t, iface) = let
    val i = first_free(t, 1)
in
    if i < OBJ_CAP then let
        val () = t[i] := ent_live(iface)
    in
        @{iface = iface, id = g1int2uint_int_uint(i)}
    end else
        @{iface = iface, id = 0u}
end

implement obj_room(t) = let
    val i = first_free(t, 1)
in
    if i < OBJ_CAP then first_free(t, i + 1) < OBJ_CAP else false
end

implement obj_null(iface) = @{iface = iface, id = 0u}

implement obj_some(o) = o.id > 0u

implement obj_retire(t, o) = let
    val i = obj_ix(o.id)
in
    if i >= 0 then
        t[i] := @{iface = o.iface, life = ObjZombie(), eraser = false, pressure = false}
    else
        ()
end

implement obj_deleted(t, w) = let
    val i = obj_ix(w)
in
    if i >= 0 then let
        val e = t[i]
    in
        case+ e.life of
        | ObjFree() => ()
        | ObjLive() => ()
        | ObjZombie() => t[i] := @{iface = e.iface, life = ObjFree(), eraser = false, pressure = false}
    end else
        ()
end

implement obj_server_new(t, w, iface) = let
    val i = obj_ix(w)
in
    if i >= OBJ_CAP then t[i] := ent_live(iface) else ()
end
