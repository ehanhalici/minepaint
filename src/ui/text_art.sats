// URETILMIS DOSYA - ELLE DUZENLEMEYIN (DO NOT EDIT). Uretici: scripts/gen_text_art.py; girdi: src/ui/text_art.list.
// Font: Noto Sans (SIL OFL 1.1, THIRD_PARTY_NOTICES), degisken fontun varsayilan konumu (wght 400 = Regular).
// font_path: /nix/store/pqbplf7g621vqaxj6xdvra7sm7y6l5h6-noto-fonts-2026.05.01/share/fonts/noto/NotoSans.ttf
// font_sha256: 511cc04b442ffcc3b24d65c2cc780bdffaf482b20ba0aebdc8f27b37017ff0f5
// list_sha256: c96f7489b3a468aa2978a7dc48386383174c36d1d0d80ed439b7b7dfbff4a927
// Vektor yazi: birim 1/16 mantiksal piksel, y asagi. Parca = tek basit glif tek boyutta (bilesik glifler
// bilesenlerine acilir; ayni glif + boyut bir kez saklanir). Etiket = parca dizisi (kalem + kerning ofsetleri).
// Parca p: TextPiece(t, c, v) (t ucgen, c kontur, v kose); koken parcanin kalem noktasi + taban cizgisi.
// Parca cizim blogu 3 + 3 t + 2 v + 4 c komut: renk, ucgen basi, 3 t dolgu kosesi, son; kontur basina (kose
// araligi [a, b)) serit basi, 2 (b - a) + 2 serit kosesi (her kose ic + dis, ilk kose tekrarla kapanir), son.

// Paketli kose: (x + 16384) * 32768 + (y + 16384); paketli normal: (nx + 8192) * 32768 + (ny + 8192), |n| = 8192.
typedef ArtXY = [v:pos | v < 1073741824] int(v)
typedef ArtNrm = [v:pos | v < 1073741824] int(v)
// Isaretli tablo degeri (1/16 px; kalem ofseti, kutu, ilerleme, buyuk harf) ofsetli: deger + 16384 (ART_OFF).
#define ART_OFF 16384
typedef ArtCoord = [v:pos | v < 32768] int(v)

// En uzun parca blogu (komut) ve en uzun etiketin parca sayisi.
#define TEXT_PIECE_SPAN 366
#define TEXT_LABEL_PIECES_MAX 16

datatype TextPiece(int, int, int) =
    | Tp_M_16(18, 1, 20)
    | Tp_I_16(10, 1, 12)
    | Tp_N_16(16, 1, 18)
    | Tp_E_16(10, 1, 12)
    | Tp_P_16(31, 2, 31)
    | Tp_A_16(17, 2, 17)
    | Tp_T_16(6, 1, 8)
    | Tp_less_12(5, 1, 7)
    | Tp_greater_12(5, 1, 7)
    | Tp_F_12(8, 1, 10)
    | Tp_I_12(10, 1, 12)
    | Tp_R_12(31, 2, 31)
    | Tp_C_12(36, 1, 38)
    | Tp_cedilla_12(19, 1, 21)
    | Tp_A_12(17, 2, 17)
    | Tp_L_12(4, 1, 6)
    | Tp_S_12(47, 1, 49)
    | Tp_B_12(47, 3, 45)
    | Tp_O_12(51, 2, 51)
    | Tp_Y_12(7, 1, 9)
    | Tp_U_12(26, 1, 28)
    | Tp_T_12(6, 1, 8)
    | Tp_P_12(29, 2, 29)
    | Tp_K_12(11, 1, 13)
    | Tp_E_12(10, 1, 12)
    | Tp_dotaccent_12(8, 1, 10)
    | Tp_D_12(30, 2, 30)
    | Tp_G_12(36, 1, 38)
    | Tp_breve_12(14, 1, 16)
    | Tp_N_12(15, 1, 17)
    | Tp_M_12(20, 1, 22)
    | Tp_K_10(11, 1, 13)
    | Tp_L_10(4, 1, 6)
    | Tp_A_10(17, 2, 17)
    | Tp_S_10(42, 1, 44)
    | Tp_I_10(10, 1, 12)
    | Tp_dotaccent_10(6, 1, 8)
    | Tp_F_10(8, 1, 10)
    | Tp_V_10(9, 1, 11)
    | Tp_O_10(50, 2, 50)
    | Tp_R_10(29, 2, 29)
    | Tp_D_10(30, 2, 30)
    | Tp_E_10(10, 1, 12)
    | Tp_N_10(12, 1, 14)
    | Tp_Y_10(7, 1, 9)
    | Tp_i_10(8, 2, 12)
    | Tp_e_10(38, 2, 38)
    | Tp_t_10(23, 1, 25)
    | Tp_r_10(15, 1, 17)
    | Tp_l_10(2, 1, 4)
    | Tp_v_10(11, 1, 13)
    | Tp_a_10(43, 2, 43)
    | Tp_d_10(38, 2, 38)
    | Tp_m_10(41, 1, 43)
    | Tp_o_10(40, 2, 40)
    | Tp_n_10(22, 1, 24)
    | Tp_T_10(6, 1, 8)
    | Tp_h_10(27, 1, 29)
    | Tp_Y_16(7, 1, 9)
    | Tp_R_16(32, 2, 32)
    | Tp_L_16(4, 1, 6)
    | Tp_E_11(10, 1, 12)
    | Tp_L_11(4, 1, 6)
    | Tp_D_11(30, 2, 30)
    | Tp_G_11(36, 1, 38)
    | Tp_breve_11(13, 1, 15)
    | Tp_I_11(10, 1, 12)
    | Tp_dotaccent_11(6, 1, 8)
    | Tp_S_11(44, 1, 46)
    | Tp_cedilla_11(19, 1, 21)
    | Tp_T_11(6, 1, 8)
    | Tp_R_11(31, 2, 31)
    | Tp_zero_12(49, 2, 49)
    | Tp_one_12(7, 1, 9)
    | Tp_two_12(29, 1, 31)
    | Tp_three_12(52, 1, 54)
    | Tp_four_12(18, 2, 18)
    | Tp_five_12(35, 1, 37)
    | Tp_six_12(57, 2, 57)
    | Tp_seven_12(5, 1, 7)
    | Tp_eight_12(71, 3, 69)
    | Tp_nine_12(56, 2, 56)
    | Tp_numbersign_12(32, 2, 32)
    | Tp_period_12(10, 1, 12)
    | Tp_hyphen_12(2, 1, 4)
    | Tp_underscore_12(2, 1, 4)
    | Tp_percent_12(66, 5, 68)

typedef TextPieceAny = [t,c,v:nat | 3 + 3 * t + 2 * v + 4 * c <= TEXT_PIECE_SPAN; 0 < c; c <= v] TextPiece(t, c, v)

fun piece_ntri{t,c,v:int}(p: TextPiece(t, c, v)):<> int(t) = "ext#ui_piece_ntri"
fun piece_ncontour{t,c,v:int}(p: TextPiece(t, c, v)):<> int(c) = "ext#ui_piece_ncontour"
fun piece_nvtx{t,c,v:int}(p: TextPiece(t, c, v)):<> int(v) = "ext#ui_piece_nvtx"
fun piece_len{t,c,v:int}(p: TextPiece(t, c, v)):<> [l:pos | l == 3 + 3 * t + 2 * v + 4 * c; l <= TEXT_PIECE_SPAN] int(l) = "ext#ui_piece_len"
fun piece_vtx{t,c,v:int}(p: TextPiece(t, c, v), i: natLt(v)):<> @(ArtXY, ArtNrm) = "ext#ui_piece_vtx"
// k. dolgu ucgeni kosesinin kose indeksi.
fun piece_tri_v{t,c,v:int}(p: TextPiece(t, c, v), k: natLt(3 * t)):<> natLt(v) = "ext#ui_piece_tri_v"
// j. konturun kose araligi [a, b): konturlar ardisik (kontur 0 kose 0'dan baslar, sonuncusu v'de biter).
fun piece_contour{t,c,v:int}(p: TextPiece(t, c, v), j: natLt(c)):<> [a,b:nat | a < b; b <= v] @(int(a), int(b)) = "ext#ui_piece_contour"

// Sabit etiketler (text_art.list `label` satirlari): TextLabel(n), n parca.
datatype TextLabel(int) =
    | TaMinepaint(9) // 16px MINEPAINT
    | TaArrowL(2) // 12px <<
    | TaArrowR(2) // 12px >>
    | TaFircalar(9) // 12px FIR\xc7ALAR
    | TaSifirla(7) // 12px SIFIRLA
    | TaBoyut(5) // 12px BOYUT
    | TaOpaklik(7) // 12px OPAKLIK
    | TaSertlik(8) // 12px SERTL\u0130K
    | TaDaginiklik(11) // 12px DA\u011eINIKLIK
    | TaPigment(8) // 12px P\u0130GMENT
    | TaYumusatma(10) // 12px YUMU\u015eATMA
    | TaBaski(5) // 12px BASKI
    | TaElips(6) // 12px EL\u0130PS
    | TaKlasik(7) // 10px KLAS\u0130K
    | TaFavori(7) // 10px FAVOR\u0130
    | TaDeneysel(8) // 10px DENEYSEL
    | TaDieterle(8) // 10px Dieterle
    | TaDeevad(6) // 10px Deevad
    | TaRamon(5) // 10px Ramon
    | TaTanda(5) // 10px Tanda
    | TaKaerhon(7) // 10px Kaerhon
    | TaAyarlar(7) // 16px AYARLAR
    | TaKapat(5) // 12px KAPAT
    | TaPanel(5) // 12px PANEL
    | TaArkaPlan(8) // 12px ARKA PLAN
    | TaPanelKonumu(11) // 12px PANEL KONUMU
    | TaSol(3) // 12px SOL
    | TaSag(4) // 12px SA\u011e
    | TaArkaPlanRengi(14) // 12px ARKA PLAN RENG\u0130
    | TaElleDegistir(16) // 11px ELLE DE\u011e\u0130\u015eT\u0130R

typedef TextLabelAny = [n:pos | n <= TEXT_LABEL_PIECES_MAX] TextLabel(n)

fun label_n{n:int}(l: TextLabel(n)):<> [n > 0; n <= TEXT_LABEL_PIECES_MAX] int(n) = "ext#ui_label_n"
// i. parca ve kokeni (etiket kokenine gore: kalem baslangici + taban cizgisi).
fun label_piece{n:int}(l: TextLabel(n), i: natLt(n)):<> @(TextPieceAny, ArtCoord, ArtCoord) = "ext#ui_label_piece"
// Kalem ilerlemesi, buyuk harf yuksekligi (taban cizgisinden yukari) ve murekkep kutusu (x0, y0, x1, y1).
fun label_adv{n:int}(l: TextLabel(n)):<> ArtCoord = "ext#ui_label_adv"
fun label_cap{n:int}(l: TextLabel(n)):<> ArtCoord = "ext#ui_label_cap"
fun label_box{n:int}(l: TextLabel(n)):<> @(ArtCoord, ArtCoord, ArtCoord, ArtCoord) = "ext#ui_label_box"
// Tum etiketler, liste sirasiyla (testler).
#define TEXT_LABEL_N 30
fun label_at(i: natLt(TEXT_LABEL_N)):<> TextLabelAny = "ext#ui_label_at"

// Dinamik metin (kaydirici degeri, hex alani): tampon bayti -> (glif var mi, parca, ilerleme). Yalniz
// text_art.list `glyph` satirlari; kucuk a f i n buyuk glife katlanir ("nan" / "inf"). Glifi olmayan bayt:
// (false, yer tutucu, 0), cizilmez. Glif boyu tek: buyuk harf yuksekligi glyph_cap.
fun glyph_of_byte(b: int):<> @(bool, TextPieceAny, ArtCoord) = "ext#ui_glyph_of_byte"
fun glyph_cap():<> ArtCoord = "ext#ui_glyph_cap"
// Yer tutucu parca (yazi durumunun ilk degeri; blok uzunlugu 0 ile tasinir, cizilmez).
fun piece_blank():<> TextPieceAny = "ext#ui_piece_blank"
