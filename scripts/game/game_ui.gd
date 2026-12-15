## Dokunmatik arayüz (Godot Control düğümleri, kodla kurulur). Amaç sistemleri telefonda denemek;
## son görsel tasarım ayrıca yapılacak. Yerleşim 1280x720 referansına göre; ekran oranı genişse yana uzar.
extends CanvasLayer

const CaseSession := preload("res://scripts/core/case_session.gd")
const Traits := preload("res://scripts/core/traits.gd")
const ActionResult := preload("res://scripts/core/action_result.gd")

enum Mode { TRAIT_SELECT, BRIEFING, EXPLORE, TALK, PICK_STATEMENT, PICK_EVIDENCE, DOSSIER, TEAM, CONFRONT, ENDED }

const C_PAPER := Color(0.85, 0.79, 0.66)
const C_PAPER_HOVER := Color(0.95, 0.89, 0.74)
const C_PAPER_DONE := Color(0.58, 0.55, 0.49)
const C_INK := Color(0.15, 0.12, 0.10)
const C_PANEL := Color(0.08, 0.09, 0.13, 0.93)
const C_TEXT := Color(0.95, 0.94, 0.90)
const C_DIM := Color(0.78, 0.78, 0.75)
const C_ACCENT := Color(0.95, 0.75, 0.40)

var game  # main.gd
var session: CaseSession
var mode: Mode = Mode.TRAIT_SELECT

var _dialogue: Array[Dictionary] = []
var _talk_id := ""
var _picked_statement := ""
var _approach_topic := ""
var _force_confirm := false
var _chosen_traits: Array = []

var _root: Control
var _labels_layer: Control
var _content: Control
var _top_bar: PanelContainer
var _top_info: HBoxContainer
var _top_buttons: HBoxContainer
var _zoom_box: VBoxContainer
var _blocker: Control
var _dialogue_panel: PanelContainer
var _dlg_speaker: Label
var _dlg_text: Label
var _world_labels := {}  # nesne kimliği -> Label


func _ready() -> void:
	layer = 1
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _make_theme()
	add_child(_root)

	_labels_layer = _full_rect_ignore()
	_root.add_child(_labels_layer)
	_content = _full_rect_ignore()
	_root.add_child(_content)

	_top_bar = PanelContainer.new()
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.custom_minimum_size.y = 64
	var tb := HBoxContainer.new()
	tb.add_theme_constant_override("separation", 18)
	_top_bar.add_child(tb)
	_top_info = HBoxContainer.new()
	_top_info.add_theme_constant_override("separation", 24)
	_top_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb.add_child(_top_info)
	_top_buttons = HBoxContainer.new()
	_top_buttons.add_theme_constant_override("separation", 8)
	tb.add_child(_top_buttons)
	_root.add_child(_top_bar)

	_zoom_box = VBoxContainer.new()
	_zoom_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_zoom_box.position = Vector2(16, -150)
	_zoom_box.add_theme_constant_override("separation", 10)
	for pair in [["+", -1.5], ["−", 1.5]]:
		var b := _button(pair[0], func(): game.cam.zoom_by(pair[1]))
		b.custom_minimum_size = Vector2(64, 64)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override("font_size", 32)
		_zoom_box.add_child(b)
	_root.add_child(_zoom_box)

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
	_dialogue_panel.add_theme_stylebox_override("panel", _flat(Color(0.05, 0.06, 0.09, 0.96), 0, 40, 18))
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
		if _dialogue.is_empty():
			on_press.call())
	return b


func _center_button(text: String, on_press: Callable, enabled := true) -> Button:
	var b := _button(text, on_press, false, enabled)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size.y = 52
	return b


## Sağdaki yan panel (konuşma, ekip, şüpheli seçimi).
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


# ---------- Durum ve yeniden çizim ----------

## Sahneye dokunma/sürükleme şu an serbest mi?
func scene_input_allowed() -> bool:
	return _dialogue.is_empty() and mode in [Mode.EXPLORE, Mode.TALK, Mode.TEAM]


func _refresh() -> void:
	for c in _content.get_children():
		c.queue_free()

	var in_case := session != null and mode != Mode.TRAIT_SELECT
	_top_bar.visible = in_case
	_zoom_box.visible = in_case and mode in [Mode.EXPLORE, Mode.TALK]
	_labels_layer.visible = in_case and mode != Mode.BRIEFING
	_blocker.visible = not _dialogue.is_empty()
	_dialogue_panel.visible = not _dialogue.is_empty()
	if not _dialogue.is_empty():
		_dlg_speaker.text = _dialogue[0].speaker
		_dlg_text.text = _dialogue[0].text

	if in_case:
		_draw_top_bar()

	match mode:
		Mode.TRAIT_SELECT: _draw_trait_select()
		Mode.TALK: _draw_talk()
		Mode.PICK_STATEMENT: _draw_pick_statement()
		Mode.PICK_EVIDENCE: _draw_pick_evidence()
		Mode.DOSSIER: _draw_card_list("Dosya", session.cards(), Callable(), func(): _set_mode(Mode.EXPLORE))
		Mode.TEAM: _draw_team()
		Mode.CONFRONT: _draw_confront()
		Mode.ENDED: _draw_ended()


func _set_mode(m: Mode) -> void:
	mode = m
	if m != Mode.TALK:
		_approach_topic = ""
		_force_confirm = false
	_refresh()


func _process(_delta: float) -> void:
	_update_world_labels()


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
	var list := _scroll_list(v)
	for t in Traits.PLAYER_TRAITS:
		var on: bool = t.id in _chosen_traits
		var b := _button(("☑  " if on else "☐  ") + t.name + "\n" + t.description, func():
			if t.id in _chosen_traits:
				_chosen_traits.erase(t.id)
			elif _chosen_traits.size() < Traits.PLAYER_TRAIT_COUNT:
				_chosen_traits.append(t.id)
			print("SON_IFADE_OZELLIK %s" % [_chosen_traits])
			_refresh(), not on)
		b.custom_minimum_size.y = 76
		list.add_child(b)
	var ready := _chosen_traits.size() == Traits.PLAYER_TRAIT_COUNT
	v.add_child(_center_button("Göreve başla  (%d/%d)" % [_chosen_traits.size(), Traits.PLAYER_TRAIT_COUNT], _begin_case, ready))


func _begin_case() -> void:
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


# ---------- Üst çubuk ----------

func _draw_top_bar() -> void:
	for c in _top_info.get_children():
		c.queue_free()
	for c in _top_buttons.get_children():
		c.queue_free()
	_top_info.add_child(_label(session.data.title, 26, C_TEXT, false))
	_top_info.add_child(_label(session.clock_text(), 22, C_TEXT, false))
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
	add.call("Dosya (%d)" % session.card_ids().size(), func(): _set_mode(Mode.DOSSIER))
	add.call("Ekip", func(): _set_mode(Mode.TEAM))
	add.call("Yüzleş", _start_confrontation, session.can_start_confrontation())
	add.call("Ekibi bekle" if session.has_pending_tasks() else "Mola (1 sa)", func(): _enqueue(session.wait_for_next_task()))


# ---------- Sahnedeki etiketler ----------

func _clear_world_labels() -> void:
	for l in _world_labels.values():
		l.queue_free()
	_world_labels.clear()


func _build_world_labels() -> void:
	_clear_world_labels()
	for pair in game.interactables() + _hidden_interactables():
		var def: Dictionary = pair[0]
		if _world_labels.has(def.id):
			continue
		var l := Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", 19)
		l.add_theme_stylebox_override("normal", _flat(Color(0, 0, 0, 0.6), 4, 8, 3))
		_labels_layer.add_child(l)
		_world_labels[def.id] = l


## Henüz görünmeyen (sonradan çıkacak) nesneler için de etiket hazırlanır.
func _hidden_interactables() -> Array:
	var out := []
	for id in game._objects:
		var def: Dictionary = game._defs[id]
		if not def.get("decor", false):
			out.append([def, game._objects[id]])
	return out


func _update_world_labels() -> void:
	if session == null or not _labels_layer.visible:
		return
	var cam: Camera3D = game.cam
	for id in _world_labels:
		var l: Label = _world_labels[id]
		var mi: MeshInstance3D = game._objects[id]
		var def: Dictionary = game._defs[id]
		var world: Vector3 = game.world_label_position(mi)
		if not mi.visible or cam.is_position_behind(world):
			l.visible = false
			continue
		l.visible = true
		var text: String
		var dim := false
		var cid := CaseSession.s(def, "characterId")
		if cid != "":
			var ch := session.get_character(cid)
			text = ch.name if ch.get("isTeam", false) else ch.name.split(" ")[0]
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
	if cid != "":
		_open_talk(cid)
	else:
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


func _on_blocker_input(event: InputEvent) -> void:
	var tapped: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed)
	if tapped and not _dialogue.is_empty():
		_dialogue.pop_front()
		if _dialogue.is_empty() and mode == Mode.BRIEFING:
			mode = Mode.EXPLORE
		_refresh()
		get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	# Masaüstünde denerken boşluk / Enter diyaloğu ilerletir; Android geri tuşu paneli kapatır.
	if event.is_pressed() and not event.is_echo():
		if not _dialogue.is_empty() and (event.is_action("ui_accept")):
			_dialogue.pop_front()
			if _dialogue.is_empty() and mode == Mode.BRIEFING:
				mode = Mode.EXPLORE
			_refresh()
		elif _dialogue.is_empty() and event.is_action("ui_cancel") and mode in [Mode.TALK, Mode.TEAM, Mode.DOSSIER]:
			_set_mode(Mode.EXPLORE)


# ---------- Konuşma ----------

func _open_talk(character_id: String) -> void:
	_talk_id = character_id
	_approach_topic = ""
	_force_confirm = false
	mode = Mode.TALK
	var ch := session.get_character(character_id)
	var reason := session.closed_reason(character_id)
	_dialogue.append({"speaker": ch.name, "text": reason if reason != "" else CaseSession.s(ch, "greeting")})
	_refresh()


func _draw_talk() -> void:
	var ch := session.get_character(_talk_id)
	var is_team: bool = ch.get("isTeam", false)
	var v := _side_panel()
	v.add_child(_label(ch.name, 28, C_TEXT, false))
	v.add_child(_label(CaseSession.s(ch, "role"), 19, C_DIM))
	var trait_text := "Kişilik: " + Traits.display_names(CaseSession.arr(ch, "traits"))
	if is_team:
		trait_text += "   Uzmanlık: " + Traits.display_names(CaseSession.arr(ch, "skills"))
	v.add_child(_label(trait_text, 19, C_DIM))
	if is_team and session.is_busy(ch.id):
		v.add_child(_label("Görevde: %s (%s sa kaldı)" % [session.busy_task_title(ch.id), CaseSession.fmt_hours(session.busy_hours_left(ch.id))], 19, C_ACCENT))

	if not is_team:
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
		for t in session.available_topics(ch.id):
			var done := session.is_topic_done(ch.id, t.id)
			var hours := float(t.get("hours", 0.0))
			var cost := ("  (%s sa)" % CaseSession.fmt_hours(hours)) if hours > 0.0 else ""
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
	if not is_team:
		var ev := _center_button("Kanıt göster", func(): _set_mode(Mode.PICK_STATEMENT), can_talk and not session.statements_of(ch.id).is_empty())
		ev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(ev)
		var force := _center_button("Baskı", func():
			_force_confirm = true
			_approach_topic = ""
			_refresh(), can_talk)
		force.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(force)
	var close := _center_button("Kapat", func(): _set_mode(Mode.EXPLORE))
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(close)
	v.add_child(row)


func _ask(t: Dictionary, a: CaseSession.Approach) -> void:
	_approach_topic = ""
	_enqueue(session.ask_topic(_talk_id, t.id, a))


func _draw_pick_statement() -> void:
	_draw_card_list("Hangi ifadeye itiraz ediyorsunuz?", session.statements_of(_talk_id), func(c):
		_picked_statement = c.id
		_set_mode(Mode.PICK_EVIDENCE), func(): _set_mode(Mode.TALK))


func _draw_pick_evidence() -> void:
	var cards := session.cards().filter(func(c): return c.id != _picked_statement)
	_draw_card_list("Hangi kartı göstereceksiniz?", cards, func(c):
		mode = Mode.TALK
		_enqueue(session.present_evidence(_talk_id, _picked_statement, c.id)), func(): _set_mode(Mode.PICK_STATEMENT))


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


# ---------- Ekip ----------

func _draw_team() -> void:
	var v := _side_panel()
	v.add_child(_label("Ekibiniz", 28, C_TEXT, false))
	var open := session.available_records().size()
	v.add_child(_label("Komiserlerinize her an danışabilirsiniz. Görev vermek için birini seçin; görevdeki komiser iş bitene kadar meşguldür."
			+ ("  Bekleyen görev: %d" % open if open > 0 else ""), 19, C_DIM))
	var list := _scroll_list(v)
	for m in session.team():
		var status := ("Görevde, %s sa kaldı" % CaseSession.fmt_hours(session.busy_hours_left(m.id))) if session.is_busy(m.id) else "Müsait"
		var b := _button(m.name + "  (" + Traits.display_names(CaseSession.arr(m, "traits")) + ")\n" + CaseSession.s(m, "role") + "  •  " + status,
				func(): _open_talk(m.id))
		b.custom_minimum_size.y = 76
		list.add_child(b)
	v.add_child(_center_button("Kapat", func(): _set_mode(Mode.EXPLORE)))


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
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.custom_minimum_size = Vector2(760, 480)
	p.position = (_root.size - p.custom_minimum_size) / 2.0
	_content.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(_label("Vaka çözüldü", 30, C_TEXT, false))
	v.add_child(_label("Değerlendirme: %d / 3 yıldız    Rozet puanı: %d" % [session.stars(), session.badge], 24, C_ACCENT))
	var secrets := CaseSession.arr(session.data, "secretCards")
	var body := _label("Geçen süre: %s saat (%s)\nYanlış gösterilen kanıt: %d\nYüzleşmedeki hatalar: %d\nFiziksel baskı: %d\nEkipten alınan ipucu: %d\nBulunan gizli ayrıntı: %d / %d" % [
		CaseSession.fmt_hours(session.hours), session.clock_text(), session.wrong_presentations, session.confrontation_mistakes_total,
		session.force_used, session.hints_used, session.secrets_found(), secrets.size()])
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	v.add_child(_center_button("Vakayı yeniden oyna", func(): game.restart()))
