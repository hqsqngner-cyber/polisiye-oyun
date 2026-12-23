## Dokunmatik arayüz (Godot Control düğümleri, kodla kurulur): şehirde dolaşma göstergeleri (joystick,
## mini harita, eylem düğmeleri), harita, telefon, konuşma, dosya ve yüzleşme ekranları.
## Yerleşim 1280x720 referansına göre; ekran oranı genişse yana uzar.
extends CanvasLayer

const CaseSession := preload("res://scripts/core/case_session.gd")
const Traits := preload("res://scripts/core/traits.gd")
const ActionResult := preload("res://scripts/core/action_result.gd")
const Tema := preload("res://scripts/game/tema.gd")
const Portre := preload("res://scripts/game/portre.gd")
const MapView := preload("res://scripts/game/map_view.gd")
const Pedal := preload("res://scripts/game/pedal.gd")
const SteeringWheel := preload("res://scripts/game/steering_wheel.gd")
const SETTINGS_PATH := "user://ayarlar.cfg"

enum Mode { TRAIT_SELECT, BRIEFING, EXPLORE, TALK, PICK_STATEMENT, PICK_EVIDENCE, DOSSIER, TRANSCRIPT, PHONE, MAP, ROOMS, CONFRONT, ENDED }

## Ekran kenarı boşluğu ve üst çubuğun altındaki ilk satır.
const EDGE := 14.0
const TOP := 72.0
const TRAIT_PANEL_WIDTH := 640.0
const TRAIT_ICONS := {"konusturma": "konus", "otorite": "rozet", "gozlem": "incele", "sezgi": "cikarim", "liderlik": "kisi"}
const PLAYER_ID := "@baskomiser"
const ADDED_SPEAKER := "Dosyaya eklendi"
## Konuşma yazısının akış hızı (harf/sn).
const REVEAL_SPEED := 85.0
const JOY_RADIUS := 86.0

var game  # main.gd
var session: CaseSession
var mode: Mode = Mode.TRAIT_SELECT

var _dialogue: Array[Dictionary] = []
var _talk_id := ""
var _talk_remote := false
var _picked_statement := ""
var _approach_topic := ""
var _force_confirm := false
var _chosen_traits: Array = []
var _map_selected := ""
var _map_state := {}  # haritanın yakınlığı ve ortası
## Dosya > Konuşmalar ekranında seçili kişi
var _transcript_id := ""
## Oda seçimi: büroya girerken ya da büro içinde oda değiştirirken
var _rooms_place := ""
## Araba düğmeleri: ad -> Panel
var _pads := {}
var _pads_root: Control
## Sürüş: "direksiyon" (parmakla çevrilen simit) ya da "tuslar" (sol/sağ tuşları). Ayarlara kaydedilir.
var steer_mode := "direksiyon"
var _wheel: Control
var _steer_toggle: Button
const MINIMAP_SIZE := 320.0

var _root: Control
var _labels_layer: Control
var _hud: Control
var _content: Control
var _top_bar: PanelContainer
var _top_scrim: Control
var _top_info: HBoxContainer
var _top_buttons: HBoxContainer
var _clock_label: Label
var _zoom_box: VBoxContainer
var _joy_base: Control
var _joy_knob: Control
var _minimap: Control
var _actions: VBoxContainer
var _target_panel: PanelContainer
var _target_label: Label
var _place_panel: PanelContainer
var _place_label: Label
var _toast: Label
var _toast_time := 0.0
var _blocker: Control
var _dialogue_panel: PanelContainer
var _dlg_speaker: Label
var _dlg_text: Label
var _dlg_face: Container
var _dlg_more: HBoxContainer
var _dlg_reveal := 0.0
var _shown_line := {}
var _title_card: Control
var _card_over: Label
var _card_title: Label
var _card_sub: Label
var _portraits: Portre
var _world_labels := {}  # nesne kimliği -> Label
## Parmakla liste kaydırma (düğmelerin üstünden de): kaydırılabilir listeler, sürüklenen liste ve başlangıç noktası.
var _scrolls: Array[ScrollContainer] = []
var _drag_sc: ScrollContainer
var _drag_from := Vector2.ZERO
var _drag_scroll0 := 0
var _drag_active := false
var _suppress_press_until := 0
const DRAG_THRESHOLD := 14.0
var _hud_tick := 0.0
## Klavyeyle oynanırken: yakındaki eylem (E tuşu) ve alttaki tuş rehberi.
var _key_action := Callable()
var _key_hint: Label
var _last_near := ""


func _ready() -> void:
	layer = 1
	_portraits = Portre.new()
	add_child(_portraits)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = Tema.tema()
	add_child(_root)

	_labels_layer = _full_rect_ignore()
	_root.add_child(_labels_layer)
	_hud = _full_rect_ignore()
	_root.add_child(_hud)
	_build_hud()
	_content = _full_rect_ignore()
	_root.add_child(_content)

	# üst çubuk: arkası hafifçe kararan şerit, solda durum, sağda ekran düğmeleri
	_top_scrim = Tema.gecis([Color(0.02, 0.03, 0.05, 0.72), Color(0.02, 0.03, 0.05, 0.0)])
	_top_scrim.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_scrim.offset_bottom = 104
	_root.add_child(_top_scrim)
	_root.move_child(_top_scrim, 0)
	_top_bar = PanelContainer.new()
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.custom_minimum_size.y = 64
	_top_bar.add_theme_stylebox_override("panel", Tema.kutu(Color(0, 0, 0, 0), 0, EDGE, 8))
	var tb := HBoxContainer.new()
	tb.add_theme_constant_override("separation", 18)
	_top_bar.add_child(tb)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", Tema.kutu(Tema.PANEL, 12, 16, 6, Tema.CIZGI))
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_top_info = HBoxContainer.new()
	_top_info.add_theme_constant_override("separation", 8)
	pill.add_child(_top_info)
	tb.add_child(pill)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tb.add_child(gap)
	_top_buttons = HBoxContainer.new()
	_top_buttons.add_theme_constant_override("separation", 8)
	tb.add_child(_top_buttons)
	_root.add_child(_top_bar)

	_toast = Tema.etiket("", 20, Tema.YAZI, false, "metin_kalin")
	_toast.add_theme_stylebox_override("normal", Tema.kutu(Tema.PANEL, 20, 22, 9, Color(Tema.VURGU, 0.45), 8))
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.position.y = 128
	_toast.visible = false
	_root.add_child(_toast)

	# Diyalog açıkken ekranın herhangi bir yerine dokunmak ilerletir; arkadaki düğmeler kapalıdır.
	_blocker = Control.new()
	_blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	_blocker.gui_input.connect(_on_blocker_input)
	_root.add_child(_blocker)
	_build_dialogue()
	_build_title_card()


## Konuşma kutusu: solda konuşanın yüzü, sağda adı ve sözü. Yazı akarak gelir; dokununca tamamlanır, bir daha
## dokununca sıradaki söze geçilir.
func _build_dialogue() -> void:
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.anchor_right = 1.0
	_dialogue_panel.anchor_top = 1.0
	_dialogue_panel.anchor_bottom = 1.0
	_dialogue_panel.offset_top = -204
	_dialogue_panel.offset_bottom = -16
	_dialogue_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_dialogue_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_panel.add_theme_stylebox_override("panel", Tema.kutu(Color(0.040, 0.056, 0.080, 0.95), 18, 18, 16, Tema.CIZGI, 14))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_face = MarginContainer.new()
	_dlg_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(_dlg_face)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 6)
	_dlg_speaker = Tema.baslik("", 25, Tema.VURGU)
	v.add_child(_dlg_speaker)
	_dlg_text = Tema.etiket("", 22, Tema.YAZI)
	_dlg_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_dlg_text)
	_dlg_more = HBoxContainer.new()
	_dlg_more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_more.alignment = BoxContainer.ALIGNMENT_END
	_dlg_more.add_child(Tema.etiket("Devam", 17, Tema.SOLUK, false, "metin_kalin"))
	_dlg_more.add_child(Tema.simge_resmi("ileri", 20, Tema.VURGU))
	v.add_child(_dlg_more)
	h.add_child(v)
	_dialogue_panel.add_child(h)
	_root.add_child(_dialogue_panel)


## Bölüm başında ekranı kaplayan başlık kartı.
func _build_title_card() -> void:
	_title_card = _full_rect_ignore()
	_title_card.visible = false
	var dark := ColorRect.new()
	dark.color = Color(0.015, 0.022, 0.035, 0.72)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_card.add_child(dark)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 10)
	_card_over = Tema.baslik("", 26, Tema.VURGU)
	_card_title = Tema.etiket("", 84, Tema.YAZI, false, "baslik_kalin")
	_card_sub = Tema.etiket("", 23, Tema.SOLUK, false)
	var line := ColorRect.new()
	line.color = Tema.VURGU
	line.custom_minimum_size = Vector2(72, 3)
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for l: Label in [_card_over, _card_title, _card_sub]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_card_over)
	v.add_child(_card_title)
	v.add_child(line)
	v.add_child(_card_sub)
	var hint := Tema.etiket("Devam etmek için boşluk tuşu ya da tık" if klavye_var() else "Devam etmek için dokunun", 17, Color(Tema.SOLUK, 0.8), false)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -58
	hint.offset_bottom = -30
	_title_card.add_child(hint)
	_title_card.add_child(v)
	_root.add_child(_title_card)


## Kişinin yüz resmi ("" ya da bilinmeyen kişi: boş).
func portrait(character_id: String) -> Texture2D:
	if character_id == PLAYER_ID:
		return _portraits.al(PLAYER_ID, func(p): p.setup(game.PLAYER_MODEL))
	if session == null or character_id == "":
		return null
	var ch := session.get_character(character_id)
	if ch.is_empty():
		return null
	return _portraits.al(character_id, func(p): game._dress_person(p, ch))


## Konuşanın adından kişi kimliği (konuşma satırlarında yalnızca ad durur).
func _speaker_id(speaker: String) -> String:
	if speaker == CaseSession.PLAYER_SPEAKER:
		return PLAYER_ID
	if session:
		for c in CaseSession.arr(session.data, "characters"):
			if c.name == speaker:
				return c.id
	return ""


func _show_dialogue_line() -> void:
	var line: Dictionary = _dialogue[0] if not _dialogue.is_empty() else {}
	var card: bool = line.get("card", false)
	_title_card.visible = card
	_dialogue_panel.visible = not line.is_empty() and not card
	if line.is_empty():
		_shown_line = {}
		return
	if is_same(line, _shown_line):
		return
	_shown_line = line
	if card:
		var parts := String(line.speaker).split(": ")
		_card_over.text = parts[0].to_upper() if parts.size() > 1 else ""
		_card_title.text = parts[parts.size() - 1]
		_card_sub.text = line.text
		_title_card.modulate.a = 0.0
		create_tween().tween_property(_title_card, "modulate:a", 1.0, 0.6)
		return
	var added: bool = line.speaker == ADDED_SPEAKER
	_dlg_speaker.text = line.speaker
	_dlg_speaker.add_theme_color_override("font_color", Tema.YESIL if added else Tema.VURGU)
	_dlg_text.text = line.text
	_dlg_text.visible_characters = 0
	_dlg_reveal = 0.0
	for c in _dlg_face.get_children():
		c.queue_free()
	if added:
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(96, 96)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", Tema.kutu(Color(Tema.YESIL, 0.14), 14, 22, 22, Color(Tema.YESIL, 0.4)))
		p.add_child(Tema.simge_resmi("dosya", 52, Tema.YESIL))
		_dlg_face.add_child(p)
	else:
		_dlg_face.add_child(Tema.portre_cercevesi(portrait(_speaker_id(line.speaker)), Vector2(132, 152)))


func init(g) -> void:
	game = g
	_minimap.game = g
	session = null
	mode = Mode.TRAIT_SELECT
	_dialogue.clear()
	_chosen_traits.clear()
	_map_state = {}
	_clear_world_labels()
	_refresh()


func _full_rect_ignore() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _button(text: String, on_press: Callable, done := false, enabled := true) -> Button:
	var b := Button.new()
	b.text = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not enabled
	if done:
		b.add_theme_stylebox_override("normal", Tema.kutu(Color(Tema.YUZEY_SOLUK, 0.85), 10, 14, 8, Color(1, 1, 1, 0.04)))
	b.pressed.connect(func():
		# liste parmakla kaydırıldıysa parmağın kalktığı düğme basılmış sayılmaz
		if _drag_active or Time.get_ticks_msec() < _suppress_press_until:
			return
		if _dialogue.is_empty():
			on_press.call())
	return b


func _center_button(text: String, on_press: Callable, enabled := true, icon := "") -> Button:
	var b := _button(text, on_press, false, enabled)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size.y = 52
	if icon != "":
		b.icon = Tema.simge(icon)
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
	return b


## Yalnızca simgeden oluşan kare düğme.
func _icon_button(icon: String, on_press: Callable, side := 52.0) -> Button:
	var b := _center_button("", on_press, true, icon)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(side, side)
	return b


## Liste satırı: solda simge ya da yüz, ortada başlık ve açıklama, sağda kısa bilgi.
## o: icon, icon_color, face (doku), sub, right, right_color, right_icon, done, enabled, chosen, h, title_size
func _row(title: String, on_press: Callable, o := {}) -> Control:
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var enabled: bool = o.get("enabled", true)
	var done: bool = o.get("done", false)
	var b := _button("", on_press, done, enabled)
	b.custom_minimum_size.y = o.get("h", 60.0)
	if o.get("chosen", false):
		var sb := Tema.kutu(Color(Tema.VURGU, 0.16), 10, 14, 8, Tema.VURGU)
		sb.set_border_width_all(2)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
	m.add_child(b)
	var pad := MarginContainer.new()
	for k in [["margin_left", 14], ["margin_right", 14], ["margin_top", 9], ["margin_bottom", 9]]:
		pad.add_theme_constant_override(k[0], k[1])
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	pad.add_child(h)
	var fade := 1.0 if enabled and not done else 0.62
	if o.has("face"):
		h.add_child(Tema.portre_cercevesi(o.face, Vector2(50, 56)))
	elif o.has("icon"):
		h.add_child(Tema.simge_resmi(o.icon, 26, o.get("icon_color", Tema.VURGU)))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 1)
	v.add_child(Tema.etiket(title, o.get("title_size", 20), Tema.YAZI, true, "metin_kalin"))
	if o.get("sub", "") != "":
		v.add_child(Tema.etiket(o.sub, 16, Tema.SOLUK))
	h.add_child(v)
	if o.get("right", "") != "":
		h.add_child(Tema.rozet(o.right, o.get("right_color", Tema.SOLUK)))
	if o.has("right_icon"):
		h.add_child(Tema.simge_resmi(o.right_icon, 22, o.get("right_color", Tema.SOLUK)))
	pad.modulate.a = fade
	_ignore_mouse(pad)
	m.add_child(pad)
	return m


func _ignore_mouse(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in c.get_children():
		if k is Control:
			_ignore_mouse(k)


func _side_width() -> float:
	return minf(590.0, _root.size.x * 0.46)


## Sağdaki yan panel (konuşma, telefon, şüpheli seçimi).
func _side_panel() -> VBoxContainer:
	var p := PanelContainer.new()
	p.anchor_left = 1.0
	p.anchor_right = 1.0
	p.anchor_bottom = 1.0
	p.offset_left = -_side_width() - EDGE
	p.offset_right = -EDGE
	p.offset_top = TOP
	p.offset_bottom = -EDGE
	_content.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	return v


## Geniş orta panel (dosya, kart seçimi).
func _wide_panel() -> VBoxContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	var side := maxf(EDGE, (_root.size.x - 1240.0) / 2.0)
	p.offset_left = side
	p.offset_right = -side
	p.offset_top = TOP
	p.offset_bottom = -EDGE
	_content.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	return v


## Panel başlığı: solda ad, sağda isteğe bağlı düğmeler ve kapatma/geri düğmesi.
func _head(v: VBoxContainer, title: String, on_close: Callable, close_icon := "kapat", extra: Array = []) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var l := Tema.baslik(title, 28, Tema.YAZI, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	for e in extra:
		h.add_child(e)
	if on_close.is_valid():
		var b := _icon_button(close_icon, on_close, 48)
		b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(b)
	v.add_child(h)


func _section(list: Control, title: String) -> void:
	list.add_child(Tema.baslik(title, 19, Tema.VURGU))


func _scroll_list(parent: Control) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	_scrolls.append(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	sc.add_child(list)
	return list


## Kısa süreler dakikayla: 0,25 -> "15 dk", 2,5 -> "2,5 sa".
static func _dur(h: float) -> String:
	if h < 1.0:
		return "%d dk" % int(roundf(h * 60.0))
	return CaseSession.fmt_hours(h) + " sa"


func toast(text: String, seconds := 3.0) -> void:
	_toast.text = text
	_toast.visible = mode == Mode.EXPLORE
	_toast.reset_size()
	_toast.position.x = (_root.size.x - _toast.size.x) / 2.0
	_toast_time = seconds


# ---------- Şehir göstergeleri (HUD) ----------

func _build_hud() -> void:
	# joystick
	_joy_base = Control.new()
	_joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joy_base.size = Vector2(JOY_RADIUS * 2, JOY_RADIUS * 2)
	_joy_base.position = Vector2(40, -JOY_RADIUS * 2 - 40)
	_joy_base.draw.connect(func():
		var c := Vector2(JOY_RADIUS, JOY_RADIUS)
		_joy_base.draw_circle(c, JOY_RADIUS, Color(0.04, 0.06, 0.09, 0.42), true, -1.0, true)
		_joy_base.draw_arc(c, JOY_RADIUS - 1.5, 0, TAU, 64, Color(1, 1, 1, 0.35), 2.0, true)
		for a in 4:
			var d := Vector2.from_angle(a * PI / 2.0)
			var side := d.orthogonal()
			_joy_base.draw_polyline(PackedVector2Array([c + d * (JOY_RADIUS - 18) + side * 6, c + d * (JOY_RADIUS - 12), c + d * (JOY_RADIUS - 18) - side * 6]), Color(1, 1, 1, 0.45), 2.5, true))
	_hud.add_child(_joy_base)
	_joy_knob = Control.new()
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_knob.size = Vector2(80, 80)
	_joy_knob.draw.connect(func():
		_joy_knob.draw_circle(Vector2(40, 42), 36, Color(0, 0, 0, 0.35), true, -1.0, true)
		_joy_knob.draw_circle(Vector2(40, 40), 35, Tema.YAZI, true, -1.0, true)
		_joy_knob.draw_circle(Vector2(40, 40), 28, Color("#CFC6B4"), true, -1.0, true))
	_joy_base.add_child(_joy_knob)
	set_joystick_knob(Vector2.ZERO)

	# mini harita
	_minimap = MapView.new()
	_minimap.mini = true
	_minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_minimap.size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	_minimap.position = Vector2(-MINIMAP_SIZE - EDGE, TOP)
	_minimap.place_tapped.connect(func(_id): _open_map())
	_hud.add_child(_minimap)

	# yakınlaştırma
	_zoom_box = VBoxContainer.new()
	_zoom_box.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_zoom_box.position = Vector2(EDGE, -150 if _can_fullscreen() else -90)
	_zoom_box.add_theme_constant_override("separation", 8)
	for pair in [["arti", -2.5], ["eksi", 2.5]]:
		_zoom_box.add_child(_icon_button(pair[0], func(): game.cam.zoom_by(pair[1]), 56))
	if _can_fullscreen():
		_zoom_box.add_child(_icon_button("tam_ekran", _toggle_fullscreen, 56))
	_hud.add_child(_zoom_box)

	# araba kontrolleri: solda direksiyon simidi ya da sol/sağ tuşları, sağda fren ve gaz pedalı
	# (basılı tutulur, aynı anda birkaçı)
	_load_settings()
	_pads_root = Control.new()
	_pads_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pads_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_pads_root)
	for spec in [["sol", "geri", Vector2(30, -170), Vector2(130, 140)],
			["sag", "ileri", Vector2(176, -170), Vector2(130, 140)]]:
		var pnl := PanelContainer.new()
		pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_anchor_bottom_left(pnl, spec[2], spec[3])
		pnl.add_child(Tema.simge_resmi(spec[1], 72, Color.WHITE))
		_pads_root.add_child(pnl)
		_pads[spec[0]] = pnl
	_wheel = SteeringWheel.new()
	_anchor_bottom_left(_wheel, Vector2(26, -262), Vector2(240, 240))
	_pads_root.add_child(_wheel)
	for spec in [["fren", "FREN", "durunca geri", Color(0.70, 0.22, 0.18), Vector2(-300, -196), Vector2(120, 176)],
			["gaz", "GAZ", "", Color(0.16, 0.52, 0.32), Vector2(-160, -230), Vector2(128, 210)]]:
		var pd := Pedal.new()
		pd.title = spec[1]
		pd.subtitle = spec[2]
		pd.color = spec[3]
		pd.anchor_left = 1.0
		pd.anchor_right = 1.0
		pd.anchor_top = 1.0
		pd.anchor_bottom = 1.0
		pd.offset_left = spec[4].x
		pd.offset_top = spec[4].y
		pd.offset_right = spec[4].x + spec[5].x
		pd.offset_bottom = spec[4].y + spec[5].y
		_pads_root.add_child(pd)
		_pads[spec[0]] = pd
	_steer_toggle = Button.new()
	_steer_toggle.focus_mode = Control.FOCUS_NONE
	_steer_toggle.add_theme_font_size_override("font_size", 16)
	_anchor_bottom_left(_steer_toggle, Vector2(326, -62), Vector2(230, 44))
	_steer_toggle.pressed.connect(toggle_steer_mode)
	_pads_root.add_child(_steer_toggle)
	_apply_steer_mode()
	highlight_pads([])

	# eylem düğmeleri (sağ alt)
	_actions = VBoxContainer.new()
	_actions.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_actions.add_theme_constant_override("separation", 10)
	_actions.alignment = BoxContainer.ALIGNMENT_END
	_actions.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_actions.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_actions.position = Vector2(-24, -24)
	_hud.add_child(_actions)

	# hedef bilgisi (üst orta)
	_target_panel = PanelContainer.new()
	_target_panel.add_theme_stylebox_override("panel", Tema.kutu(Tema.PANEL, 22, 16, 4, Color(Tema.VURGU, 0.4), 6))
	_target_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_target_panel.position.y = TOP
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 10)
	th.add_child(Tema.simge_resmi("hedef", 24, Tema.VURGU))
	_target_label = Tema.etiket("", 19, Tema.YAZI, false, "metin_kalin")
	_target_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(_target_label)
	var clear := _icon_button("kapat", func():
		game.set_target("", "")
		refresh_hud(), 40)
	clear.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	clear.add_theme_color_override("icon_normal_color", Tema.SOLUK)
	th.add_child(clear)
	_target_panel.add_child(th)
	_hud.add_child(_target_panel)

	# bulunulan yer (sol üst)
	_place_panel = PanelContainer.new()
	_place_panel.add_theme_stylebox_override("panel", Tema.kutu(Tema.PANEL, 12, 12, 6, Tema.CIZGI))
	_place_panel.position = Vector2(EDGE, TOP)
	_place_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 8)
	ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ph.add_child(Tema.simge_resmi("konum", 20, Tema.VURGU))
	_place_label = Tema.etiket("", 18, Tema.YAZI, false, "metin_kalin")
	ph.add_child(_place_label)
	_place_panel.add_child(ph)
	_hud.add_child(_place_panel)

	# tuş rehberi (alt orta, yalnızca bilgisayarda)
	_key_hint = Tema.etiket("", 15, Color(Tema.YAZI, 0.85), false)
	_key_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_key_hint.add_theme_stylebox_override("normal", Tema.kutu(Color(0.04, 0.06, 0.09, 0.5), 10, 14, 6))
	_hud.add_child(_key_hint)


## Bilgisayarda mı oynanıyor (masaüstü ya da bilgisayar tarayıcısı)? Tuş rehberi ve kısayollar buna göre görünür.
static func klavye_var() -> bool:
	if OS.has_feature("web"):
		return not OS.has_feature("web_android") and not OS.has_feature("web_ios")
	return OS.has_feature("pc")


## Tarayıcıda tam ekran düğmesi. iPhone tarayıcıları tam ekrana izin vermez, orada gösterilmez.
static func _can_fullscreen() -> bool:
	return OS.has_feature("web") and not OS.has_feature("web_ios")


func _toggle_fullscreen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _update_key_hint(exploring: bool) -> void:
	_key_hint.visible = exploring and klavye_var()
	if not _key_hint.visible:
		return
	var left := 0.0
	var right := _root.size.x
	if game.in_car:
		_key_hint.text = "W gaz  •  S fren ve geri\nA / D direksiyon  •  F arabadan in"
		if _pads_root.visible:  # direksiyon düğmesi ile pedalların arasına
			left = 566.0
			right -= 310.0
	else:
		_key_hint.text = "WASD yürü  •  Fareyle sürükle: çevrene bak  •  Tekerlek: yakınlaş\nE konuş, incele, gir  •  M harita  •  T telefon  •  Q dosya  •  Esc kapat"
	_key_hint.reset_size()
	_key_hint.position = Vector2((left + right - _key_hint.size.x) / 2.0, _root.size.y - _key_hint.size.y - 16.0)


func joystick_visible() -> bool:
	return _hud.visible and _joy_base.visible and movement_allowed()


func joystick_center() -> Vector2:
	return _joy_base.get_global_rect().get_center()


func joystick_radius() -> float:
	return JOY_RADIUS


## Joystick'in dokunma alanı (görselinden biraz geniş).
func joystick_zone() -> Rect2:
	return _joy_base.get_global_rect().grow(36)


func _anchor_bottom_left(c: Control, off: Vector2, sz: Vector2) -> void:
	c.anchor_left = 0.0
	c.anchor_right = 0.0
	c.anchor_top = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = off.x
	c.offset_top = off.y
	c.offset_right = off.x + sz.x
	c.offset_bottom = off.y + sz.y


## Direksiyon simidi ile sol/sağ tuşları arasında geçiş; seçim ayarlara kaydedilir.
func toggle_steer_mode() -> void:
	steer_mode = "tuslar" if steer_mode == "direksiyon" else "direksiyon"
	_apply_steer_mode()
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("surus", "yonlendirme", steer_mode)
	cfg.save(SETTINGS_PATH)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var m := str(cfg.get_value("surus", "yonlendirme", steer_mode))
		if m in ["direksiyon", "tuslar"]:
			steer_mode = m


func _apply_steer_mode() -> void:
	var wheel := steer_mode == "direksiyon"
	_wheel.visible = wheel
	_pads["sol"].visible = not wheel
	_pads["sag"].visible = not wheel
	_steer_toggle.text = "Sol/sağ tuşlarına geç" if wheel else "Direksiyon simidine geç"


func wheel_center() -> Vector2:
	return _wheel.center()


func set_wheel(angle: float, held: bool) -> void:
	_wheel.angle = angle
	_wheel.held = held


func drive_pads_visible() -> bool:
	return _hud.visible and _pads_root.visible and movement_allowed()


## Ekran noktasındaki araba düğmesi ("gaz", "fren", "sol", "sag" ya da boş).
func pad_at(p: Vector2) -> String:
	if _wheel.visible and p.distance_to(_wheel.center()) <= _wheel.radius() + 12.0:
		return "direksiyon"
	for k in _pads:
		var c: Control = _pads[k]
		if c.visible and c.get_global_rect().grow(10).has_point(p):
			return k
	return ""


func highlight_pads(on: Array) -> void:
	for k in _pads:
		if k == "gaz" or k == "fren":
			_pads[k].pressed = on.has(k)
			continue
		var c := Color(Tema.VURGU, 0.75) if on.has(k) else Color(0.04, 0.06, 0.09, 0.55)
		(_pads[k] as PanelContainer).add_theme_stylebox_override("panel", Tema.kutu(c, 22, 8, 8, Color(1, 1, 1, 0.25)))


func set_joystick_knob(v: Vector2) -> void:
	_joy_knob.position = Vector2(JOY_RADIUS, JOY_RADIUS) + v * JOY_RADIUS - _joy_knob.size / 2.0
	_joy_knob.queue_redraw()


## Ekrandaki bir nokta arayüz öğesinin üstünde mi? (sahneye dokunma sayılmasın)
func point_over_ui(p: Vector2) -> bool:
	if _top_bar.visible and _top_bar.get_global_rect().has_point(p):
		return true
	if _hud.visible:
		for c in [_minimap, _zoom_box, _actions, _target_panel, _pads_root]:
			if c == _pads_root:
				continue
			if c.is_visible_in_tree() and c.get_global_rect().has_point(p):
				return true
	for c in _content.get_children():
		if c is Control and c.visible and c.get_global_rect().has_point(p):
			return true
	return false


func refresh_hud() -> void:
	var exploring := session != null and mode == Mode.EXPLORE and _dialogue.is_empty()
	_hud.visible = session != null and mode == Mode.EXPLORE
	_joy_base.visible = exploring and not game.in_car
	_pads_root.visible = exploring and game.in_car and not game.car.is_auto()
	_minimap.visible = game.current_room == "" and _dialogue.is_empty()
	_zoom_box.visible = _dialogue.is_empty()
	for c in _actions.get_children():
		_actions.remove_child(c)
		c.queue_free()
	_key_action = Callable()
	_update_key_hint(exploring)
	if not exploring:
		_target_panel.visible = false
		_place_panel.visible = false
		return
	var keys := klavye_var()
	var add := func(text: String, icon: String, cb: Callable, strong := false):
		if strong:
			_key_action = cb
		var b := _center_button(text + (("  (E)" if strong else "  (F)") if keys else ""), cb, true, icon)
		b.custom_minimum_size = Vector2(250, 60)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if strong:
			Tema.vurgula(b)
		_actions.add_child(b)
	if game.in_car:
		if game.car.is_auto():
			add.call("Atla (hemen var)", "ileri", func(): game.skip_drive(), true)
		add.call("Arabadan in", "cikis", func(): game.exit_car())
	else:
		var near: Dictionary = game.nearest_interactable()
		if near.has("door"):
			var door: Dictionary = near.door
			if door.kind == "gir":
				add.call("Gir: " + door.label, "kapi", func(): use_door(door), true)
			else:
				add.call("Çık", "cikis", func(): use_door(door), true)
		elif not near.is_empty():
			var cid := CaseSession.s(near, "characterId")
			var text: String = ("Konuş: " + session.get_character(cid).name) if cid != "" else ("İncele: " + CaseSession.s(near, "label"))
			add.call(text, "konus" if cid != "" else "incele", func(): on_scene_object_tapped(near), true)
		if game.can_enter_car():
			add.call("Arabaya bin", "araba", func(): game.enter_car())
	_actions.reset_size()
	var lift := 250.0 if _pads_root.visible else 0.0
	_actions.position = Vector2(_root.size.x - _actions.size.x - 24, _root.size.y - _actions.size.y - 24 - lift)
	_update_target_panel()


func _update_target_panel() -> void:
	var has: bool = not game.target.is_empty() and game.player != null
	_target_panel.visible = has and mode == Mode.EXPLORE and _dialogue.is_empty()
	if has:
		var d: float = game.player.global_position.distance_to(game.target.position)
		_target_label.text = "%s  •  %d m" % [String(game.target.label).split(" (")[0], int(d)]
		_target_panel.reset_size()
		_target_panel.position.x = (_root.size.x - _target_panel.size.x) / 2.0
	var text := ""
	if game.player:
		if game.current_room != "":
			var r: Dictionary = game.city.rooms[game.current_room]
			text = String(r.def.name)
		else:
			var place: String = game.city.place_at(game.player.global_position)
			if place != "":
				text = game.city.place_name(place)
	_place_panel.visible = text != "" and mode == Mode.EXPLORE and _dialogue.is_empty()
	if text != "":
		_place_label.text = text
		_place_panel.reset_size()


# ---------- Durum ve yeniden çizim ----------

## Sahneye dokunma/sürükleme şu an serbest mi?
func scene_input_allowed() -> bool:
	return _dialogue.is_empty() and mode == Mode.EXPLORE


## Oyuncu yürüyebilir/sürebilir mi?
func movement_allowed() -> bool:
	return _dialogue.is_empty() and mode == Mode.EXPLORE


func _refresh() -> void:
	for c in _content.get_children():
		c.queue_free()

	var in_case := session != null and mode != Mode.TRAIT_SELECT
	var card: bool = not _dialogue.is_empty() and _dialogue[0].get("card", false)
	_top_bar.visible = in_case and not card
	_top_scrim.visible = _top_bar.visible
	_labels_layer.visible = in_case and mode == Mode.EXPLORE and _dialogue.is_empty()
	_blocker.visible = not _dialogue.is_empty()
	# konuşmada kutu solda durur, sağdaki soru listesi görünür kalır
	var side := _side_width() + EDGE * 2.0 if mode == Mode.TALK else maxf(EDGE, (_root.size.x - 1180.0) / 2.0)
	_dialogue_panel.offset_left = EDGE if mode == Mode.TALK else side
	_dialogue_panel.offset_right = -side
	_dialogue_panel.offset_top = -204
	_show_dialogue_line()

	if in_case:
		_draw_top_bar()
	refresh_hud()
	if game and game.cam and mode != Mode.TALK:
		game.end_face_to_face()

	match mode:
		Mode.TRAIT_SELECT: _draw_trait_select()
		Mode.TALK: _draw_talk()
		Mode.PICK_STATEMENT: _draw_pick_statement()
		Mode.PICK_EVIDENCE: _draw_pick_evidence()
		Mode.DOSSIER: _draw_dossier()
		Mode.TRANSCRIPT: _draw_transcript()
		Mode.ROOMS: _draw_rooms()
		Mode.PHONE: _draw_phone()
		Mode.MAP: _draw_map()
		Mode.CONFRONT: _draw_confront()
		Mode.ENDED: _draw_ended()


func _set_mode(m: Mode) -> void:
	mode = m
	if m != Mode.EXPLORE:
		_toast_time = 0.0
		_toast.visible = false
	if m != Mode.TALK:
		_approach_topic = ""
		_force_confirm = false
	_refresh()


func _process(delta: float) -> void:
	_update_world_labels()
	if _dialogue_panel.visible:
		if _dlg_text.visible_characters >= 0:
			_dlg_reveal += delta * REVEAL_SPEED
			_dlg_text.visible_characters = int(_dlg_reveal)
			if _dlg_text.visible_characters >= _dlg_text.text.length():
				_dlg_text.visible_characters = -1
		_dlg_more.modulate.a = 0.55 + 0.45 * sin(Time.get_ticks_msec() / 240.0) if _dlg_text.visible_characters < 0 else 0.0
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast.modulate.a = clampf(_toast_time * 2.0, 0.0, 1.0)
		# Konuşma ya da menü açılınca kutuların üstüne binmesin.
		_toast.visible = _toast_time > 0.0 and mode == Mode.EXPLORE
	if session != null and mode == Mode.EXPLORE:
		_hud_tick += delta
		if _hud_tick > 0.25:
			_hud_tick = 0.0
			var near: Dictionary = game.nearest_interactable()
			var key: String = str(near.get("id", "")) + "|" + str(game.in_car) + "|" + str(game.can_enter_car()) + "|" + str(game.car.is_auto() if game.car else false)
			if key != _last_near:
				_last_near = key
				refresh_hud()
			_update_target_panel()


## Yolda zaman geçince: saat güncellenir, bu arada biten ekip görevleri bildirilir.
func on_time_passed() -> void:
	if _clock_label and is_instance_valid(_clock_label):
		_clock_label.text = session.clock_text()
	var r := session.take_finished_tasks()
	if not r.lines.is_empty():
		_enqueue_lines(r)
		game.refresh_visibility()
		_build_world_labels()
		_refresh()


func on_target_reached() -> void:
	toast("Hedefe vardınız.")
	refresh_hud()


func on_arrived(place_id: String) -> void:
	toast(game.city.place_name(place_id) + " önündesiniz.")
	refresh_hud()


# ---------- Başkomiser özellik seçimi ----------

## Açılış ekranı: solda oyunun adı, sağda başkomiser özellikleri. Yerleşim değişirse ci/emulator-dene.sh
## içindeki dokunma noktaları da değişmeli.
func _draw_trait_select() -> void:
	var shade := Tema.gecis([Color(0.02, 0.03, 0.05, 0.86), Color(0.02, 0.03, 0.05, 0.30), Color(0.02, 0.03, 0.05, 0.45)], true)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content.add_child(shade)

	var left := VBoxContainer.new()
	left.set_anchors_preset(Control.PRESET_FULL_RECT)
	left.offset_left = 56
	left.offset_right = -TRAIT_PANEL_WIDTH - 60
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 6)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(Tema.baslik("KIYIKENT CİNAYET BÜROSU", 21, Tema.VURGU))
	left.add_child(Tema.etiket("SON İFADE", 104, Tema.YAZI, false, "baslik_kalin"))
	var line := ColorRect.new()
	line.color = Tema.VURGU
	line.custom_minimum_size = Vector2(90, 4)
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(line)
	var gap := Control.new()
	gap.custom_minimum_size.y = 10
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(gap)
	left.add_child(Tema.etiket(CaseSession.s(game.data, "title"), 24, Tema.YAZI, true, "metin_kalin"))
	left.add_child(Tema.etiket("Herkes bir şey anlatır. Gerçeği söyleyeni siz bulursunuz.", 19, Tema.SOLUK))
	_content.add_child(left)
	var ver := Tema.etiket(build_label(), 14, Color(Tema.SOLUK, 0.8), false)
	ver.anchor_top = 1.0
	ver.anchor_bottom = 1.0
	ver.offset_left = 56
	ver.offset_top = -44
	_content.add_child(ver)
	var kal := _kalite_dugmesi()
	kal.anchor_top = 1.0
	kal.anchor_bottom = 1.0
	kal.offset_left = 54
	kal.offset_right = 354
	kal.offset_top = -100
	kal.offset_bottom = -56
	_content.add_child(kal)

	var p := PanelContainer.new()
	p.anchor_left = 1.0
	p.anchor_right = 1.0
	p.anchor_bottom = 1.0
	p.offset_left = -TRAIT_PANEL_WIDTH - 28
	p.offset_right = -28
	p.offset_top = 22
	p.offset_bottom = -22
	_content.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	p.add_child(v)
	v.add_child(Tema.baslik("Başkomiser dosyanız", 30))
	v.add_child(Tema.etiket("Sizi siz yapan %d özelliği seçin. Sorgularda, olay yerinde ve ekibinizle çalışırken fark yaratır." % Traits.PLAYER_TRAIT_COUNT, 17, Tema.SOLUK))
	var full := _chosen_traits.size() >= Traits.PLAYER_TRAIT_COUNT
	var list := _scroll_list(v)
	for t in Traits.PLAYER_TRAITS:
		var on: bool = t.id in _chosen_traits
		list.add_child(_row(t.name, func(): toggle_trait(t.id), {"sub": t.description, "icon": TRAIT_ICONS.get(t.id, "rozet"),
				"chosen": on, "done": full and not on, "h": 80.0, "title_size": 21,
				"right_icon": "onay" if on else "arti", "right_color": Tema.VURGU if on else Color(Tema.SOLUK, 0.5)}))
	var start := _center_button("Göreve başla  (%d/%d)" % [_chosen_traits.size(), Traits.PLAYER_TRAIT_COUNT], begin_case, _chosen_traits.size() == Traits.PLAYER_TRAIT_COUNT)
	start.custom_minimum_size.y = 58
	if _chosen_traits.size() == Traits.PLAYER_TRAIT_COUNT:
		Tema.vurgula(start)
	v.add_child(start)


## Görüntü kalitesi: her basışta sıradaki seçeneğe geçer (Otomatik, Düşük, Orta, Yüksek).
func _kalite_dugmesi() -> Button:
	var b := _center_button("Görüntü kalitesi: " + game.kalite.ad(), func():
		game.kalite.sonraki()
		_refresh())
	b.add_theme_font_size_override("font_size", 17)
	b.custom_minimum_size.y = 44
	return b


## Hangi APK'nin kurulu olduğu görülsün diye: sürüm ve (bulutta derlendiyse) derleme kodu ve saati.
static func build_label() -> String:
	var t := "Sürüm " + str(ProjectSettings.get_setting("application/config/version", "?"))
	var f := FileAccess.open("res://surum.json", FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			t += "  •  derleme %s (%s)" % [d.get("commit", "?"), d.get("tarih", "?")]
	else:
		t += "  •  yerel derleme"
	return t


func toggle_trait(id: String) -> void:
	if id in _chosen_traits:
		_chosen_traits.erase(id)
	elif _chosen_traits.size() < Traits.PLAYER_TRAIT_COUNT:
		_chosen_traits.append(id)
	print("SON_IFADE_OZELLIK %s" % [_chosen_traits])
	_refresh()


func begin_case() -> void:
	game.start_case(_chosen_traits)
	session = game.session
	var d := session.data
	var speaker := session.speaker_name(CaseSession.s(d, "briefingSpeakerId"))
	_dialogue.append({"speaker": d.title, "text": CaseSession.s(d, "subtitle"), "card": true})
	for l in CaseSession.arr(d, "briefing"):
		_dialogue.append({"speaker": speaker, "text": l})
	_build_world_labels()
	mode = Mode.BRIEFING
	_refresh()


## Diyalogdaki bütün satırları geçer (deneme turu için).
func skip_dialogue() -> void:
	_dialogue.clear()
	if mode == Mode.BRIEFING:
		mode = Mode.EXPLORE
	_refresh()


func has_dialogue() -> bool:
	return not _dialogue.is_empty()


# ---------- Üst çubuk ----------

func _draw_top_bar() -> void:
	for c in _top_info.get_children():
		c.queue_free()
	for c in _top_buttons.get_children():
		c.queue_free()
	_top_info.add_child(Tema.baslik("Bölüm 1", 21, Tema.VURGU))
	_top_info.add_child(_divider())
	_top_info.add_child(Tema.simge_resmi("saat", 21, Tema.SOLUK))
	_clock_label = Tema.etiket(session.clock_text(), 20, Tema.YAZI, false, "metin_kalin")
	_top_info.add_child(_clock_label)
	_top_info.add_child(_divider())
	var b := session.badge
	var badge_color := Tema.VURGU_ACIK if b >= 50 else Tema.KIRMIZI
	_top_info.add_child(Tema.simge_resmi("rozet", 23, badge_color))
	_top_info.add_child(Tema.etiket(str(b), 20, badge_color, false, "metin_kalin"))
	for c in _top_info.get_children():
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	if mode == Mode.BRIEFING or mode == Mode.ENDED:
		return
	var add := func(text: String, icon: String, m: int, cb: Callable, enabled := true):
		var btn := _center_button(text, cb, enabled, icon)
		btn.custom_minimum_size = Vector2(0, 48)
		btn.add_theme_font_size_override("font_size", 19)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if m == mode:
			btn.add_theme_stylebox_override("normal", Tema.kutu(Color(Tema.VURGU, 0.22), 10, 14, 8, Tema.VURGU))
		elif enabled:
			btn.add_theme_stylebox_override("normal", Tema.kutu(Tema.PANEL, 10, 14, 8, Tema.CIZGI))
		_top_buttons.add_child(btn)
	add.call("Harita", "harita", Mode.MAP, _open_map)
	add.call("Telefon", "telefon", Mode.PHONE, func(): _set_mode(Mode.PHONE))
	add.call("Dosya  %d" % session.card_ids().size(), "dosya", Mode.DOSSIER, func(): _set_mode(Mode.DOSSIER))
	add.call("Yüzleş", "kelepce", Mode.CONFRONT, _start_confrontation, session.can_start_confrontation())
	var waiting := session.has_pending_tasks()
	add.call("Bekle" if waiting else "Mola", "bekle" if waiting else "mola", -1, func(): _enqueue(session.wait_for_next_task()))


func _divider() -> Control:
	var r := ColorRect.new()
	r.color = Color(1, 1, 1, 0.16)
	r.custom_minimum_size = Vector2(1, 22)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


# ---------- Sahnedeki etiketler ----------

func _clear_world_labels() -> void:
	for l in _world_labels.values():
		l.queue_free()
	_world_labels.clear()


func _build_world_labels() -> void:
	_clear_world_labels()
	for id in game._objects:
		var def: Dictionary = game._defs[id]
		if def.get("decor", false) or _world_labels.has(def.id):
			continue
		var l := Tema.etiket("", 17, Tema.YAZI, false, "metin_kalin")
		l.set_meta("durum", "")
		_labels_layer.add_child(l)
		_world_labels[def.id] = l


func _update_world_labels() -> void:
	if session == null or not _labels_layer.visible or game.player == null:
		return
	var cam: Camera3D = game.cam
	var pp: Vector3 = game.player.global_position
	for id in _world_labels:
		var l: Label = _world_labels[id]
		var n: Node3D = game._objects[id]
		var def: Dictionary = game._defs[id]
		var world: Vector3 = game.world_label_position(id)
		var range_m: float = game.LABEL_RANGE if CaseSession.s(def, "characterId") != "" else 13.0
		if not n.visible or cam.is_position_behind(world) or world.distance_to(pp) > range_m:
			l.visible = false
			continue
		l.visible = true
		var text: String
		var look := "kisi"
		var cid := CaseSession.s(def, "characterId")
		if cid != "":
			var ch := session.get_character(cid)
			text = String(ch.name).replace("Komiser ", "").split(" ")[0]
		else:
			var done := session.is_inspected(def.id)
			# Gözlem: incelenmemiş ayrıntının adı da görünür; yoksa yalnızca "?" işareti.
			text = def.label if done else ("?  " + def.label if session.shows_evidence_markers() else "?")
			look = "bitti" if done else "yeni"
		l.text = text
		if l.get_meta("durum") != look:
			l.set_meta("durum", look)
			match look:
				"kisi": l.add_theme_stylebox_override("normal", Tema.kutu(Color(0.05, 0.07, 0.10, 0.82), 13, 11, 3, Color(1, 1, 1, 0.22)))
				"yeni": l.add_theme_stylebox_override("normal", Tema.kutu(Tema.VURGU, 13, 10, 3, Color(1, 1, 1, 0.5)))
				"bitti": l.add_theme_stylebox_override("normal", Tema.kutu(Color(0.05, 0.07, 0.10, 0.5), 13, 10, 3))
			l.add_theme_color_override("font_color", Tema.MUREKKEP if look == "yeni" else (Color(Tema.SOLUK, 0.8) if look == "bitti" else Tema.YAZI))
		l.reset_size()
		var sp := cam.unproject_position(world)
		l.position = sp - Vector2(l.size.x / 2.0, l.size.y)


# ---------- Sahneye dokunma ----------

func on_scene_object_tapped(def: Dictionary) -> void:
	var cid := CaseSession.s(def, "characterId")
	_enqueue(session.inspect(def), false)  # kişilerde kişi kartı (ilk tanışma)
	game.refresh_visibility()
	if cid != "":
		_open_talk(cid, false)
	else:
		_refresh()


func talk_to_pedestrian(p: Node3D) -> void:
	var line: String = game.ambient.speak(p)
	if line != "":
		_dialogue.append({"speaker": "Yoldan geçen", "text": line})
		_refresh()


# ---------- Diyalog ----------

func _enqueue(r: ActionResult, refresh := true) -> void:
	if r == null:
		return
	_enqueue_lines(r)
	_enqueue_lines(session.take_finished_tasks())  # bu sırada biten ekip görevleri
	game.refresh_visibility()
	if session.phase == CaseSession.Phase.SOLVED:
		mode = Mode.ENDED
	if refresh:
		_refresh()


func _enqueue_lines(r: ActionResult) -> void:
	_dialogue.append_array(r.lines)
	for c in r.new_cards:
		_dialogue.append({"speaker": ADDED_SPEAKER, "text": CaseSession.kind_display_name(c.kind) + ": " + c.title
				+ ("  (zorla alındı, delil sayılmaz)" if session.is_coerced(c.id) else "")})


func _advance_dialogue() -> void:
	# yazı hâlâ akıyorsa ilk dokunuş tamamlar
	if _dialogue_panel.visible and _dlg_text.visible_characters >= 0:
		_dlg_text.visible_characters = -1
		return
	_dialogue.pop_front()
	if _dialogue.is_empty() and mode == Mode.BRIEFING:
		mode = Mode.EXPLORE
	_refresh()


func _on_blocker_input(event: InputEvent) -> void:
	var tapped: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed)
	if tapped and not _dialogue.is_empty():
		_advance_dialogue()
		get_viewport().set_input_as_handled()


## Listeleri parmakla (ya da fareyle) yukarı aşağı sürükleyerek kaydırır. Godot'nun kendi kaydırması
## düğmelerin üstünde başlayan sürüklemeyi yakalamadığı için burada, olay düğmelere ulaşmadan ele alınır.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag_sc = _scroll_at(event.position)
			_drag_from = event.position
			_drag_active = false
			if _drag_sc:
				_drag_scroll0 = _drag_sc.scroll_vertical
		else:
			if _drag_active:
				_suppress_press_until = Time.get_ticks_msec() + 120
			_drag_active = false
			_drag_sc = null
	elif event is InputEventMouseMotion and _drag_sc != null and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		if not is_instance_valid(_drag_sc):
			_drag_sc = null
			return
		var dy: float = event.position.y - _drag_from.y
		if not _drag_active and absf(dy) > DRAG_THRESHOLD:
			_drag_active = true
		if _drag_active:
			_drag_sc.scroll_vertical = int(_drag_scroll0 - dy)
			get_viewport().set_input_as_handled()


func _scroll_at(pos: Vector2) -> ScrollContainer:
	for i in range(_scrolls.size() - 1, -1, -1):
		var sc := _scrolls[i]
		if not is_instance_valid(sc):
			_scrolls.remove_at(i)
			continue
		if sc.is_visible_in_tree() and sc.get_global_rect().has_point(pos):
			var bar := sc.get_v_scroll_bar()
			if bar and bar.max_value > sc.size.y:  # gerçekten kayacak kadar uzun
				return sc
	return null


func _unhandled_key_input(event: InputEvent) -> void:
	# Klavye: boşluk / Enter / E diyaloğu ilerletir, Esc paneli kapatır; şehirde E yakındaki eylemi yapar,
	# F arabaya bindirir ve indirir, M, T, Q ekranları açıp kapatır.
	if not event.is_pressed() or event.is_echo():
		return
	var key: Key = event.physical_keycode
	if not _dialogue.is_empty():
		if event.is_action("ui_accept") or key == KEY_E:
			_advance_dialogue()
	elif event.is_action("ui_cancel"):
		_go_back()
	elif session == null:
		return
	elif key == KEY_M:
		_toggle_screen(Mode.MAP)
	elif key == KEY_T:
		_toggle_screen(Mode.PHONE)
	elif key == KEY_Q:
		_toggle_screen(Mode.DOSSIER)
	elif mode != Mode.EXPLORE:
		return
	elif key == KEY_E and _key_action.is_valid():
		_key_action.call()
	elif key == KEY_F:
		if game.in_car:
			game.exit_car()
		elif game.can_enter_car():
			game.enter_car()


## Harita, telefon ya da dosyayı tuşla açar; açıksa kapatır.
func _toggle_screen(m: Mode) -> void:
	if mode == m:
		_go_back()
	elif mode in [Mode.EXPLORE, Mode.MAP, Mode.PHONE, Mode.DOSSIER]:
		if m == Mode.MAP:
			_open_map()
		else:
			_set_mode(m)


## Android geri tuşu / geri hareketi: oyunu kapatmaz (kayıt yok, vaka kaybolurdu), açık paneli kapatır.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


func _go_back() -> void:
	if _dialogue.is_empty() and mode in [Mode.TALK, Mode.PHONE, Mode.MAP, Mode.DOSSIER, Mode.TRANSCRIPT, Mode.ROOMS]:
		_set_mode(Mode.EXPLORE)


# ---------- Konuşma ----------

## Biriyle konuşmayı açar. remote: telefonla (ekip) konuşma; değilse yüz yüze.
func _open_talk(character_id: String, remote: bool) -> void:
	_talk_id = character_id
	_talk_remote = remote
	_approach_topic = ""
	_force_confirm = false
	mode = Mode.TALK
	var ch := session.get_character(character_id)
	var reason := session.closed_reason(character_id)
	_dialogue.append({"speaker": ch.name, "text": reason if reason != "" else CaseSession.s(ch, "greeting")})
	if not remote:
		game.begin_face_to_face(character_id)
	_refresh()
	if not remote:
		game.begin_face_to_face(character_id)


func open_talk(character_id: String, remote := false) -> void:
	_open_talk(character_id, remote)


func _draw_talk() -> void:
	var ch := session.get_character(_talk_id)
	var is_team: bool = ch.get("isTeam", false)
	var v := _side_panel()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	head.add_child(Tema.portre_cercevesi(portrait(_talk_id), Vector2(92, 104), true))
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hv.add_theme_constant_override("separation", 4)
	hv.add_child(Tema.baslik(ch.name, 27))
	hv.add_child(Tema.etiket(CaseSession.s(ch, "role"), 16, Tema.SOLUK))
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 5)
	if _talk_remote:
		chips.add_child(Tema.rozet("Telefonda", Tema.MAVI))
	for id in CaseSession.arr(ch, "traits"):
		chips.add_child(Tema.rozet(Traits.display_name(id), Tema.VURGU))
	if is_team:
		for id in CaseSession.arr(ch, "skills"):
			chips.add_child(Tema.rozet(Traits.display_name(id), Tema.YESIL))
	hv.add_child(chips)
	head.add_child(hv)
	var x := _icon_button("kapat", func(): _set_mode(Mode.EXPLORE), 48)
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(x)
	v.add_child(head)
	if is_team and session.is_busy(ch.id):
		v.add_child(Tema.etiket("Görevde: %s (%s sa kaldı)" % [session.busy_task_title(ch.id), CaseSession.fmt_hours(session.busy_hours_left(ch.id))], 17, Tema.VURGU))

	if not is_team and not ch.get("official", false):
		var st := session.get_state(ch.id)
		var bars := HBoxContainer.new()
		bars.add_theme_constant_override("separation", 20)
		bars.add_child(Tema.cubuk("Güven", "guven", st.trust / 10.0, Tema.YESIL))
		bars.add_child(Tema.cubuk("Gerginlik", "gerilim", st.tension / float(maxi(1, int(ch.get("tensionLimit", 1)))), Tema.KIRMIZI))
		v.add_child(bars)

	var can_talk := session.can_talk(ch.id)
	var list := _scroll_list(v)
	var add := func(text: String, cb: Callable, o := {}):
		o.enabled = can_talk
		list.add_child(_row(text, cb, o))

	if _force_confirm:
		add.call("Evet, fiziksel baskı uygula", func():
			_force_confirm = false
			_enqueue(session.use_force(_talk_id)), {"icon": "uyari", "icon_color": Tema.KIRMIZI, "right_color": Tema.KIRMIZI,
			"right": "rozet -%d" % CaseSession.FORCE_PENALTY, "sub": "Savcılığa şikâyet edilebilirsiniz; alınan söz delil sayılmaz."})
		add.call("Vazgeç", func():
			_force_confirm = false
			_refresh(), {"icon": "geri", "icon_color": Tema.SOLUK})
	elif _approach_topic != "":
		var topic: Dictionary = {}
		for t in CaseSession.arr(ch, "topics"):
			if t.id == _approach_topic:
				topic = t
		list.add_child(Tema.etiket(topic.title, 19, Tema.YAZI, true, "metin_kalin"))
		add.call("Anlayışlı sor", func(): _ask(topic, CaseSession.Approach.GENTLE), {"icon": "guven", "icon_color": Tema.YESIL, "sub": "Sakin ve güven veren bir ses tonu", "h": 70.0})
		add.call("Sert sor", func(): _ask(topic, CaseSession.Approach.HARSH), {"icon": "gerilim", "icon_color": Tema.KIRMIZI, "sub": "Sıkıştıran, baskılı bir ses tonu", "h": 70.0})
		add.call("Vazgeç", func():
			_approach_topic = ""
			_refresh(), {"icon": "geri", "icon_color": Tema.SOLUK})
	else:
		# numara isteme: yüz yüzeyken her komisere sorulabilir (teknik takipçi verir); telefonda yalnızca ona
		if is_team:
			var officer := session.phone_officer()
			for who in session.number_requests():
				if _talk_remote and officer.get("id", "") != ch.id:
					continue
				add.call("Numara iste: " + who.name, func(): request_number(ch.id, who.id), {"icon": "telefon", "right": _dur(CaseSession.NUMBER_REQUEST_HOURS)})
		for t in session.available_topics(ch.id):
			var done := session.is_topic_done(ch.id, t.id)
			var hours := float(t.get("hours", 0.0))
			add.call(t.title, func():
				if CaseSession.has_approach_choice(t) and not session.is_topic_done(ch.id, t.id):
					_approach_topic = t.id
					_refresh()
				else:
					_ask(t, CaseSession.Approach.GENTLE), {"icon": "onay" if done else "konus", "icon_color": Tema.YESIL if done else Tema.VURGU,
					"done": done, "right": _dur(hours) if hours > 0.0 else ""})
		if is_team and not session.is_busy(ch.id):
			for rec in session.available_records():
				var pv := session.preview(rec, ch)
				var note: String = "Uzmanlık alanı" if pv.expert else "Uzmanlığı değil, ayrıntı kaçabilir"
				if pv.scares_witness:
					note += ". Tanığı ürkütebilir"
				add.call("Görev ver: " + rec.title, func(): _enqueue(session.assign_task(rec.id, ch.id)),
						{"icon": "dosya", "icon_color": Tema.YESIL if pv.expert else Tema.SOLUK, "sub": note, "right": CaseSession.fmt_hours(pv.hours) + " sa"})

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var official: bool = ch.get("official", false)
	if not is_team and not official:
		var ev := _center_button("Kanıt göster", func(): _set_mode(Mode.PICK_STATEMENT), can_talk and not session.statements_of(ch.id).is_empty(), "kanit")
		ev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not ev.disabled:
			Tema.vurgula(ev)
		row.add_child(ev)
		var force := _center_button("Baskı", func():
			_force_confirm = true
			_approach_topic = ""
			_refresh(), can_talk, "uyari")
		row.add_child(force)
	if session.summon_arrived(ch.id) and not _talk_remote:
		var rel := _center_button("Serbest bırak", func():
			session.release(ch.id)
			toast(ch.name + " serbest bırakıldı.")
			_set_mode(Mode.EXPLORE)
			game.refresh_visibility(), true, "cikis")
		row.add_child(rel)
	var close := _center_button("Telefonu kapat" if _talk_remote else "Bitir", func(): _set_mode(Mode.EXPLORE))
	close.autowrap_mode = TextServer.AUTOWRAP_OFF
	close.custom_minimum_size.x = 96
	if row.get_child_count() == 0:
		close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if row.get_child_count() < 3:  # yer kalmadıysa üstteki çarpı yeter
		row.add_child(close)
	else:
		close.free()
	v.add_child(row)


func request_number(member_id: String, person_id: String) -> void:
	_enqueue(session.request_number(member_id, person_id, not _talk_remote))


func _ask(t: Dictionary, a: CaseSession.Approach) -> void:
	_approach_topic = ""
	_enqueue(session.ask_topic(_talk_id, t.id, a))


func ask(topic_id: String, a := CaseSession.Approach.GENTLE) -> void:
	_enqueue(session.ask_topic(_talk_id, topic_id, a))


func _draw_pick_statement() -> void:
	_draw_card_list("Hangi ifadeye itiraz ediyorsunuz?", session.statements_of(_talk_id), func(c):
		_picked_statement = c.id
		_set_mode(Mode.PICK_EVIDENCE), func(): _set_mode(Mode.TALK))


func _draw_pick_evidence() -> void:
	var cards := session.cards().filter(func(c): return c.id != _picked_statement)
	_draw_card_list("Hangi kartı göstereceksiniz?", cards, func(c):
		mode = Mode.TALK
		_enqueue(session.present_evidence(_talk_id, _picked_statement, c.id)), func(): _set_mode(Mode.PICK_STATEMENT))


func present(statement_id: String, evidence_id: String) -> void:
	mode = Mode.TALK
	_enqueue(session.present_evidence(_talk_id, statement_id, evidence_id))


# ---------- Telefon ----------

func _draw_phone() -> void:
	var v := _side_panel()
	_head(v, "Telefon", func(): _set_mode(Mode.EXPLORE))
	v.add_child(Tema.etiket("Ekibinize her an ulaşırsınız. Adı geçen birinin numarasını büroda %s verir; rehberdeki kişiyi arayınca yeri haritaya işlenir." % session.phone_officer().get("name", "teknik ekip"), 16, Tema.SOLUK))
	var list := _scroll_list(v)
	_section(list, "Ekip")
	for m in session.team():
		var busy := session.is_busy(m.id)
		var place := session.character_place(m.id)
		var where: String = game.city.place_name(place).split(" (")[0] if place != "" else CaseSession.s(m, "role").split(".")[0].split(" (")[0]
		list.add_child(_row(m.name, func(): _open_talk(m.id, true), {"face": portrait(m.id), "sub": where, "h": 72.0, "right_icon": "telsiz",
				"right": ("%s sa kaldı" % CaseSession.fmt_hours(session.busy_hours_left(m.id))) if busy else "müsait", "right_color": Tema.VURGU if busy else Tema.YESIL}))
	_section(list, "Rehber")
	var contacts := session.contacts()
	if contacts.is_empty():
		list.add_child(Tema.etiket("Rehberiniz boş. Birinin adını öğrenince numarasını büroda isteyin.", 17, Tema.SOLUK))
	for c in contacts:
		var located := session.is_located(c.id)
		var extra: String = game.city.place_name(session.character_place(c.id)) if located else "yeri bilinmiyor"
		if session.summon_arrived(c.id):
			extra = "büroda, sorgu odasında"
		elif session.is_summoned(c.id):
			extra = "büroya geliyor (%s)" % _dur(session.summon_hours_left(c.id))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(_row(c.name, func(): call_person(c.id), {"face": portrait(c.id), "h": 72.0, "right_icon": "telefon", "right_color": Tema.YESIL,
				"sub": CaseSession.s(session.phone_of(c.id), "number") + "  •  " + extra}))
		var sb := _center_button("Sorguya\nçağır", func(): summon(c.id), session.can_summon(c.id))
		sb.custom_minimum_size = Vector2(112, 72)
		sb.add_theme_font_size_override("font_size", 17)
		row.add_child(sb)
		list.add_child(row)
	var pending := session.number_requests()
	if not pending.is_empty():
		var names := PackedStringArray()
		for p in pending:
			names.append(p.name)
		list.add_child(Tema.etiket("Numarası istenebilecek: " + ", ".join(names) + " (büroda)", 17, Tema.SOLUK))


## Rehberdeki birini telefonla büroya, sorgu odasına çağırır.
func summon(id: String) -> void:
	mode = Mode.EXPLORE
	_enqueue(session.summon(id), false)
	game.refresh_visibility()
	_refresh()


## Rehberdeki birini arar; konumu haritada işaretlenir ve hedef olarak seçilir.
func call_person(id: String) -> void:
	mode = Mode.EXPLORE
	var r := session.call_person(id)
	_enqueue(r, false)
	var place := session.character_place(id)
	if place != "":
		game.set_target(place, session.get_character(id).name)
	game.refresh_visibility()
	_refresh()


# ---------- Harita ----------

func _open_map() -> void:
	_map_selected = ""
	_map_state = {}
	_set_mode(Mode.MAP)


func open_map() -> void:
	_open_map()


func _draw_map() -> void:
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = EDGE
	h.offset_right = -EDGE
	h.offset_top = TOP
	h.offset_bottom = -EDGE
	h.add_theme_constant_override("separation", 12)
	_content.add_child(h)
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", Tema.kutu(Tema.PANEL, 14, 5, 5, Tema.CIZGI, 10))
	h.add_child(frame)
	var mv := MapView.new()
	mv.game = game
	_map_state.selected = _map_selected
	mv.state = _map_state
	mv.place_tapped.connect(func(id):
		_map_selected = id
		_refresh())
	frame.add_child(mv)
	var zoom := VBoxContainer.new()
	zoom.add_theme_constant_override("separation", 8)
	zoom.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	zoom.position = Vector2(-66, -130)
	zoom.add_child(_icon_button("arti", func(): mv.zoom_by(1.35), 54))
	zoom.add_child(_icon_button("eksi", func(): mv.zoom_by(1.0 / 1.35), 54))
	mv.add_child(zoom)

	var p := PanelContainer.new()
	p.custom_minimum_size.x = minf(410.0, _root.size.x * 0.33)
	h.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	p.add_child(v)
	_head(v, "Kıyıkent", func(): _set_mode(Mode.EXPLORE))
	if _map_selected != "":
		var d: float = game.player.global_position.distance_to(game.city.place_entrance(_map_selected))
		v.add_child(Tema.etiket(game.city.place_name(_map_selected) + "  •  %d m" % int(d), 20, Tema.VURGU, true, "metin_kalin"))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var mark := _center_button("İşaretle", func(): mark_place(_map_selected), true, "hedef")
		mark.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(mark)
		var drive := _center_button("Arabayla", func(): drive_to(_map_selected), true, "araba")
		drive.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(Tema.vurgula(drive))
		v.add_child(row)
	else:
		v.add_child(Tema.etiket("Haritadan ya da listeden bir yer seçin. Haritayı parmağınızla kaydırıp yakınlaştırabilirsiniz.", 16, Tema.SOLUK))
	var list := _scroll_list(v)
	var people := []
	for c in session.contacts():
		if session.is_located(c.id):
			people.append(c)
	if not people.is_empty():
		_section(list, "Yeri bilinen kişiler")
		for c in people:
			var place := session.character_place(c.id)
			list.add_child(_map_row(c.name, place, {"face": portrait(c.id), "sub": game.city.place_name(place).split(" (")[0]}))
	_section(list, "Yerler")
	var ids: Array = game.city.places.keys()
	var here: Vector3 = game.player.global_position
	var far := {}
	for id in ids:
		far[id] = here.distance_to(game.city.place_entrance(id))
	ids.sort_custom(func(a, b): return far[a] < far[b])
	for id in ids:
		list.add_child(_map_row(game.city.place_name(id), id, {"icon": "konum", "icon_color": _place_color(id)}))
	v.add_child(_kalite_dugmesi())


func _place_color(id: String) -> Color:
	var c := Color(game.city.places[id].get("color", "#888888"))
	c.v = maxf(c.v, 0.78)
	return c


func _map_row(text: String, place_id: String, o: Dictionary) -> Control:
	var d: float = game.player.global_position.distance_to(game.city.place_entrance(place_id))
	o.right = "%d m" % int(d)
	o.chosen = place_id == _map_selected
	o.h = 52.0
	o.title_size = 18
	return _row(text, func():
		_map_selected = place_id
		var c: Vector3 = game.city.place_entrance(place_id)
		_map_state.center = Vector2(c.x, c.z)
		_refresh(), o)


func mark_place(place_id: String) -> void:
	game.set_target(place_id, game.city.place_name(place_id))
	_set_mode(Mode.EXPLORE)


## Haritadan "Arabayla git".
func drive_to(place_id: String) -> void:
	_set_mode(Mode.EXPLORE)
	game.drive_to(place_id)
	toast("Ekip aracıyla " + game.city.place_name(place_id) + " yolundasınız.")
	refresh_hud()


# ---------- Kart listeleri ----------

static func _kind_order(kind: String) -> int:
	match kind:
		CaseSession.KIND_DEDUCTION: return 0
		CaseSession.KIND_EVIDENCE: return 1
		CaseSession.KIND_RECORD: return 2
		CaseSession.KIND_STATEMENT: return 3
	return 4


## Kartlar, dosyadaki kâğıtlar gibi iki sütunda durur: üstte türü, altında başlığı ve açıklaması.
func _draw_card_list(title: String, cards: Array, on_pick: Callable, on_back: Callable, extra: Array = []) -> void:
	var sorted := cards.duplicate()
	sorted.sort_custom(func(a, b): return _kind_order(a.kind) < _kind_order(b.kind))
	var v := _wide_panel()
	_head(v, title, on_back, "geri" if on_pick.is_valid() else "kapat", extra)
	var list := _scroll_list(v)
	if sorted.is_empty():
		list.add_child(Tema.etiket("Burada henüz kart yok. Olay yerini inceleyip insanlarla konuştukça dosyanız dolar.", 19, Tema.SOLUK))
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	list.add_child(grid)
	for c in sorted:
		grid.add_child(_card(c, on_pick))


func _card(c: Dictionary, on_pick: Callable) -> Control:
	var look: Array = Tema.TURLER.get(c.kind, [Tema.SOLUK, "kayit"])
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := _button("", on_pick.bind(c) if on_pick.is_valid() else func(): pass)
	for k in [["normal", Tema.KAGIT], ["hover", Tema.KAGIT], ["pressed", Tema.VURGU_ACIK if on_pick.is_valid() else Tema.KAGIT]]:
		var sb := Tema.kutu(k[1], 8, 0, 0, Color(0, 0, 0, 0), 4)
		sb.border_color = look[0]
		sb.border_width_left = 7
		b.add_theme_stylebox_override(k[0], sb)
	if not on_pick.is_valid():
		b.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_child(b)
	var pad := MarginContainer.new()
	for k in [["margin_left", 22], ["margin_right", 16], ["margin_top", 12], ["margin_bottom", 14]]:
		pad.add_theme_constant_override(k[0], k[1])
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	pad.add_child(body)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 3)
	body.add_child(v)
	var photo := _card_photo(c)
	if photo:
		body.add_child(photo)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 7)
	h.add_child(Tema.simge_resmi(look[1], 19, look[0]))
	h.add_child(Tema.etiket(CaseSession.kind_display_name(c.kind), 16, look[0], false, "metin_kalin"))
	if session.is_coerced(c.id):
		h.add_child(Tema.rozet("zorla alındı", Color("#A8321F"), 14))
	if session.looks_suspicious(c.id):
		h.add_child(Tema.rozet("sezgi: şüpheli", Color("#8A5A00"), 14))
	v.add_child(h)
	v.add_child(Tema.etiket(c.title, 20, Color("#241C12"), true, "metin_kalin"))
	v.add_child(Tema.etiket(CaseSession.s(c, "description"), 17, Color("#4A4032")))
	_ignore_mouse(pad)
	m.add_child(pad)
	return m


# ---------- Yüzleşme ----------

func _start_confrontation() -> void:
	mode = Mode.CONFRONT
	_enqueue(session.start_confrontation())


## Karta iliştirilen fotoğraf: kişi kartında yüz, olay yerinde bulunan delilde delilin kendisi. Yoksa null.
func _card_photo(c: Dictionary) -> Control:
	var tex: Texture2D = null
	if c.kind == CaseSession.KIND_PERSON:
		tex = portrait(String(c.id).trim_prefix("kisi_"))
	elif c.kind == CaseSession.KIND_STATEMENT:
		tex = portrait(CaseSession.s(c, "ownerId"))
	elif game:
		for id in game._defs:
			var def: Dictionary = game._defs[id]
			if c.id in CaseSession.arr(def, "givesCards") and CaseSession.s(def, "model").begins_with("delil/"):
				tex = _portraits.delil(CaseSession.s(def, "model").get_slice("/", 1))
	if tex == null:
		return null
	var f := Tema.portre_cercevesi(tex, Vector2(74, 84))
	var sb := Tema.kutu(Color("#56687C"), 4, 4, 4, Color("#FBF7EC"), 3)
	sb.set_border_width_all(4)
	f.add_theme_stylebox_override("panel", sb)
	return f


func _draw_confront() -> void:
	if session.phase == CaseSession.Phase.NOT_STARTED:
		mode = Mode.EXPLORE  # üç yanlıştan sonra soruşturmaya dönüldü
		_refresh.call_deferred()
		return
	var conf: Dictionary = session.data.confrontation
	var left := int(conf.maxMistakes) - session.confrontation_mistakes
	var back := func():
		session.cancel_confrontation()
		_set_mode(Mode.EXPLORE)
	if session.phase == CaseSession.Phase.CHOOSE_SUSPECT:
		var v := _side_panel()
		_head(v, "Yüzleşme: Kim?", back)
		v.add_child(Tema.rozet("Kalan hata hakkı: %d" % left, Tema.KIRMIZI if left <= 1 else Tema.VURGU, 17))
		var list := _scroll_list(v)
		for s in session.suspects():
			list.add_child(_row(s.name, func(): _enqueue(session.accuse(s.id)), {"face": portrait(s.id), "sub": CaseSession.s(s, "role"), "h": 76.0, "right_icon": "ileri"}))
		return
	var step := session.current_step()
	var suspect := session.get_character(conf.suspectId)
	var chip := Tema.rozet("Kalan hata hakkı: %d" % left, Tema.KIRMIZI if left <= 1 else Tema.VURGU, 17)
	_draw_card_list("%s\n%s: \"%s\"" % [step.question, suspect.name, step.objection],
			session.cards(), func(c): _enqueue(session.present_in_confrontation(c.id)), back, [chip])


# ---------- Sonuç ----------

func _draw_ended() -> void:
	if not _dialogue.is_empty():
		return
	_clear_world_labels()
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.custom_minimum_size = Vector2(800, 0)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.add_theme_stylebox_override("panel", Tema.panel_kutusu(20, 40, 28))
	_content.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	var over := Tema.baslik(CaseSession.s(session.data, "title"), 21, Tema.VURGU)
	var title := Tema.etiket("VAKA ÇÖZÜLDÜ", 58, Tema.YAZI, false, "baslik_kalin")
	for l: Label in [over, title]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var stars := HBoxContainer.new()
	stars.alignment = BoxContainer.ALIGNMENT_CENTER
	stars.add_theme_constant_override("separation", 14)
	for i in 3:
		stars.add_child(Tema.simge_resmi("yildiz" if i < session.stars() else "yildiz_bos", 58, Tema.VURGU if i < session.stars() else Color(Tema.SOLUK, 0.5)))
	v.add_child(stars)
	var secrets := CaseSession.arr(session.data, "secretCards")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 8)
	for pair in [["Rozet puanı", str(session.badge)], ["Geçen süre", CaseSession.fmt_hours(session.hours) + " saat"],
			["Yürünen yol", "%d m" % int(session.walked_meters)], ["Araçla", "%d m" % int(session.driven_meters)],
			["Yanlış gösterilen kanıt", str(session.wrong_presentations)], ["Yüzleşmedeki hatalar", str(session.confrontation_mistakes_total)],
			["Fiziksel baskı", str(session.force_used)], ["Ekipten alınan ipucu", str(session.hints_used)],
			["Bulunan gizli ayrıntı", "%d / %d" % [session.secrets_found(), secrets.size()]], ["Bitiş", session.clock_text()]]:
		var k := Tema.etiket(pair[0], 18, Tema.SOLUK, false)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(k)
		grid.add_child(Tema.etiket(pair[1], 19, Tema.YAZI, false, "metin_kalin"))
	v.add_child(grid)
	v.add_child(Tema.vurgula(_center_button("Vakayı yeniden oyna", func(): game.restart())))


# ---------- Kapılar ve odalar ----------

## Kapıyı kullanır: fırına girer; büroya girerken hangi odaya gidileceğini sorar; içeride "Çık".
func use_door(door: Dictionary) -> void:
	if door.kind == "gir":
		var ids: Array[String] = game.city.room_ids_of(door.place)
		if ids.size() == 1:
			game.enter_room(ids[0])
		else:
			_rooms_place = door.place
			_set_mode(Mode.ROOMS)
	else:
		var ids: Array[String] = game.city.room_ids_of(door.place)
		if ids.size() <= 1:
			game.exit_room()
		else:
			_rooms_place = door.place
			_set_mode(Mode.ROOMS)


func enter_room(room_id: String) -> void:
	_set_mode(Mode.EXPLORE)
	if game.current_room != "":
		game.exit_room(room_id)
	else:
		game.enter_room(room_id)


func leave_building() -> void:
	_set_mode(Mode.EXPLORE)
	game.exit_room()


## Odaya girince/çıkınca: göstergeler ve etiketler yenilenir, odanın adı kısa süre görünür.
func on_room_changed() -> void:
	if game.current_room != "":
		toast(game.city.room_name(game.current_room))
	else:
		toast("Dışarı çıktınız.", 2.0)
	on_time_passed()
	refresh_hud()


func _draw_rooms() -> void:
	var v := _side_panel()
	var inside: bool = game.current_room != ""
	_head(v, game.city.place_name(_rooms_place).split(" (")[0], func(): _set_mode(Mode.EXPLORE))
	v.add_child(Tema.etiket("Hangi odaya gitmek istiyorsunuz?" if not inside else "Başka bir odaya geçin ya da binadan çıkın.", 17, Tema.SOLUK))
	var list := _scroll_list(v)
	for rid in game.city.room_ids_of(_rooms_place):
		if rid == game.current_room:
			continue
		var who := PackedStringArray()
		var first := ""
		for id in game._objects:
			var cid := CaseSession.s(game._defs[id], "characterId")
			if cid == "" or not game._objects[id].visible:
				continue
			if game.city.room_at(game._objects[id].global_position) == rid:
				who.append(String(session.get_character(cid).name).replace("Komiser ", ""))
				if first == "":
					first = cid
		var o := {"sub": ", ".join(who) if not who.is_empty() else "boş", "h": 76.0, "right_icon": "ileri"}
		if first != "":
			o.face = portrait(first)
		else:
			o.icon = "kapi"
		list.add_child(_row(game.city.room_name(rid), func(): enter_room(rid), o))
	if inside:
		v.add_child(Tema.vurgula(_center_button("Binadan çık", func(): leave_building(), true, "cikis")))


# ---------- Dosya: kartlar ve konuşmalar ----------

func _draw_dossier() -> void:
	_draw_card_list("Dosya", session.cards(), Callable(), func(): _set_mode(Mode.EXPLORE), _dossier_tabs(false))


## Dosya ekranının üstündeki sekmeler (Kartlar / Konuşmalar).
func _dossier_tabs(on_transcript: bool) -> Array:
	var out := []
	for spec in [["Kartlar  %d" % session.card_ids().size(), "kanit", false], ["Konuşmalar  %d" % session.transcript.size(), "konus", true]]:
		var b := _center_button(spec[0], func():
			_transcript_id = ""
			_set_mode(Mode.TRANSCRIPT if spec[2] else Mode.DOSSIER), true, spec[1])
		b.custom_minimum_size.y = 48
		b.add_theme_font_size_override("font_size", 18)
		b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		if spec[2] == on_transcript:
			Tema.vurgula(b)
		out.append(b)
	return out


## Bütün konuşmaların dökümü: önce kişiler, kişi seçilince ne sorulduğu ve ne cevap verdiği (saatiyle).
func _draw_transcript() -> void:
	var v := _wide_panel()
	var title := "Dosya" if _transcript_id == "" else String(session.get_character(_transcript_id).name)
	_head(v, title, func():
		if _transcript_id != "":
			_transcript_id = ""
			_refresh()
		else:
			_set_mode(Mode.EXPLORE), "geri" if _transcript_id != "" else "kapat", _dossier_tabs(true))
	var list := _scroll_list(v)
	if _transcript_id == "":
		var people := session.transcript_people()
		if people.is_empty():
			list.add_child(Tema.etiket("Henüz kimseyle konuşmadınız.", 19, Tema.SOLUK))
		for pid in people:
			var entries := session.transcript_of(pid)
			var ch := session.get_character(pid)
			var last: Dictionary = entries[entries.size() - 1]
			list.add_child(_row(ch.name, func():
				_transcript_id = pid
				_refresh(), {"face": portrait(pid), "h": 74.0, "right": "%d konuşma" % entries.size(), "right_icon": "ileri",
				"sub": "%s  •  son: %s, %s" % [CaseSession.s(ch, "role").split(".")[0], last.clock, last.title]}))
	else:
		for e in session.transcript_of(_transcript_id):
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			h.add_child(Tema.rozet(e.clock, Tema.SOLUK))
			h.add_child(Tema.etiket(e.title, 20, Tema.VURGU, false, "metin_kalin"))
			list.add_child(h)
			for l in e.lines:
				list.add_child(_speech(l.speaker, l.text))


## Dökümde tek söz: başkomiserinki sağda, karşıdakinin sözü solda durur.
func _speech(speaker: String, text: String) -> Control:
	var mine: bool = speaker == CaseSession.PLAYER_SPEAKER
	var h := HBoxContainer.new()
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.size_flags_stretch_ratio = 0.35
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.kutu(Color(Tema.VURGU, 0.14) if mine else Tema.YUZEY, 12, 16, 9))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.add_child(Tema.etiket(speaker, 15, Tema.VURGU if mine else Tema.SOLUK, false, "metin_kalin"))
	v.add_child(Tema.etiket(text, 18))
	p.add_child(v)
	if mine:
		h.add_child(gap)
		h.add_child(p)
	else:
		h.add_child(p)
		h.add_child(gap)
	_ignore_mouse(h)
	return h
