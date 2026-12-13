// src/ui/widget_drag.sats
// Kenar cubugunda o an surulen denetim. Kalici UI durumunda (ref kaydi) saklandigi icin DUZ temsil kullanilir
// (G08: yuklu `datatype` kurucusu her kurulumda GC'siz kutu ayirir): tur etiketi + kaydirici kimligi.
// `slider` alani yalniz `kind = DragSlider` iken anlamlidir ve yalniz `case+ kind` icindeki DragSlider dalinda
// okunur; diger turleri kuran drag_none/drag_hue/drag_sv (state.dats) alana SliderSize yazar.
staload "ui/slider_id.sats"

datatype DragKind =
    | DragNone
    | DragHue
    | DragSv
    | DragSlider
    | DragBgHue
    | DragBgSv
    | DragDock

typedef WidgetDrag = @{
    kind = DragKind,
    slider = SliderId
}
