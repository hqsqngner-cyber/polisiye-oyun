## Arayüzün görünüşü tek yerde: renkler, yazı tipleri, simgeler ve hazır parçalar (düğme, satır, rozet, çubuk).
## Gece mavisi cam paneller, kehribar vurgu; deliller kâğıt renginde durur.
extends RefCounted

const GECE := Color("#0B1016")           # en koyu zemin
const PANEL := Color(0.050, 0.070, 0.098, 0.93)
const YUZEY := Color("#1A2330")          # düğme ve satırlar
const YUZEY_ACIK := Color("#253143")
const YUZEY_SOLUK := Color("#131A24")
const CIZGI := Color(1, 1, 1, 0.09)
const YAZI := Color("#EFEAE0")
const SOLUK := Color("#9DA7B3")
const VURGU := Color("#EBAA4C")          # kehribar
const VURGU_ACIK := Color("#F6C274")
const MUREKKEP := Color("#1B1408")       # kehribar ve kâğıt üstündeki yazı
const KAGIT := Color("#E9DFC9")
const KAGIT_SOLUK := Color("#CFC4AC")
const YESIL := Color("#63B583")
const KIRMIZI := Color("#E0604F")
const MAVI := Color("#6AA5DC")

## Dosyadaki kart türlerinin rengi ve simgesi
const TURLER := {
	"Kanit": [Color("#B4552D"), "kanit"],
	"Ifade": [Color("#35648F"), "ifade"],
	"Kayit": [Color("#5B6B3A"), "kayit"],
	"Kisi": [Color("#6B4E86"), "kisi"],
	"Cikarim": [Color("#A87914"), "cikarim"],
}

const YAZI_DIZIN := "res://assets/yazi/"
const SIMGE_DIZIN := "res://assets/arayuz/"
static var _fontlar := {}
static var _simgeler := {}


## "metin" (Inter), "metin_kalin" (Inter yarı kalın), "baslik" (Oswald), "baslik_kalin".
static func font(ad: String) -> Font:
	if not _fontlar.has(ad):
		var dosya: String = {"metin": "Inter-Regular.otf", "metin_kalin": "Inter-SemiBold.otf",
				"baslik": "Oswald-Medium.ttf", "baslik_kalin": "Oswald-SemiBold.ttf"}[ad]
		_fontlar[ad] = load(YAZI_DIZIN + dosya)
	return _fontlar[ad]


static func simge(ad: String) -> Texture2D:
	if not _simgeler.has(ad):
		_simgeler[ad] = load(SIMGE_DIZIN + ad + ".svg")
	return _simgeler[ad]


static func kutu(renk: Color, yaricap := 10, mx := 14, my := 8, cizgi := Color(0, 0, 0, 0), golge := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = renk
	sb.set_corner_radius_all(yaricap)
	sb.corner_detail = 6
	sb.content_margin_left = mx
	sb.content_margin_right = mx
	sb.content_margin_top = my
	sb.content_margin_bottom = my
	if cizgi.a > 0.0:
		sb.border_color = cizgi
		sb.set_border_width_all(1)
	if golge > 0:
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = golge
		sb.shadow_offset = Vector2(0, golge * 0.3)
	return sb


static func panel_kutusu(yaricap := 16, mx := 20, my := 16) -> StyleBoxFlat:
	return kutu(PANEL, yaricap, mx, my, CIZGI, 10)


## Bütün arayüzün teması.
static func tema() -> Theme:
	var t := Theme.new()
	t.default_font = font("metin")
	t.default_font_size = 21
	dugme_renkleri(t, "Button", YUZEY, YAZI)
	t.set_font("font", "Button", font("metin_kalin"))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", kutu(Color(YUZEY_SOLUK, 0.75), 10, 14, 8, Color(1, 1, 1, 0.04)))
	t.set_color("font_disabled_color", "Button", Color(SOLUK, 0.5))
	t.set_color("icon_disabled_color", "Button", Color(SOLUK, 0.45))
	t.set_constant("h_separation", "Button", 10)
	t.set_constant("icon_max_width", "Button", 24)
	t.set_stylebox("panel", "PanelContainer", panel_kutusu())
	t.set_color("font_color", "Label", YAZI)
	t.set_constant("line_spacing", "Label", 2)
	t.set_stylebox("background", "ProgressBar", kutu(Color(1, 1, 1, 0.10), 4, 0, 0))
	t.set_constant("scrollbar_h_separation", "ScrollContainer", 8)
	t.set_stylebox("scroll", "VScrollBar", kutu(Color(1, 1, 1, 0.05), 3, 3, 0))
	for k in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(k, "VScrollBar", kutu(Color(VURGU, 0.55), 3, 3, 0))
	return t


static func dugme_renkleri(t: Theme, tur: String, zemin: Color, yazi: Color) -> void:
	t.set_stylebox("normal", tur, kutu(zemin, 10, 14, 8, CIZGI))
	t.set_stylebox("hover", tur, kutu(zemin.lerp(YUZEY_ACIK, 0.5), 10, 14, 8, CIZGI))
	t.set_stylebox("pressed", tur, kutu(YUZEY_ACIK, 10, 14, 8, Color(VURGU, 0.7)))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color",
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
		t.set_color(k, tur, yazi)


## Düğmeyi öne çıkarır (ekranda en çok bir iki tane): kehribar zemin, koyu yazı.
static func vurgula(b: Button) -> Button:
	boya(b, VURGU, VURGU_ACIK, MUREKKEP)
	return b


static func boya(b: Button, zemin: Color, basili: Color, yazi: Color) -> void:
	b.add_theme_stylebox_override("normal", kutu(zemin, 10, 14, 8))
	b.add_theme_stylebox_override("hover", kutu(zemin.lerp(basili, 0.5), 10, 14, 8))
	b.add_theme_stylebox_override("pressed", kutu(basili, 10, 14, 8))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color",
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(k, yazi)


static func etiket(metin: String, boyut := 21, renk := YAZI, sar := true, yazi := "metin") -> Label:
	var l := Label.new()
	l.text = metin
	l.add_theme_font_size_override("font_size", boyut)
	l.add_theme_color_override("font_color", renk)
	if yazi != "metin":
		l.add_theme_font_override("font", font(yazi))
	if sar:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func baslik(metin: String, boyut := 30, renk := YAZI, sar := false) -> Label:
	return etiket(metin, boyut, renk, sar, "baslik")


static func resim(tex: Texture2D, boyut: float, renk := Color.WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(boyut, boyut)
	r.modulate = renk
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return r


static func simge_resmi(ad: String, boyut := 24.0, renk := YAZI) -> TextureRect:
	return resim(simge(ad), boyut, renk)


## Küçük bilgi etiketi: renkli zeminde kısa yazı (müsait, görevde, 30 dk ...).
static func rozet(metin: String, renk := SOLUK, boyut := 15) -> Label:
	var l := etiket(metin, boyut, renk, false, "metin_kalin")
	l.add_theme_stylebox_override("normal", kutu(Color(renk, 0.16), 7, 9, 3))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return l


## Güven ve gerginlik için ince çubuk: simge, ad ve dolan şerit.
static func cubuk(ad: String, simge_adi: String, deger: float, renk: Color) -> Control:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 5)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.add_child(simge_resmi(simge_adi, 17, renk))
	h.add_child(etiket(ad, 16, SOLUK, false, "metin_kalin"))
	v.add_child(h)
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 1.0
	pb.value = clampf(deger, 0.0, 1.0)
	pb.show_percentage = false
	pb.custom_minimum_size.y = 8
	pb.add_theme_stylebox_override("fill", kutu(renk, 4, 0, 0))
	v.add_child(pb)
	return v


## Kişinin yüzü: yuvarlatılmış koyu çerçeve içinde portre (yoksa kişi simgesi).
static func portre_cercevesi(tex: Texture2D, boyut: Vector2, vurgulu := false) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := kutu(Color("#2B3A4C"), 12, 0, 0, Color(VURGU, 0.75) if vurgulu else Color(1, 1, 1, 0.14))
	if vurgulu:
		sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = boyut
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var r := TextureRect.new()
	r.texture = tex if tex else simge("kisi")
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if tex else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tex == null:
		r.modulate = SOLUK
	p.add_child(r)
	return p


## Yukarıdan aşağı ya da soldan sağa kararan/açılan şerit (başlık arkası, ekran kenarı).
static func gecis(renkler: Array, yatay := false) -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array()
	g.colors = PackedColorArray()
	for i in renkler.size():
		g.add_point(float(i) / maxf(1.0, renkler.size() - 1.0), renkler[i])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256 if yatay else 8
	t.height = 8 if yatay else 256
	t.fill_from = Vector2.ZERO
	t.fill_to = Vector2(1, 0) if yatay else Vector2(0, 1)
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
