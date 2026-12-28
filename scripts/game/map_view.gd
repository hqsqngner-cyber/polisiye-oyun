## Kıyıkent haritası: yollar, yapılar, yeşil alanlar, yerler, oyuncu, ekip aracı, hedefe giden yol ve
## yeri bilinen kişilerin işaretleri. Şehrin kendisi bir kez resme dökülür; üstüne yalnız işaretler çizilir.
## Tam ekran haritada kaydırılıp yakınlaştırılır, köşedeki küçük harita (mini) oyuncunun çevresini gösterir.
extends Control

signal place_tapped(place_id: String)

const Tema := preload("res://scripts/game/tema.gd")

const C_LAND := Color("#202A36")
const C_OUTER := Color("#19212B")
const C_SIDEWALK := Color("#35414F")
const C_ROAD := Color("#58677A")
const C_LINE := Color("#8C9AAA")
const C_PARK := Color("#2F5440")
const C_TREE := Color("#437557")
const C_PLAZA := Color("#4A4F50")
const C_SAND := Color("#8A7A56")
const C_WATER := Color("#143A52")
const C_FOAM := Color("#2B6480")
const C_BUILDINGS := [Color("#3A4757"), Color("#404B59"), Color("#35424F"), Color("#454C58")]
const C_PLAYER := Color("#4FA8FF")
const C_PIN := Color("#E8574A")

## Resimde bir karonun kenarı (piksel) ve şehrin çevresine eklenen pay (karo).
const PX := 24
const MARGIN := 5

var game
var mini := false
## Mini haritada gösterilen yarıçap (metre).
var mini_radius := 56.0
## Tam haritanın yakınlığı ve ortası; ekran yeniden kurulunca kaybolmasın diye dışarıdan verilen sözlükte durur.
var state := {}

static var _baked: ImageTexture
static var _baked_for: Object

var _scale := 1.0
var _offset := Vector2.ZERO
var _center := Vector2.ZERO
var _path := PackedVector2Array()
var _path_key := []
var _touches := {}
var _pinch := 0.0
var _press := Vector2.INF
var _dragged := false
var _boxes := {}  # yer kutuları her karede yeniden kurulmasın


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(_d: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


# ---------- Ölçek ----------

func _fit_scale() -> float:
	var world: Vector2 = game.city.size_world() + Vector2(0, game.city.tile * 1.5)
	return minf(size.x / world.x, size.y / world.y)


func _layout() -> void:
	var city = game.city
	if mini:
		_scale = size.x / (mini_radius * 2.0)
		var pp: Vector3 = game.player.global_position if game.player else Vector3.ZERO
		_offset = size / 2.0 - Vector2(pp.x, pp.z) * _scale
		return
	# kullanıcı yakınlaştırana kadar harita alanı doldurur, kaydırana kadar oyuncunun çevresi görünür
	var world: Vector2 = city.size_world() + Vector2(0, city.tile * 1.5)
	var fit := _fit_scale()
	_scale = clampf(state.get("scale", maxf(size.x / world.x, size.y / world.y)), fit, fit * 5.0)
	var c: Vector2 = world / 2.0
	if state.has("center"):
		c = state.center
	elif game.player:
		c = Vector2(game.player.global_position.x, game.player.global_position.z)
	var half := size / 2.0 / _scale
	c.x = world.x / 2.0 if half.x * 2.0 >= world.x else clampf(c.x, half.x, world.x - half.x)
	c.y = world.y / 2.0 if half.y * 2.0 >= world.y else clampf(c.y, half.y, world.y - half.y)
	_center = c
	_offset = size / 2.0 - c * _scale


## Haritayı ekrandaki bir nokta yerinde kalacak biçimde yakınlaştırır (1'den büyük: yaklaş).
func zoom_by(factor: float, around := Vector2.INF) -> void:
	_layout()
	if around == Vector2.INF:
		around = size / 2.0
	var w := (around - _offset) / _scale
	var fit := _fit_scale()
	state.scale = clampf(_scale * factor, fit, fit * 5.0)
	state.center = w + (size / 2.0 - around) / state.scale
	queue_redraw()


func to_map(p: Vector3) -> Vector2:
	return _offset + Vector2(p.x, p.z) * _scale


func _rect_for_tile(x: int, z: int, w := 1, h := 1) -> Rect2:
	var t: float = game.city.tile
	return Rect2(_offset + Vector2(x * t, z * t) * _scale, Vector2(w * t, h * t) * _scale)


# ---------- Şehrin resmi ----------

## Şehri bir kez resme döker: kaldırım, yol çizgileri, yapı tabanları, ağaçlar, kıyı.
static func _bake(city) -> ImageTexture:
	if _baked and _baked_for == city:
		return _baked
	var gw: int = city.width + MARGIN * 2
	var gh: int = city.height + MARGIN * 2
	var img := Image.create(gw * PX, gh * PX, false, Image.FORMAT_RGB8)
	img.fill(C_OUTER)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var fill := func(x: float, z: float, w: float, h: float, c: Color):
		img.fill_rect(Rect2i(roundi((x + MARGIN) * PX), roundi((z + MARGIN) * PX), maxi(1, roundi(w * PX)), maxi(1, roundi(h * PX))), c)
	for z in range(-MARGIN, city.height):
		for x in range(-MARGIN, city.width + MARGIN):
			var c: String = city.cell(x, z)
			if c == "":
				# haritanın dışında süren mahalleler: soluk yapılar
				if rng.randf() < 0.8:
					fill.call(x + 0.12, z + 0.12, 0.76, 0.76, C_OUTER.lightened(0.05))
				continue
			fill.call(x, z, 1.0, 1.0, C_LAND)
			match c:
				"#":
					fill.call(x, z, 1.0, 1.0, C_SIDEWALK)
					fill.call(x + 0.18, z + 0.18, 0.64, 0.64, C_ROAD)
					for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						if city.is_road(x + d.x, z + d.y) or city.cell(x + d.x, z + d.y) == "" and z + d.y < city.height:
							fill.call(x + (0.82 if d.x > 0 else (0.0 if d.x < 0 else 0.18)), z + (0.82 if d.y > 0 else (0.0 if d.y < 0 else 0.18)),
									0.18 if d.x != 0 else 0.64, 0.18 if d.y != 0 else 0.64, C_ROAD)
					var ew: bool = city.is_road(x - 1, z) and city.is_road(x + 1, z)
					var ns: bool = city.is_road(x, z - 1) and city.is_road(x, z + 1)
					if ew and not ns:
						fill.call(x + 0.25, z + 0.48, 0.5, 0.05, C_LINE)
					elif ns and not ew:
						fill.call(x + 0.48, z + 0.25, 0.05, 0.5, C_LINE)
				"b", "a", "e", "k", "t", "c", "v", "P":
					var col: Color = C_BUILDINGS[rng.randi() % C_BUILDINGS.size()]
					fill.call(x + 0.12, z + 0.14, 0.80, 0.80, C_LAND.darkened(0.35))  # gölge
					fill.call(x + 0.08, z + 0.08, 0.80, 0.80, col.lightened(0.14))
					fill.call(x + 0.12, z + 0.12, 0.76, 0.76, col)
				"g", "s", "z":
					fill.call(x, z, 1.0, 1.0, C_PARK)
					for i in (5 if c == "g" else 4):
						var p := Vector2(rng.randf_range(0.18, 0.82), rng.randf_range(0.18, 0.82))
						var r := rng.randf_range(0.09, 0.15) if c == "g" else 0.07
						fill.call(x + p.x - r, z + p.y - r * 0.6, r * 2.0, r * 1.2, C_TREE)
						fill.call(x + p.x - r * 0.6, z + p.y - r, r * 1.2, r * 2.0, C_TREE)
				_:
					fill.call(x, z, 1.0, 1.0, C_PLAZA)
	# plaj
	if city.places.has("plaj"):
		var pl: Dictionary = city.places.plaj
		fill.call(pl.tile[0] - MARGIN, pl.tile[1], pl.size[0] + MARGIN, 1.0, C_SAND)
	# deniz: kıyı köpüğünden koyuya
	for i in MARGIN * 4:
		fill.call(-MARGIN, city.height + i / 4.0, gw, 0.26, C_WATER.lerp(C_WATER.darkened(0.35), i / (MARGIN * 4.0)))
	fill.call(-MARGIN, city.height, gw, 0.10, C_FOAM)
	img.generate_mipmaps()
	_baked = ImageTexture.create_from_image(img)
	_baked_for = city
	return _baked


# ---------- Çizim ----------

func _draw() -> void:
	if game == null or game.city == null:
		return
	_layout()
	var city = game.city
	var t: float = city.tile
	draw_rect(Rect2(Vector2.ZERO, size), C_WATER.darkened(0.35) if not mini else C_OUTER)
	var tex := _bake(city)
	draw_texture_rect(tex, Rect2(_offset - Vector2(MARGIN, MARGIN) * t * _scale,
			Vector2(city.width + MARGIN * 2, city.height + MARGIN * 2) * t * _scale), false)
	_draw_route()
	var font := Tema.font("metin_kalin")
	var taken: Array[Rect2] = []
	var tp := Vector2.INF
	if not game.target.is_empty():
		tp = to_map(game.target.position)
	# yer yapıları
	for id in city.places:
		var p: Dictionary = city.places[id]
		var sz: Array = p.get("size", [1, 1])
		var r := _rect_for_tile(p.tile[0], p.tile[1], sz[0], sz[1]).grow(-0.9 * _scale)
		if not r.intersects(Rect2(Vector2.ZERO, size)):
			continue
		var col := Color(p.get("color", "#888888"))
		col.v = maxf(col.v, 0.62)
		var chosen: bool = not mini and state.get("selected", "") == id
		draw_style_box(_place_box(col, maxi(3, int(1.4 * _scale)), chosen), r)
	# yeri bilinen kişiler
	var pins := []
	if game.session:
		for ch in game.session.contacts():
			if game.session.is_located(ch.id):
				var place: String = game.session.character_place(ch.id)
				if place != "":
					pins.append([to_map(city.place_entrance(place)), String(ch.name).split(" ")[0]])
	for pin in pins:
		taken.append(Rect2(pin[0] + Vector2(-9, -28), Vector2(18, 28)))
	# adlar: çakışan ad önce başka kenarı dener, hiçbirine sığmazsa yakınlaşınca görünür
	var fs := 13 if mini else 15
	for id in city.places:
		var p: Dictionary = city.places[id]
		var sz: Array = p.get("size", [1, 1])
		var r := _rect_for_tile(p.tile[0], p.tile[1], sz[0], sz[1]).grow(-0.9 * _scale)
		if not r.grow(20).intersects(Rect2(Vector2.ZERO, size)):
			continue
		_label(font, String(p.name).split(" (")[0], r, fs, taken, not mini and state.get("selected", "") == id)
	for pin in pins:
		_pin(pin[0], pin[1], font, taken)
	# hedef
	if tp != Vector2.INF:
		var shown := tp.clamp(Vector2(14, 14), size - Vector2(14, 14)) if mini else tp
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
		draw_circle(shown, 9.0 + pulse * 5.0, Color(Tema.VURGU, 0.28))
		draw_circle(shown, 7.0, Tema.VURGU, true, -1.0, true)
		draw_circle(shown, 3.0, Tema.MUREKKEP, true, -1.0, true)
	# araç ve oyuncu
	if game.car and not game.in_car:
		_draw_car(to_map(game.car.global_position), game.car.forward())
	if game.player:
		var pp := to_map(game.player.global_position)
		var f: Vector3 = (game.car.forward() if game.in_car else game.player_person.global_transform.basis.z)
		var d := Vector2(f.x, f.z).normalized()
		var side := Vector2(-d.y, d.x)
		var s := 11.0
		draw_circle(pp, s * 1.7, Color(C_PLAYER, 0.22))
		var pts := PackedVector2Array([pp + d * s, pp - d * s * 0.75 + side * s * 0.72, pp - d * s * 0.35, pp - d * s * 0.75 - side * s * 0.72])
		draw_colored_polygon(pts, C_PLAYER)
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color.WHITE, 2.0, true)
	if mini:
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), Color(0.04, 0.06, 0.09, 0.9), false, 4.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.28), false, 1.5)


## Hedef seçiliyse oradan geçen yolu gösterir. Yol, oyuncu başka bir karoya geçince yeniden bulunur.
func _draw_route() -> void:
	if game.target.is_empty() or game.player == null or game.current_room != "":
		return
	var city = game.city
	var here: Vector2i = city.world_to_tile(game.player.global_position)
	var key := [here, game.target.position]
	if key != _path_key:
		_path_key = key
		_path = PackedVector2Array()
		var tiles: Array[Vector2i] = city.road_path(city.nearest_road_tile(game.player.global_position), city.nearest_road_tile(game.target.position))
		for q in tiles:
			var c: Vector3 = city.tile_center(q.x, q.y)
			_path.append(Vector2(c.x, c.z))
	if _path.size() < 2:
		return
	var pts := PackedVector2Array()
	for q in _path:
		pts.append(_offset + q * _scale)
	pts.append(to_map(game.target.position))
	var w := clampf(_scale * 2.4, 4.0, 9.0)
	draw_polyline(pts, Color(0, 0, 0, 0.35), w + 3.0, true)
	draw_polyline(pts, Color(Tema.VURGU, 0.9), w, true)


func _place_box(col: Color, radius: int, chosen: bool) -> StyleBoxFlat:
	var key := [col, radius, chosen]
	if not _boxes.has(key):
		var sb := Tema.kutu(col, radius, 0, 0, Color(1, 1, 1, 0.95 if chosen else 0.35))
		if chosen:
			sb.set_border_width_all(3)
		_boxes[key] = sb
	return _boxes[key]


func _draw_car(p: Vector2, fwd: Vector3) -> void:
	draw_set_transform(p, Vector2(fwd.x, fwd.z).angle(), Vector2.ONE)
	draw_style_box(_place_box(Color("#C9CED3"), 4, false), Rect2(-10, -5.5, 20, 11))
	draw_rect(Rect2(-5, -4, 9, 8), Color("#2A323C"))
	draw_rect(Rect2(-2, -4, 2.5, 8), Color("#3E8BFF"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _label(font: Font, text: String, r: Rect2, fs: int, taken: Array[Rect2], chosen: bool) -> void:
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var c := r.get_center()
	for at: Vector2 in [Vector2(c.x - ts.x / 2.0, r.end.y + 1), Vector2(c.x - ts.x / 2.0, r.position.y - ts.y - 1),
			Vector2(r.end.x + 4, c.y - ts.y / 2.0), Vector2(r.position.x - ts.x - 4, c.y - ts.y / 2.0)]:
		var box := Rect2(at, ts).grow(1.0)
		var free := true
		for q in taken:
			if q.intersects(box):
				free = false
				break
		if not free and not chosen:
			continue
		taken.append(box)
		var base := at + Vector2(0, font.get_ascent(fs))
		draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0.04, 0.06, 0.09, 0.9))
		draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Tema.VURGU_ACIK if chosen else Tema.YAZI)
		return


func _pin(mp: Vector2, label: String, font: Font, taken: Array[Rect2]) -> void:
	var s := 9.0
	var c := mp + Vector2(0, -s * 1.9)
	draw_colored_polygon(PackedVector2Array([mp, c + Vector2(-s * 0.85, s * 0.45), c + Vector2(s * 0.85, s * 0.45)]), C_PIN)
	draw_circle(c, s, C_PIN, true, -1.0, true)
	draw_circle(c, s * 0.42, Color.WHITE, true, -1.0, true)
	_label(font, label, Rect2(c - Vector2(s, s), Vector2(s, s) * 2.0), 13 if mini else 15, taken, true)


# ---------- Dokunma ----------

func _gui_input(event: InputEvent) -> void:
	if mini:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			place_tapped.emit("")
			accept_event()
		return
	# iki parmak: kıstırınca yakınlaşma
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		_pinch = _span()
		if _touches.size() >= 2:
			_dragged = true
		return
	if event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() == 2:
			var now := _span()
			if _pinch > 1.0 and now > 1.0:
				var v: Array = _touches.values()
				zoom_by(now / _pinch, (v[0] + v[1]) / 2.0)
			_pinch = now
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom_by(1.15, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom_by(1.0 / 1.15, event.position)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press = event.position
				_dragged = _touches.size() >= 2
			else:
				if _press != Vector2.INF and not _dragged:
					_tap(event.position)
				_press = Vector2.INF
		accept_event()
	elif event is InputEventMouseMotion and _press != Vector2.INF and _touches.size() < 2:
		if event.position.distance_to(_press) > 12.0:
			_dragged = true
		if _dragged:
			state.center = _center - event.relative / _scale
			_layout()
			state.center = _center
			queue_redraw()
		accept_event()


func _span() -> float:
	var v: Array = _touches.values()
	return v[0].distance_to(v[1]) if v.size() == 2 else 0.0


## Dokunulan noktaya en yakın yeri seçer (yapının biraz dışına dokunmak da sayılır).
func _tap(at: Vector2) -> void:
	_layout()
	var best := ""
	var best_d := 34.0
	for id in game.city.places:
		var p: Dictionary = game.city.places[id]
		var sz: Array = p.get("size", [1, 1])
		var r := _rect_for_tile(p.tile[0], p.tile[1], sz[0], sz[1])
		var d := at.distance_to(at.clamp(r.position, r.end))
		if d < best_d:
			best_d = d
			best = id
	if best != "":
		place_tapped.emit(best)
