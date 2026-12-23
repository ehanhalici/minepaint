// src/win_wl/wire_pure.sats
// SAF: Wayland tel bicimi. Mesaj = 32 bit sozcukler (makinenin bayt sirasi; burada little-endian): nesne numarasi, (boy << 16 |
// islem), argumanlar. Boy bayttir, basligi icerir ve 4'un katidir. Dizgeler/diziler: uzunluk sozcugu, baytlar, 4'e dolgu.
// Kaynak: wayland.xml ve Wayland protokol belgesi "Wire Format"; sayilar scripts/check_wayland.py ile XML'e karsi denetlenir.
//
// Her okuma indeksi tipte sinir icindedir. Gelen baytlar dis veridir: bir mesajin sinirlari msg_head ile BIR kez cozulur ve
// arguman okuyucular yalniz o sinirlarin icini okur.

#define IN_CAP 65536        // okuma tamponu: basliktaki 16 bit boy her mesaji sigdirir
#define OUT_CAP 8192        // yazma tamponu
#define OUT_STEP 512        // bir mesajin islenmesi en cok bu kadar istek baytı yazar (bos yer yoksa mesaj bekler)

typedef Byte = [b:nat | b <= 255] uchar(b)
typedef WordI(w:int) = uint(w)
typedef Word = [w:nat | w <= 4294967295] uint(w)
typedef Int32 = [i:int | ~2147483648 <= i; i <= 2147483647] int(i)
vtypedef Bytes(n:int) = arrayptr(Byte, n)

fun wire_word{n,i:nat | i + 4 <= n; n <= IN_CAP}(b: !Bytes(n), i: int(i)):<> Word = "ext#wl_wire_word"
fun wire_put{n,i:nat | i + 4 <= n; n <= IN_CAP}(b: !Bytes(n), i: int(i), w: Word):<!wrt> void = "ext#wl_wire_put"

// Isaretli arguman: ikiye tumleyen (int32 <-> sozcuk), her deger icin tanimli ve birbirinin tersi (wl.word_int ispati).
fun word_of_int(i: Int32):<> Word = "ext#wl_word_of_int"
fun int_of_word(w: Word):<> Int32 = "ext#wl_int_of_word"

// Tamponun [s, e) baytlarindaki ilk mesaj. st = 0: mesajin tamami henuz gelmedi; 1: baslik bozuk (boy < 8 ya da 4'un kati
// degil); 2: mesaj [s, s + size) tamponda, size >= 8 ve 4'un kati.
typedef MsgHead(s:int, e:int) =
    [st,size:nat | st <= 2; size == 4 * (size / 4); size <= 65535; (st == 2 && size >= 8 && s + size <= e) || (st < 2 && size == 0)]
    @{st = int(st), obj = Word, opc = natLt(65536), size = int(size)}
fun msg_head{s,e:nat | s <= e; e <= IN_CAP}(b: !Bytes(IN_CAP), s: int(s), e: int(e)):<> MsgHead(s, e) = "ext#wl_msg_head"

// Dizge/dizi argumani: uzunluk sozcugu i'dedir; veri [at, at + len) mesajin icindedir ve sonraki arguman next'te baslar.
// ok = false: uzunluk mesaja sigmiyor (bozuk mesaj).
typedef ArgSpan(i:int, e:int) =
    [b:bool][len:nat][next:int | (b && i + 4 + len <= next && next <= e) || (~b && len == 0 && next == e)]
    @{ok = bool(b), len = int(len), next = int(next)}
fun arg_span{i,e:nat | i + 4 <= e; e <= IN_CAP}(b: !Bytes(IN_CAP), i: int(i), e: int(e)):<> ArgSpan(i, e) = "ext#wl_arg_span"

// Islenmemis kuyruk baytlari tamponun basina tasinir: donus kalan bayt sayisi (e - s).
fun bytes_compact{s,e:nat | s <= e; e <= IN_CAP}(b: !Bytes(IN_CAP), s: int(s), e: int(e)):<!wrt> int(e - s) = "ext#wl_bytes_compact"
// Ayni is yazma tamponu icin (kismi gonderimden sonra).
fun out_compact{s,e:nat | s <= e; e <= OUT_CAP}(b: !Bytes(OUT_CAP), s: int(s), e: int(e)):<!wrt> int(e - s) = "ext#wl_out_compact"

// [i, i + len) baytlari, sondaki NUL ile birlikte, tam s dizgesi mi? (protokol dizgeleri NUL'u uzunluga katar)
fun bytes_are{i,len:nat | i + len <= IN_CAP}{m:nat}(b: !Bytes(IN_CAP), i: int(i), len: int(len), s: string(m)):<> bool = "ext#wl_bytes_are"
