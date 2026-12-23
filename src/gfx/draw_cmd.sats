// src/gfx/draw_cmd.sats
// SAF VERI YUZU (etki kaniti yok): cizim ara katmaninin (gfx/gfx.sats) 2B arayuz komutlari. Saf sahne (ui/scene.sats)
// bu duz kayitlari uretir, arka uc (src/gfx_gl ya da src/gfx_cpu) tek tek yorumlar. Komutlar duz kayittir (G08: yuklu
// datatype yok); komut basina tahsis yoktur. Tuval ve arayuz gecislerinin gorunum kayitlari da buradadir.
staload "sys/screen_px.sats"
staload "sys/nzfloat.sats"

// Komut turu. Fill/Frame (x0, y0)-(x1, y1) koseli dolu dortgen / cerceve (renk r, g, b, a); Begin ilkel turunu
// (prim) acar, Vertex (x0, y0) koseyi, Color3/Color4 rengi verir, VertexC once rengi (r, g, b, a) sonra koseyi
// (x0, y0) verir (yazi kenar seridi: kose basina alfa), End ilkeli kapatir; State2D 2B cizim durumunu (derinlik/doku
// kapali, alfa karisimi acik) kurar. TexOn dock onbellegini acar, VertexT once doku koordinatini (r, g) sonra koseyi
// (x0, y0) verir (dock kopyasi; doku State2D ile kapanir).
datatype CmdTag =
    | CmdState2D
    | CmdFill
    | CmdFrame
    | CmdBegin
    | CmdColor3
    | CmdColor4
    | CmdVertex
    | CmdVertexC
    | CmdEnd
    | CmdTexOn
    | CmdVertexT

datatype Prim =
    | PrimQuads
    | PrimQuadStrip
    | PrimTriangleFan
    | PrimTriangles
    | PrimTriangleStrip

// Kullanilmayan alanlar 0 (prim: PrimQuads) ile doldurulur ve yorumlayicida okunmaz.
typedef DrawCmd = @{
    tag = CmdTag,
    prim = Prim,
    x0 = float,
    y0 = float,
    x1 = float,
    y1 = float,
    r = float,
    g = float,
    b = float,
    a = float
}

// Dock'un FIZIKSEL dikdortgeni: pencerenin [px0, px1) x [0, ph) bolgesi, px1 - px0 = pw; pencere genisligi win_w
// (ui/ui.sats DockGeom'un fiziksel yarisi; onbellek kopyasinin boyutlari).
typedef DockPhys = @{px0 = int, px1 = int, pw = int, ph = int, win_w = int}

// --- Gorunumler ---
// Pencerenin [vx, vx + w) x [0, h) bolgesi, kamera (dunya -> bolge: s = cam + zoom * d) ve arkaplan rengi.
typedef CanvasView = @{
    vx = ScreenExtent,
    w = ScreenExtent,
    h = ScreenExtent,
    cam_x = float,
    cam_y = float,
    zoom = PosF,
    bg_r = float,
    bg_g = float,
    bg_b = float
}

// Pencere (w x h fiziksel piksel), mantiksal izdusum (ortografi genisligi/yuksekligi) ve arayuz olcegi (q / 4).
typedef UiView = @{
    w = int,
    h = int,
    ortho_w = double,
    ortho_h = double,
    scale = float
}
