## Dokunmatik arayüz (Godot Control düğümleri, kodla kurulur): şehirde dolaşma göstergeleri (joystick,
## mini harita, eylem düğmeleri), harita, telefon, konuşma, dosya ve yüzleşme ekranları.
## Yerleşim 1280x720 referansına göre; ekran oranı genişse yana uzar.
extends CanvasLayer

const CaseSession := preload("res://scripts/core/case_session.gd")
const Traits := preload("res://scripts/core/traits.gd")
const ActionResult := preload("res://scripts/core/action_result.gd")
const MapView := preload("res://scripts/game/map_view.gd")
const Pedal := preload("res://scripts/game/pedal.gd")
const SteeringWheel := preload("res://scripts/game/steering_wheel.gd")
const SETTINGS_PATH := "user://ayarlar.cfg"

enum Mode { TRAIT_SELECT, BRIEFING, EXPLORE, TALK, PICK_STATEMENT, PICK_EVIDENCE, DOSSIER, TRANSCRIPT, PHONE, MAP, ROOMS, CONFRONT, ENDED }

const C_PAPER := Color(0.85, 0.79, 0.66)
const C_PAPER_HOVER := Color(0.95, 0.89, 0.74)
const C_PAPER_DONE := Color(0.58, 0.55, 0.49)
const C_INK := Color(0.15, 0.12, 0.10)
const C_PANEL := Color(0.08, 0.09, 0.13, 0.93)
const C_TEXT := Color(0.95, 0.94, 0.90)
const C_DIM := Color(0.78, 0.78, 0.75)
const C_ACCENT := Color(0.95, 0.75, 0.40)
const C_BLUE := Color(0.20, 0.45, 0.80)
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
const MINIMAP_SIZE := 300.0

var _root: Control
var _labels_layer: Control
var _hud: Control
var _content: Control
var _top_bar: PanelContainer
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
var _place_label: Label
var _toast: Label
var _toast_time := 0.0
var _blocker: Control
var _dialogue_panel: PanelContainer
var _dlg_speaker: Label
var _dlg_text: Label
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
var _last_near := ""


func _ready() -> void:
	layer = 1
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _make_theme()
	add_child(_root)

	_labels_layer = _full_rect_ignore()
	_root.add_child(_labels_layer)
	_hud = _full_rect_ignore()
	_root.add_child(_hud)
	_build_hud()
	_content = _full_rect_ignore()
	_root.add_child(_content)

	_top_bar = PanelContainer.new()
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.custom_minimum_size.y = 64
	var tb := HBoxContainer.new()
	tb.add_theme_constant_override("separation", 18)
	_top_bar.add_child(tb)
	_top_info = HBoxContainer.new()
	_top_info.add_theme_constant_override("separation", 22)
	_top_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb.add_child(_top_info)
	_top_buttons = HBoxContainer.new()
	_top_buttons.add_theme_constant_override("separation", 8)
	tb.add_child(_top_buttons)
	_root.add_child(_top_bar)

	_toast = _label("", 22, C_TEXT, false)
	_toast.add_theme_stylebox_override("normal", _flat(Color(0.05, 0.06, 0.09, 0.85), 8, 18, 8))
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.position.y = 140
	_toast.visible = false
	_root.add_child(_toast)

	# Diyalog açıkken ekranın herhangi bir yerine dokunmak ilerletir; arkadaki düğmeler kapalıdır.
	_blocker = Control.new()
	_blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	_blocker.gui_input.connect(_on_blocker_input)
	_root.add_child(_blocker)

	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dialogue_panel.offset_top = -200
	_dialogue_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_panel.add_theme_stylebox_override("panel", _flat(Color(0.05, 0.06, 0.09, 0.94), 0, 40, 18))
	var dv := VBoxContainer.new()
	dv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dlg_speaker = _label("", 24, C_ACCENT)
	_dlg_text = _label("", 24, C_TEXT)
	_dlg_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var more := _label("Devam  ›", 19, C_DIM)
	more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dv.add_child(_dlg_speaker)
	dv.add_child(_dlg_text)
	dv.add_child(more)
	_dialogue_panel.add_child(dv)
	_root.add_child(_dialogue_panel)


func init(g) -> void:
	game = g
	_minimap.game = g
	session = null
	mode = Mode.TRAIT_SELECT
	_dialogue.clear()
	_chosen_traits.clear()
	_clear_world_labels()
	_refresh()


# ---------- Tema ve küçük yardımcılar ----------

func _flat(c: Color, radius := 6, mx := 14, my := 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = mx
	sb.content_margin_right = mx
	sb.content_margin_top = my
	sb.content_margin_bottom = my
	return sb


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 22
	t.set_stylebox("normal", "Button", _flat(C_PAPER))
	t.set_stylebox("hover", "Button", _flat(C_PAPER_HOVER))
	t.set_stylebox("pressed", "Button", _flat(C_PAPER_HOVER.lightened(0.1)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", _flat(Color(C_PAPER_DONE, 0.45)))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(k, "Button", C_INK)
	t.set_color("font_disabled_color", "Button", Color(C_INK, 0.55))
	t.set_stylebox("panel", "PanelContainer", _flat(C_PANEL, 0, 16, 12))
	t.set_color("font_color", "Label", C_TEXT)
	t.set_stylebox("background", "ProgressBar", _flat(Color(1, 1, 1, 0.15), 4, 0, 0))
	t.set_constant("scrollbar_h_separation", "ScrollContainer", 8)
	return t


func _full_rect_ignore() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _label(text: String, size := 22, color := C_TEXT, wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String, on_press: Callable, done := false, enabled := true) -> Button:
	var b := Button.new()
	b.text = text
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not enabled
	if done:
		b.add_theme_stylebox_override("normal", _flat(C_PAPER_DONE))
	b.pressed.connect(func():
		# liste parmakla kaydırıldıysa parmağın kalktığı düğme basılmış sayılmaz
		if _drag_active or Time.get_ticks_msec() < _suppress_press_until:
			return
		if _dialogue.is_empty():
			on_press.call())
	return b


func _center_button(text: String, on_press: Callable, enabled := true) -> Button:
	var b := _button(text, on_press, false, enabled)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size.y = 52
	return b


## Sağdaki yan panel (konuşma, telefon, şüpheli seçimi).
func _side_panel() -> VBoxContainer:
	var p := PanelContainer.new()
	p.anchor_left = 1.0
	p.anchor_right = 1.0
	p.anchor_bottom = 1.0
	var w := minf(600.0, _root.size.x * 0.46)
	p.offset_left = -w - 12
	p.offset_right = -12
	p.offset_top = 76
	p.offset_bottom = -12
	_content.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	return v


## Geniş orta panel (dosya, kart seçimi).
func _wide_panel() -> VBoxContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.offset_left = 40
	p.offset_right = -40
	p.offset_top = 76
	p.offset_bottom = -12
	_content.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	return v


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


func _bar(label: String, value: float, color: Color) -> Control:
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 1.0
	pb.value = clampf(value, 0.0, 1.0)
	pb.show_percentage = false
	pb.custom_minimum_size.y = 28
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.add_theme_stylebox_override("fill", _flat(color, 4, 0, 0))
	var l := _label(label, 17, Color.WHITE, false)
	l.position = Vector2(8, 2)
	pb.add_child(l)
	return pb


## Kısa süreler dakikayla: 0,25 -> "15 dk", 2,5 -> "2,5 sa".
static func _dur(h: float) -> String:
	if h < 1.0:
		return "%d dk" % int(roundf(h * 60.0))
	return CaseSession.fmt_hours(h) + " sa"


func toast(text: String, seconds := 3.0) -> void:
	_toast.text = text
	_toast.visible = true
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
		_joy_base.draw_circle(Vector2(JOY_RADIUS, JOY_RADIUS), JOY_RADIUS, Color(0, 0, 0, 0.28))
		_joy_base.draw_arc(Vector2(JOY_RADIUS, JOY_RADIUS), JOY_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.55), 3.0))
	_hud.add_child(_joy_base)
	_joy_knob = Control.new()
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_knob.size = Vector2(80, 80)
	_joy_knob.draw.connect(func():
		_joy_knob.draw_circle(Vector2(40, 40), 38, Color(1, 1, 1, 0.75))
		_joy_knob.draw_circle(Vector2(40, 40), 30, Color(0.85, 0.79, 0.66, 0.9)))
	_joy_base.add_child(_joy_knob)
	set_joystick_knob(Vector2.ZERO)

	# mini harita
	_minimap = MapView.new()
	_minimap.mini = true
	_minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_minimap.size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	_minimap.position = Vector2(-MINIMAP_SIZE - 12, 76)
	_minimap.place_tapped.connect(func(_id): _open_map())
	_hud.add_child(_minimap)

	# yakınlaştırma
	_zoom_box = VBoxContainer.new()
	_zoom_box.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_zoom_box.position = Vector2(16, -70)
	_zoom_box.add_theme_constant_override("separation", 10)
	for pair in [["+", -2.5], ["−", 2.5]]:
		var b := _button(pair[0], func(): game.cam.zoom_by(pair[1]))
		b.custom_minimum_size = Vector2(60, 60)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override("font_size", 30)
		_zoom_box.add_child(b)
	_hud.add_child(_zoom_box)

	# araba kontrolleri: solda direksiyon simidi ya da sol/sağ tuşları, sağda fren ve gaz pedalı
	# (basılı tutulur, aynı anda birkaçı)
	_load_settings()
	_pads_root = Control.new()
	_pads_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pads_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_pads_root)
	for spec in [["sol", "‹  SOL", Vector2(30, -170), Vector2(130, 140)],
			["sag", "SAĞ  ›", Vector2(176, -170), Vector2(130, 140)]]:
		var pnl := PanelContainer.new()
		pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_anchor_bottom_left(pnl, spec[2], spec[3])
		var l := _label(spec[1], 26, Color.WHITE, false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pnl.add_child(l)
		_pads_root.add_child(pnl)
		_pads[spec[0]] = pnl
	_wheel = SteeringWheel.new()
	_anchor_bottom_left(_wheel, Vector2(26, -262), Vector2(240, 240))
	_pads_root.add_child(_wheel)
	for spec in [["fren", "FREN", "durunca geri", Color(0.72, 0.18, 0.16), Vector2(-300, -196), Vector2(120, 176)],
			["gaz", "GAZ", "", Color(0.13, 0.58, 0.28), Vector2(-160, -230), Vector2(128, 210)]]:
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
	_steer_toggle.add_theme_font_size_override("font_size", 17)
	_anchor_bottom_left(_steer_toggle, Vector2(326, -68), Vector2(230, 44))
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
	_target_panel.add_theme_stylebox_override("panel", _flat(Color(0.05, 0.06, 0.09, 0.8), 8, 14, 6))
	_target_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_target_panel.position.y = 76
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 12)
	_target_label = _label("", 20, C_ACCENT, false)
	_target_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(_target_label)
	var clear := _button("Kaldır", func():
		game.set_target("", "")
		refresh_hud())
	clear.custom_minimum_size = Vector2(90, 40)
	clear.alignment = HORIZONTAL_ALIGNMENT_CENTER
	th.add_child(clear)
	_target_panel.add_child(th)
	_hud.add_child(_target_panel)

	_place_label = _label("", 20, C_TEXT, false)
	_place_label.add_theme_stylebox_override("normal", _flat(Color(0.05, 0.06, 0.09, 0.7), 6, 12, 4))
	_place_label.position = Vector2(16, 76)
	_hud.add_child(_place_label)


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
		var base := Color(0, 0, 0, 0.45)
		var c := base.lightened(0.35) if on.has(k) else base
		(_pads[k] as PanelContainer).add_theme_stylebox_override("panel", _flat(c, 18, 8, 8))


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
	_minimap.visible = game.current_room == ""
	for c in _actions.get_children():
		c.queue_free()
	if not exploring:
		return
	var add := func(text: String, cb: Callable, strong := false):
		var b := _center_button(text, cb)
		b.custom_minimum_size = Vector2(250, 62)
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		if strong:
			b.add_theme_stylebox_override("normal", _flat(C_ACCENT))
		_actions.add_child(b)
	if game.in_car:
		if game.car.is_auto():
			add.call("Atla  ›  (hemen var)", func(): game.skip_drive(), true)
		add.call("Arabadan in", func(): game.exit_car())
	else:
		var near: Dictionary = game.nearest_interactable()
		if near.has("door"):
			var door: Dictionary = near.door
			if door.kind == "gir":
				add.call("Gir: " + door.label, func(): use_door(door), true)
			else:
				add.call("Çık", func(): use_door(door), true)
		elif not near.is_empty():
			var cid := CaseSession.s(near, "characterId")
			var text: String = ("Konuş: " + session.get_character(cid).name) if cid != "" else ("İncele: " + CaseSession.s(near, "label"))
			add.call(text, func(): on_scene_object_tapped(near), true)
		if game.can_enter_car():
			add.call("Arabaya bin", func(): game.enter_car())
	_actions.reset_size()
	var lift := 250.0 if _pads_root.visible else 0.0
	_actions.position = Vector2(_root.size.x - _actions.size.x - 24, _root.size.y - _actions.size.y - 24 - lift)
	_update_target_panel()


func _update_target_panel() -> void:
	var has: bool = not game.target.is_empty() and game.player != null
	_target_panel.visible = has and mode == Mode.EXPLORE
	if has:
		var d: float = game.player.global_position.distance_to(game.target.position)
		_target_label.text = "Hedef: %s  •  %d m" % [game.target.label, int(d)]
		_target_panel.reset_size()
		_target_panel.position.x = (_root.size.x - _target_panel.size.x) / 2.0
	var place := ""
	var text := ""
	if game.player:
		if game.current_room != "":
			var r: Dictionary = game.city.rooms[game.current_room]
			text = "Konum: " + game.city.place_name(r.def.place).split(" (")[0] + "  •  " + String(r.def.name)
		else:
			place = game.city.place_at(game.player.global_position)
			if place != "":
				text = "Konum: " + game.city.place_name(place)
	_place_label.visible = text != "" and mode == Mode.EXPLORE
	if text != "":
		_place_label.text = text
		_place_label.reset_size()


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
	_top_bar.visible = in_case
	_labels_layer.visible = in_case and mode in [Mode.EXPLORE, Mode.TALK]
	_blocker.visible = not _dialogue.is_empty()
	_dialogue_panel.visible = not _dialogue.is_empty()
	if not _dialogue.is_empty():
		_dlg_speaker.text = _dialogue[0].speaker
		_dlg_text.text = _dialogue[0].text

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
	if m != Mode.TALK:
		_approach_topic = ""
		_force_confirm = false
	_refresh()


func _process(delta: float) -> void:
	_update_world_labels()
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast.modulate.a = clampf(_toast_time, 0.0, 1.0)
		if _toast_time <= 0.0:
			_toast.visible = false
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

func _draw_trait_select() -> void:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	var margin := maxf(40.0, (_root.size.x - 1000.0) / 2.0)
	p.offset_left = margin
	p.offset_right = -margin
	p.offset_top = 24
	p.offset_bottom = -24
	_content.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(_label("Başkomiser dosyanız", 30, C_TEXT, false))
	v.add_child(_label("Kıyıkent cinayet bürosunun başına atandınız. Sizi siz yapan %d özelliği seçin. Seçiminiz sorgularda, olay yerinde ve ekibinizle çalışırken fark yaratır." % Traits.PLAYER_TRAIT_COUNT, 19, C_DIM))
	v.add_child(_label(build_label(), 14, C_DIM, false))
	var list := _scroll_list(v)
	for t in Traits.PLAYER_TRAITS:
		var on: bool = t.id in _chosen_traits
		var b := _button(("☑  " if on else "☐  ") + t.name + "\n" + t.description, func(): toggle_trait(t.id), not on)
		b.custom_minimum_size.y = 76
		list.add_child(b)
	var ready := _chosen_traits.size() == Traits.PLAYER_TRAIT_COUNT
	v.add_child(_center_button("Göreve başla  (%d/%d)" % [_chosen_traits.size(), Traits.PLAYER_TRAIT_COUNT], begin_case, ready))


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
	_dialogue.append({"speaker": d.title, "text": CaseSession.s(d, "subtitle")})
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
	_top_info.add_child(_label("Bölüm 1", 24, C_TEXT, false))
	_clock_label = _label(session.clock_text(), 22, C_TEXT, false)
	_top_info.add_child(_clock_label)
	var b := session.badge
	var badge_color := Color(0.95, 0.85, 0.45) if b >= 80 else (Color(0.95, 0.6, 0.3) if b >= 50 else Color(0.95, 0.35, 0.3))
	_top_info.add_child(_label("Rozet: %d" % b, 22, badge_color, false))
	for c in _top_info.get_children():
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	if mode == Mode.BRIEFING or mode == Mode.ENDED:
		return
	var add := func(text: String, cb: Callable, enabled := true):
		var btn := _center_button(text, cb, enabled)
		btn.autowrap_mode = TextServer.AUTOWRAP_OFF
		btn.custom_minimum_size = Vector2(0, 46)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_top_buttons.add_child(btn)
	add.call("Harita", _open_map)
	add.call("Telefon", func(): _set_mode(Mode.PHONE))
	add.call("Dosya (%d)" % session.card_ids().size(), func(): _set_mode(Mode.DOSSIER))
	add.call("Yüzleş", _start_confrontation, session.can_start_confrontation())
	add.call("Ekibi bekle" if session.has_pending_tasks() else "Mola", func(): _enqueue(session.wait_for_next_task()))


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
		var l := Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", 19)
		l.add_theme_stylebox_override("normal", _flat(Color(0, 0, 0, 0.6), 4, 8, 3))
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
		if not n.visible or cam.is_position_behind(world) or world.distance_to(pp) > range_m or (mode == Mode.TALK and CaseSession.s(def, "characterId") != _talk_id):
			l.visible = false
			continue
		l.visible = true
		var text: String
		var dim := false
		var cid := CaseSession.s(def, "characterId")
		if cid != "":
			var ch := session.get_character(cid)
			text = String(ch.name).replace("Komiser ", "").split(" ")[0]
		else:
			var done := session.is_inspected(def.id)
			# Gözlem: incelenmemiş ayrıntının adı da görünür; yoksa yalnızca "?" işareti.
			text = def.label if done else ("? " + def.label if session.shows_evidence_markers() else "?")
			dim = done
		l.text = text
		l.add_theme_color_override("font_color", Color(1, 1, 1, 0.55) if dim else Color.WHITE)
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
		_dialogue.append({"speaker": "Dosyaya eklendi", "text": CaseSession.kind_display_name(c.kind) + ": " + c.title
				+ ("  (zorla alındı, delil sayılmaz)" if session.is_coerced(c.id) else "")})


func _advance_dialogue() -> void:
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
	# Masaüstünde denerken boşluk / Enter diyaloğu ilerletir, Esc paneli kapatır.
	if event.is_pressed() and not event.is_echo():
		if not _dialogue.is_empty() and (event.is_action("ui_accept")):
			_advance_dialogue()
		elif event.is_action("ui_cancel"):
			_go_back()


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
	v.add_child(_label(ch.name + ("   (telefonda)" if _talk_remote else ""), 28, C_TEXT, false))
	v.add_child(_label(CaseSession.s(ch, "role"), 19, C_DIM))
	var trait_text := "Kişilik: " + Traits.display_names(CaseSession.arr(ch, "traits"))
	if is_team:
		trait_text += "   Uzmanlık: " + Traits.display_names(CaseSession.arr(ch, "skills"))
	v.add_child(_label(trait_text, 19, C_DIM))
	if is_team and session.is_busy(ch.id):
		v.add_child(_label("Görevde: %s (%s sa kaldı)" % [session.busy_task_title(ch.id), CaseSession.fmt_hours(session.busy_hours_left(ch.id))], 19, C_ACCENT))

	if not is_team and not ch.get("official", false):
		var st := session.get_state(ch.id)
		var bars := HBoxContainer.new()
		bars.add_theme_constant_override("separation", 16)
		bars.add_child(_bar("Güven", st.trust / 10.0, Color(0.4, 0.75, 0.5)))
		bars.add_child(_bar("Gerginlik", st.tension / float(maxi(1, int(ch.get("tensionLimit", 1)))), Color(0.85, 0.4, 0.35)))
		v.add_child(bars)

	var can_talk := session.can_talk(ch.id)
	var list := _scroll_list(v)
	var add := func(text: String, cb: Callable, done := false):
		var b := _button(text, cb, done, can_talk)
		b.custom_minimum_size.y = 62
		list.add_child(b)

	if _force_confirm:
		add.call("Evet, fiziksel baskı uygula (rozet -%d, savcılığa şikâyet riski)" % CaseSession.FORCE_PENALTY, func():
			_force_confirm = false
			_enqueue(session.use_force(_talk_id)))
		add.call("‹ Vazgeç", func():
			_force_confirm = false
			_refresh())
	elif _approach_topic != "":
		var topic: Dictionary = {}
		for t in CaseSession.arr(ch, "topics"):
			if t.id == _approach_topic:
				topic = t
		add.call("Anlayışlı: \"" + topic.title + "\"", func(): _ask(topic, CaseSession.Approach.GENTLE))
		add.call("Sert: \"" + topic.title + "\"", func(): _ask(topic, CaseSession.Approach.HARSH))
		add.call("‹ Vazgeç", func():
			_approach_topic = ""
			_refresh())
	else:
		# numara isteme: yüz yüzeyken her komisere sorulabilir (teknik takipçi verir); telefonda yalnızca ona
		if is_team:
			var officer := session.phone_officer()
			for who in session.number_requests():
				if _talk_remote and officer.get("id", "") != ch.id:
					continue
				add.call("Numara iste: " + who.name + "  (" + _dur(CaseSession.NUMBER_REQUEST_HOURS) + ")",
						func(): request_number(ch.id, who.id))
		for t in session.available_topics(ch.id):
			var done := session.is_topic_done(ch.id, t.id)
			var hours := float(t.get("hours", 0.0))
			var cost := ("  (" + _dur(hours) + ")") if hours > 0.0 else ""
			add.call(t.title + cost, func():
				if CaseSession.has_approach_choice(t) and not session.is_topic_done(ch.id, t.id):
					_approach_topic = t.id
					_refresh()
				else:
					_ask(t, CaseSession.Approach.GENTLE), done)
		if is_team and not session.is_busy(ch.id):
			for rec in session.available_records():
				var pv := session.preview(rec, ch)
				var note: String = CaseSession.fmt_hours(pv.hours) + " sa, " + ("uzmanlık alanı" if pv.expert else "uzmanlığı değil, ayrıntı kaçabilir")
				if pv.scares_witness:
					note += ", tanığı ürkütebilir"
				add.call("Görev ver: " + rec.title + "\n(" + note + ")", func(): _enqueue(session.assign_task(rec.id, ch.id)))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var official: bool = ch.get("official", false)
	if not is_team and not official:
		var ev := _center_button("Kanıt göster", func(): _set_mode(Mode.PICK_STATEMENT), can_talk and not session.statements_of(ch.id).is_empty())
		ev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(ev)
		var force := _center_button("Baskı", func():
			_force_confirm = true
			_approach_topic = ""
			_refresh(), can_talk)
		force.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(force)
	if session.summon_arrived(ch.id) and not _talk_remote:
		var rel := _center_button("Serbest bırak", func():
			session.release(ch.id)
			toast(ch.name + " serbest bırakıldı.")
			_set_mode(Mode.EXPLORE)
			game.refresh_visibility())
		rel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(rel)
	var close := _center_button("Telefonu kapat" if _talk_remote else "Kapat", func(): _set_mode(Mode.EXPLORE))
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(close)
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
	v.add_child(_label("Telefon", 28, C_TEXT, false))
	v.add_child(_label("Ekibinize her an telsizden ulaşırsınız. Konuşmada adı geçen birinin numarasını büroda %s verir; numarası rehbere eklenen kişiyi arayınca yeri haritaya işlenir." % session.phone_officer().get("name", "teknik ekip"), 18, C_DIM))
	var list := _scroll_list(v)
	list.add_child(_label("Ekip (telsiz)", 21, C_ACCENT, false))
	for m in session.team():
		var status := ("görevde, %s sa kaldı" % CaseSession.fmt_hours(session.busy_hours_left(m.id))) if session.is_busy(m.id) else "müsait"
		var place := session.character_place(m.id)
		var where: String = (" • " + game.city.place_name(place)) if place != "" else ""
		var b := _button("☎  " + m.name + "\n" + CaseSession.s(m, "role").split(".")[0] + "  •  " + status + where, func(): _open_talk(m.id, true))
		b.custom_minimum_size.y = 70
		list.add_child(b)
	list.add_child(_label("Rehber", 21, C_ACCENT, false))
	var contacts := session.contacts()
	if contacts.is_empty():
		list.add_child(_label("Rehberiniz boş. Birinin adını öğrenince numarasını büroda isteyin.", 18, C_DIM))
	for c in contacts:
		var located := session.is_located(c.id)
		var extra: String = ("  •  " + game.city.place_name(session.character_place(c.id))) if located else "  •  yeri bilinmiyor"
		if session.summon_arrived(c.id):
			extra = "  •  büroda, sorgu odasında"
		elif session.is_summoned(c.id):
			extra = "  •  büroya geliyor (%s)" % _dur(session.summon_hours_left(c.id))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var b := _button("📞  " + c.name + "   " + CaseSession.s(session.phone_of(c.id), "number") + "\n" + CaseSession.s(c, "role").split(".")[0] + extra, func(): call_person(c.id))
		b.custom_minimum_size.y = 70
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
		var sb := _center_button("Sorguya\nçağır", func(): summon(c.id), session.can_summon(c.id))
		sb.custom_minimum_size = Vector2(120, 70)
		row.add_child(sb)
		list.add_child(row)
	var pending := session.number_requests()
	if not pending.is_empty():
		var names := PackedStringArray()
		for p in pending:
			names.append(p.name)
		list.add_child(_label("Numarası istenebilecek: " + ", ".join(names) + " (büroda)", 18, C_DIM))
	v.add_child(_center_button("Kapat", func(): _set_mode(Mode.EXPLORE)))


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
	_set_mode(Mode.MAP)


func open_map() -> void:
	_open_map()


func _draw_map() -> void:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.offset_left = 12
	p.offset_right = -12
	p.offset_top = 76
	p.offset_bottom = -12
	_content.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	var mv := MapView.new()
	mv.game = game
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mv.size_flags_stretch_ratio = 1.4
	mv.place_tapped.connect(func(id):
		_map_selected = id
		_refresh())
	h.add_child(mv)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	h.add_child(v)
	v.add_child(_label("Kıyıkent haritası", 26, C_TEXT, false))
	v.add_child(_label("Bir yer seçin: işaretleyip yürüyebilir ya da ekip aracıyla gidebilirsiniz. Kırmızı iğneler telefonla yeri öğrenilen kişiler.", 17, C_DIM))
	if _map_selected != "":
		var sel := _label("Seçili: " + game.city.place_name(_map_selected), 21, C_ACCENT)
		v.add_child(sel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var mark := _center_button("İşaretle", func(): mark_place(_map_selected))
		mark.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(mark)
		var drive := _center_button("Arabayla git", func(): drive_to(_map_selected))
		drive.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		drive.add_theme_stylebox_override("normal", _flat(C_ACCENT))
		row.add_child(drive)
		v.add_child(row)
	var list := _scroll_list(v)
	var people := []
	for c in session.contacts():
		if session.is_located(c.id):
			people.append(c)
	if not people.is_empty():
		list.add_child(_label("Yeri bilinen kişiler", 19, C_ACCENT, false))
		for c in people:
			var place := session.character_place(c.id)
			list.add_child(_map_row("📍 " + c.name + " — " + game.city.place_name(place), place))
	list.add_child(_label("Yerler", 19, C_ACCENT, false))
	for id in game.city.places:
		list.add_child(_map_row(game.city.place_name(id), id))
	v.add_child(_center_button("Kapat", func(): _set_mode(Mode.EXPLORE)))


func _map_row(text: String, place_id: String) -> Button:
	var d: float = game.player.global_position.distance_to(game.city.place_entrance(place_id))
	var b := _button(text + "   (%d m)" % int(d), func():
		_map_selected = place_id
		_refresh(), place_id == _map_selected)
	b.custom_minimum_size.y = 50
	return b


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


func _draw_card_list(title: String, cards: Array, on_pick: Callable, on_back: Callable) -> void:
	var sorted := cards.duplicate()
	sorted.sort_custom(func(a, b): return _kind_order(a.kind) < _kind_order(b.kind))
	var v := _wide_panel()
	var head := HBoxContainer.new()
	var tl := _label(title, 26)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tl)
	var back := _center_button("‹ Geri", on_back)
	back.custom_minimum_size.x = 160
	back.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(back)
	v.add_child(head)
	var list := _scroll_list(v)
	if sorted.is_empty():
		list.add_child(_label("Burada henüz kart yok."))
	for c in sorted:
		var tags := ""
		if session.is_coerced(c.id):
			tags += "   (zorla alındı)"
		if session.looks_suspicious(c.id):
			tags += "   [sezgi: şüpheli]"
		var text: String = "[" + CaseSession.kind_display_name(c.kind) + "]  " + c.title + tags + "\n" + CaseSession.s(c, "description")
		if on_pick.is_valid():
			list.add_child(_button(text, on_pick.bind(c)))
		else:
			var b := _button(text, func(): pass, true)
			b.mouse_filter = Control.MOUSE_FILTER_PASS
			list.add_child(b)


# ---------- Yüzleşme ----------

func _start_confrontation() -> void:
	mode = Mode.CONFRONT
	_enqueue(session.start_confrontation())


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
		v.add_child(_label("Yüzleşme: Kim?", 28, C_TEXT, false))
		v.add_child(_label("Kalan hata hakkı: %d" % left, 19, C_DIM))
		var list := _scroll_list(v)
		for s in session.suspects():
			var b := _button(s.name + "  –  " + CaseSession.s(s, "role"), func(): _enqueue(session.accuse(s.id)))
			b.custom_minimum_size.y = 60
			list.add_child(b)
		v.add_child(_center_button("Geri çekil", back))
		return
	var step := session.current_step()
	var suspect := session.get_character(conf.suspectId)
	_draw_card_list("Yüzleşme: %s   (kalan hata hakkı: %d)\n%s: \"%s\"" % [step.question, left, suspect.name, step.objection],
			session.cards(), func(c): _enqueue(session.present_in_confrontation(c.id)), back)


# ---------- Sonuç ----------

func _draw_ended() -> void:
	if not _dialogue.is_empty():
		return
	_clear_world_labels()
	var p := PanelContainer.new()
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 0.5
	p.anchor_bottom = 0.5
	p.offset_left = -380
	p.offset_right = 380
	p.offset_top = -270
	p.offset_bottom = 290
	_content.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(_label("Vaka çözüldü", 30, C_TEXT, false))
	v.add_child(_label("Değerlendirme: %d / 3 yıldız    Rozet puanı: %d" % [session.stars(), session.badge], 24, C_ACCENT))
	var secrets := CaseSession.arr(session.data, "secretCards")
	var body := _label("Geçen süre: %s saat (%s)\nYürünen yol: %d m, araçla: %d m\nYanlış gösterilen kanıt: %d\nYüzleşmedeki hatalar: %d\nFiziksel baskı: %d\nEkipten alınan ipucu: %d\nBulunan gizli ayrıntı: %d / %d" % [
		CaseSession.fmt_hours(session.hours), session.clock_text(), int(session.walked_meters), int(session.driven_meters),
		session.wrong_presentations, session.confrontation_mistakes_total,
		session.force_used, session.hints_used, session.secrets_found(), secrets.size()])
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	v.add_child(_center_button("Vakayı yeniden oyna", func(): game.restart()))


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
	v.add_child(_label(game.city.place_name(_rooms_place).split(" (")[0], 28, C_TEXT, false))
	v.add_child(_label("Hangi odaya gitmek istiyorsunuz?" if not inside else "Başka bir odaya geçin ya da binadan çıkın.", 19, C_DIM))
	var list := _scroll_list(v)
	for rid in game.city.room_ids_of(_rooms_place):
		if rid == game.current_room:
			continue
		var who := PackedStringArray()
		for id in game._objects:
			var cid := CaseSession.s(game._defs[id], "characterId")
			if cid == "" or not game._objects[id].visible:
				continue
			if game.city.room_at(game._objects[id].global_position) == rid:
				who.append(String(session.get_character(cid).name).replace("Komiser ", "").replace("Savcı ", "Savcı "))
		var extra := ("\n" + ", ".join(who)) if not who.is_empty() else "\n(boş)"
		var b := _button(game.city.room_name(rid) + extra, func(): enter_room(rid))
		b.custom_minimum_size.y = 70
		list.add_child(b)
	if inside:
		var out := _center_button("Binadan çık", func(): leave_building())
		out.add_theme_stylebox_override("normal", _flat(C_ACCENT))
		v.add_child(out)
	v.add_child(_center_button("Vazgeç", func(): _set_mode(Mode.EXPLORE)))


# ---------- Dosya: kartlar ve konuşmalar ----------

func _draw_dossier() -> void:
	_draw_card_list("Dosya: kartlar", session.cards(), Callable(), func(): _set_mode(Mode.EXPLORE))
	_add_dossier_tab(false)


## Dosya ekranının üstündeki sekme düğmesi (Kartlar / Konuşmalar).
func _add_dossier_tab(on_transcript: bool) -> void:
	var b := _center_button("Kartlar" if on_transcript else "Konuşmalar (%d)" % session.transcript.size(), func():
		_transcript_id = ""
		_set_mode(Mode.DOSSIER if on_transcript else Mode.TRANSCRIPT))
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.offset_left = -440
	b.offset_right = -230
	b.offset_top = 90
	b.offset_bottom = 142
	b.add_theme_stylebox_override("normal", _flat(C_ACCENT))
	_content.add_child(b)


## Bütün konuşmaların dökümü: önce kişiler, kişi seçilince ne sorulduğu ve ne cevap verdiği (saatiyle).
func _draw_transcript() -> void:
	var v := _wide_panel()
	var head := HBoxContainer.new()
	var title := "Dosya: konuşmalar" if _transcript_id == "" else "Konuşmalar: " + String(session.get_character(_transcript_id).name)
	var tl := _label(title, 26)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tl)
	var back := _center_button("‹ Geri", func():
		if _transcript_id != "":
			_transcript_id = ""
			_refresh()
		else:
			_set_mode(Mode.EXPLORE))
	back.custom_minimum_size.x = 160
	back.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(back)
	v.add_child(head)
	var list := _scroll_list(v)
	if _transcript_id == "":
		var people := session.transcript_people()
		if people.is_empty():
			list.add_child(_label("Henüz kimseyle konuşmadınız."))
		for pid in people:
			var entries := session.transcript_of(pid)
			var ch := session.get_character(pid)
			var last: Dictionary = entries[entries.size() - 1]
			var b := _button("%s   (%d konuşma)\n%s  •  son: %s, %s" % [ch.name, entries.size(), CaseSession.s(ch, "role").split(".")[0], last.clock, last.title],
					func():
						_transcript_id = pid
						_refresh())
			b.custom_minimum_size.y = 70
			list.add_child(b)
	else:
		for e in session.transcript_of(_transcript_id):
			list.add_child(_label("%s  •  %s" % [e.clock, e.title], 21, C_ACCENT))
			var lines := PackedStringArray()
			for l in e.lines:
				lines.append("%s: %s" % [l.speaker, l.text])
			var body := _label("\n".join(lines), 19, C_TEXT)
			list.add_child(body)
	_add_dossier_tab(true)
