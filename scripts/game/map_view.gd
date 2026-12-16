## Kıyıkent haritası: yollar, yerler, oyuncu, ekip aracı, hedef ve yeri bilinen kişilerin işaretleri.
## Tam ekran haritada bütün şehir, köşedeki küçük haritada (mini) oyuncunun çevresi çizilir.
extends Control

signal place_tapped(place_id: String)

const C_LAND := Color("#DCD3C0")
const C_ROAD := Color("#6B6F78")
const C_PARK := Color("#8DB67A")
const C_WATER := Color("#5DA3D9")
const C_BUILDING := Color("#C4B8A3")
const C_PLAYER := Color("#1565C0")
const C_TARGET := Color("#F5B041")
const C_PIN := Color("#E74C3C")

var game
var mini := false
## Mini haritada gösterilen yarıçap (metre).
var mini_radius := 48.0

var _scale := 1.0
var _offset := Vector2.ZERO


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(_d: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _layout() -> void:
	var city = game.city
	var world: Vector2 = city.size_world() + Vector2(0, city.tile * 0.6)
	if mini:
		_scale = size.x / (mini_radius * 2.0)
		var pp: Vector3 = game.player.global_position if game.player else Vector3.ZERO
		_offset = size / 2.0 - Vector2(pp.x, pp.z) * _scale
	else:
		_scale = minf(size.x / world.x, size.y / world.y)
		_offset = (size - world * _scale) / 2.0


func to_map(p: Vector3) -> Vector2:
	return _offset + Vector2(p.x, p.z) * _scale


func _rect_for_tile(x: int, z: int, w := 1, h := 1) -> Rect2:
	var t: float = game.city.tile
	return Rect2(_offset + Vector2(x * t, z * t) * _scale, Vector2(w * t, h * t) * _scale)


func _draw() -> void:
	if game == null or game.city == null:
		return
	_layout()
	var city = game.city
	draw_rect(Rect2(Vector2.ZERO, size), C_WATER if mini else Color("#2C3E50"))
	draw_rect(_rect_for_tile(-2, -2, city.width + 4, city.height + 2), C_LAND)
	draw_rect(_rect_for_tile(-2, city.height, city.width + 4, 6), C_WATER)
	for z in city.height:
		for x in city.width:
			var c: String = city.cell(x, z)
			var r := _rect_for_tile(x, z)
			match c:
				"#": draw_rect(r, C_ROAD)
				"g": draw_rect(r.grow(-1.0), C_PARK)
				"b": draw_rect(r.grow(-r.size.x * 0.12), C_BUILDING)
	var font := get_theme_default_font()
	for id in city.places:
		var p: Dictionary = city.places[id]
		var sz: Array = p.get("size", [1, 1])
		var r := _rect_for_tile(p.tile[0], p.tile[1], sz[0], sz[1]).grow(-2.0)
		draw_rect(r, Color(p.get("color", "#888888")))
		if not mini:
			var fs := 15
			var name: String = String(p.name).split(" (")[0]
			var tw := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			# batısındaki karo da bir yerse yazı üste (yan yana iki yerin adları çakışmasın)
			var above: bool = city.place_at(Vector3((p.tile[0] - 0.5) * city.tile, 0, (p.tile[1] + 0.5) * city.tile)) != ""
			var pos := r.get_center() + (Vector2(-tw / 2.0, -r.size.y / 2.0 - 5) if above else Vector2(-tw / 2.0, r.size.y / 2.0 + fs + 2))
			draw_string_outline(font, pos, name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.8))
			draw_string(font, pos, name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	# yeri bilinen kişiler
	if game.session:
		for ch in game.session.contacts():
			if game.session.is_located(ch.id):
				var place: String = game.session.character_place(ch.id)
				if place != "":
					_pin(city.place_entrance(place), String(ch.name).split(" ")[0], C_PIN, font)
	# hedef
	if not game.target.is_empty():
		var tp := to_map(game.target.position)
		draw_circle(tp, 9.0 if not mini else 6.0, Color(C_TARGET, 0.35))
		draw_arc(tp, 9.0 if not mini else 6.0, 0, TAU, 24, C_TARGET, 2.5)
	# araç ve oyuncu
	if game.car and not game.in_car:
		var cp := to_map(game.car.global_position)
		draw_rect(Rect2(cp - Vector2(5, 5), Vector2(10, 10)), Color("#2E4053"))
		draw_rect(Rect2(cp - Vector2(3, 3), Vector2(6, 6)), Color("#F8F9F9"))
	if game.player:
		var pp := to_map(game.player.global_position)
		var f: Vector3 = (game.car.forward() if game.in_car else game.player_person.global_transform.basis.z)
		var d := Vector2(f.x, f.z).normalized()
		var side := Vector2(-d.y, d.x)
		var s := 9.0 if not mini else 7.0
		var pts := PackedVector2Array([pp + d * s, pp - d * s * 0.6 + side * s * 0.7, pp - d * s * 0.6 - side * s * 0.7])
		draw_colored_polygon(pts, C_PLAYER)
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color.WHITE, 1.5)
	if mini:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.8), false, 2.0)


func _pin(p: Vector3, label: String, col: Color, font: Font) -> void:
	var mp := to_map(p)
	var s := 7.0 if not mini else 5.0
	draw_circle(mp + Vector2(0, -s * 1.6), s, col)
	draw_colored_polygon(PackedVector2Array([mp, mp + Vector2(-s * 0.8, -s * 1.3), mp + Vector2(s * 0.8, -s * 1.3)]), col)
	draw_circle(mp + Vector2(0, -s * 1.6), s * 0.4, Color.WHITE)
	if not mini:
		var fs := 15
		var pos := mp + Vector2(s + 3, -s)
		draw_string_outline(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.85))
		draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#FFD7D2"))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if mini:
			place_tapped.emit("")
			accept_event()
			return
		_layout()
		var t: float = game.city.tile
		var w: Vector2 = (event.position - _offset) / _scale
		var tile := Vector2i(floori(w.x / t), floori(w.y / t))
		var hit := ""
		for id in game.city.places:
			var p: Dictionary = game.city.places[id]
			var sz: Array = p.get("size", [1, 1])
			if Rect2i(Vector2i(p.tile[0], p.tile[1]) - Vector2i.ONE, Vector2i(sz[0], sz[1]) + Vector2i(2, 2)).has_point(tile):
				hit = id
		if hit != "":
			place_tapped.emit(hit)
		accept_event()
