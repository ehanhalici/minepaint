// src/sys/units.sats
// Birim / kodlama / cerceve sozlugu (yalniz tip; gerceklemesi ve assume'u yok). Bir float'in ARALIGI (NzF/PosF/UnitF,
// sys/nzfloat.sats) ile ANLAMI ayri seylerdir: bugunku uc hata (derece/radyan, tile tasirma cift karisimi, on-carpilmis
// tile'in duz alfa ile birlesmesi) aralik dogruyken anlam yanlis oldugu icin tum ispatlardan gecti. Buradaki tipler
// anlami ETIKETLI DUZ KAYIT olarak tasir: ATS2 kayit etiketlerini birlestirir, yani `@{rad = x}` beklenen yere
// `@{deg = x}` ya da ciplak float vermek tip hatasidir (tests/negative/unit_deg_as_rad.dats). C'de tek alanli yapidir
// (deger olarak gecer, -O2'de bedava; alan yerlesimi ic float'lariyla aynidir).
//
// SINIR: kurulus denetlenmez: herkes `@{deg = x}` yazabilir. Tip KAZARA karistirmayi engeller (bugunku hatalarin
// bicimi), sahteciligi degil; sahtecilik korumasi soyut tip + yeni assume isterdi (kullanici kurali: yeni assume yok).
// Aralik ve anlam birlikte gerekiyorsa alan tipi aralik tipidir (or. `@{wpx = PosF}`).
//
// Kapsam: motor / canvas / GL sinirlari. Baska moduller (ui, window, x11, zaman, girdi) kendi modul-yerel birim
// tiplerini tanimlar.

// --- Birimler ---

// Aci, DERECE (libmypaint elliptical_dab_angle birimi; glRotatef de derece ister). Radyan bu projede GL'e gitmez.
typedef Deg = @{deg = float}

// Dunya pikseli (dogrusal; log degil): dab yaricapi ve dunya uzunluklari. Dunya: x saga, y ASAGI, tile (tx, ty)
// [tx*1024, tx*1024 + 1024) x [ty*1024, ty*1024 + 1024).
typedef WorldPx = @{wpx = float}

// --- Renk kodlamalari ---

// DUZ (on-carpilmamis) RGB, her kanal [0, 1]: motorun dab rengi (Dab.rgb).
typedef StraightRgb = @{sr = float, sg = float, sb = float}

// DUZ RGBA (rgb alfadan bagimsiz). Canvas tile'ina dogrudan gitmez; tile'a giden her renk once on-carpilir.
typedef StraightRgba = @{sr = float, sg = float, sb = float, sa = float}

// ON-CARPILMIS RGBA (pr = r * a ...; rgb <= a): canvas tile dokusunun ve dab yelpazesinin kodlamasi. Uretici tek:
// canvas/dab_pure.sats premul_of.
typedef PremulRgba = @{pr = float, pg = float, pb = float, pa = float}

// Karisim (glBlendFunc) kaynak/hedef kodlamasi: statik indeks (asagida BlendEq(s, d)).
// ENC_PREMUL: rgb alfayla carpilmis (tile dokusu, dab yelpazesi). ENC_STRAIGHT: duz renk + alfa (arayuz renkleri).
// ENC_OPAQUE: hedef alfasi okunmaz (pencere arka tamponu; ust uste binmenin sonucu yalniz ekrana gider).
stadef ENC_PREMUL = 0
stadef ENC_STRAIGHT = 1
stadef ENC_OPAQUE = 2

// Karisim denklemi BlendEq(s, d): kaynak kodlamasi s olan rengi hedef kodlamasi d olan yuzeye bindirir. Kurucu basina
// bir glBlendFunc cifti; OpenGL arka ucunda tek yol gfx_gl/gl_store.dats gl_blend (check_rules G35: ham glBlendFunc yalniz onun gerceklemesinde).
// Kodlamasi uymayan karisim tip hatasidir: on-carpilmis tile'i duz alfa denklemiyle (GL_SRC_ALPHA) birlestirmek
// derlenmez (tests/negative/blend_straight_on_premul_tile.dats; eski hata rengi ikinci kez a ile carpiyordu).
datatype BlendEq(int, int) =
    // GL_ONE, 1 - src_a: on-carpilmis kaynak on-carpilmis hedefe (boya dab'i -> tile; sonuc yine on-carpilmis).
    | BlendPremulOver(ENC_PREMUL, ENC_PREMUL)
    // GL_ZERO, 1 - src_a: hedef (on-carpilmis) yalniz kaynak alfasiyla olceklenir (silgi dab'i -> tile).
    | BlendEraseScale(ENC_PREMUL, ENC_PREMUL)
    // GL_ONE, 1 - src_a: on-carpilmis kaynak opak hedefe (tile dokusu -> pencere; ekran = doku + arka plan (1 - a)).
    | BlendPremulOnto(ENC_PREMUL, ENC_OPAQUE)
    // GL_SRC_ALPHA, 1 - src_a: duz renk opak hedefe (arayuz renkleri; ui/render.dats).
    | BlendStraightOnto(ENC_STRAIGHT, ENC_OPAQUE)

// --- Cerceveler (canvas/tile_pure.sats) ---

// Dunya noktasi (y asagi).
typedef WorldPt = @{wx = float, wy = float}

// Tile FBO pikseli: tile'in sol-ALT kosesine gore, y YUKARI (FBO satir 0 = tile'in alt kenari = dunya
// y = ty*1024 + 1024). Tek donusturucu canvas/tile_pure.sats world_to_fbo.
typedef FboPt = @{fx = float, fy = float}

// Doku koordinati [0, 1]^2 (s saga, t yukari; t = fy / 1024).
typedef TexCoord = @{ts = float, tt = float}
