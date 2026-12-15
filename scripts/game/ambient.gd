## Şehir halkı ve trafik: kaldırımlarda yürüyen insanlar ve bloklar arasında dolaşan arabalar.
## Oyunun kurallarına etkisi yoktur; şehri canlı gösterir. Yoldan geçenlere dokunulunca kısa bir şey söylerler.
extends Node3D

const Person := preload("res://scripts/game/person.gd")

const PEDESTRIAN_COUNT := 18
const TRAFFIC_LOOPS := [
	# yol karolarından oluşan kapalı döngüler (sütun, satır): blokların çevresi
	[[3, 3], [7, 3], [7, 7], [3, 7]],
	[[7, 7], [11, 7], [11, 11], [7, 11]],
	[[3, 11], [11, 11], [11, 14], [3, 14]],
	[[7, 3], [11, 3], [11, 7], [7, 7]],
	[[3, 7], [7, 7], [7, 11], [3, 11]],
	[[15, 3], [19, 3], [19, 7], [15, 7]],
	[[19, 7], [23, 7], [23, 11], [19, 11]],
	[[15, 11], [23, 11], [23, 14], [15, 14]],
]
const CAR_MODELS := ["sehir/car_sedan", "sehir/car_taxi", "sehir/car_hatchback", "sehir/car_stationwagon", "sehir/car_taxi"]
const PED_MODELS := ["erkek_gundelik", "kadin_gundelik", "erkek_gomlek", "kadin_atlet", "erkek_uzunkol", "kadin_elbise", "kadin_ceket", "erkek_takim"]
const PED_COLORS := ["#C0392B", "#2980B9", "#27AE60", "#8E44AD", "#D35400", "#16A085", "#7F8C8D", "#F1C40F", "#E67E22", "#34495E"]
const PED_LINES := [
	"Fırıncı Nuri Usta'yı duydum... Bu mahallede böyle şey olmazdı.",
	"Komiserim, ben bir şey görmedim. İşe yetişmem lazım.",
	"Sabah ekmeği nereden alacağız şimdi?",
	"Selim'i bilirim, borcu harcından çok. Ama gerisini bilmem.",
	"Gece temizlik kamyonu geçti, bir de beyaz bir kamyonet. O kadar.",
	"Liman kahvesinde akşamları kumar oynanır, herkes bilir.",
	"Eczane bütün gece açıktı, Kemal Bey nöbetteydi.",
	"Hayırdır komiserim? Ben sadece köpeği gezdiriyorum.",
	"Kıyıkent sakin yerdir, ilk defa böyle bir şey oluyor.",
]

var game
var _peds: Array[Dictionary] = []
var _cars: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func setup(g) -> void:
	game = g
	_rng.seed = 4242
	_spawn_pedestrians()
	_spawn_traffic()


func pedestrians() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for p in _peds:
		out.append(p.node)
	return out


## Yoldan geçen birine konuşunca: durur, döner ve rastgele bir satır söyler.
func speak(node: Node3D) -> String:
	for p in _peds:
		if p.node == node:
			p.pause = 6.0
			var d: Vector3 = game.player.global_position - node.global_position
			node.rotation.y = atan2(d.x, d.z)
			node.call("play", "Idle")
			return PED_LINES[p.line]
	return ""


func _spawn_pedestrians() -> void:
	var city = game.city
	# düz yol karolarının kenarındaki kaldırımlar
	var segments := []
	for z in city.height:
		for x in city.width:
			if not city.is_road(x, z):
				continue
			var ns: bool = city.is_road(x, z - 1) and city.is_road(x, z + 1) and not city.is_road(x - 1, z) and not city.is_road(x + 1, z)
			var ew: bool = city.is_road(x - 1, z) and city.is_road(x + 1, z) and not city.is_road(x, z - 1) and not city.is_road(x, z + 1)
			if ns or ew:
				segments.append([x, z, ns])
	for i in PEDESTRIAN_COUNT:
		if segments.is_empty():
			break
		var sg = segments[_rng.randi() % segments.size()]
		var c: Vector3 = city.tile_center(sg[0], sg[1])
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var a: Vector3
		var b: Vector3
		# yol karosunun kenarındaki kaldırımın üstü (asfaltta değil; y=0 kaldırım yüksekliği)
		if sg[2]:
			a = c + Vector3(5.5 * side, 0, -8.0)
			b = c + Vector3(5.5 * side, 0, 8.0)
		else:
			a = c + Vector3(-8.0, 0, 5.5 * side)
			b = c + Vector3(8.0, 0, 5.5 * side)
		var p := Person.new()
		p.setup(PED_MODELS[i % PED_MODELS.size()], Color(PED_COLORS[_rng.randi() % PED_COLORS.size()]))
		add_child(p)
		p.position = a.lerp(b, _rng.randf())
		_peds.append({"node": p, "a": a, "b": b, "to_b": _rng.randf() < 0.5, "speed": _rng.randf_range(1.1, 1.6),
				"pause": 0.0, "line": _rng.randi() % PED_LINES.size()})


func _spawn_traffic() -> void:
	var city = game.city
	for li in TRAFFIC_LOOPS.size():
		var corners: Array = TRAFFIC_LOOPS[li]
		var tiles: Array[Vector2i] = []
		for ci in corners.size():
			var from := Vector2i(corners[ci][0], corners[ci][1])
			var to := Vector2i(corners[(ci + 1) % corners.size()][0], corners[(ci + 1) % corners.size()][1])
			var seg: Array[Vector2i] = city.road_path(from, to)
			if seg.is_empty():
				continue
			if not tiles.is_empty():
				seg.remove_at(0)
			tiles.append_array(seg)
		if tiles.size() < 4:
			continue
		tiles.remove_at(tiles.size() - 1)  # döngü başa bağlanır
		var loop: Array[Vector2i] = tiles.duplicate()
		loop.append(tiles[0])
		loop.append(tiles[1])
		var pts: PackedVector3Array = city.lane_points(loop)
		pts.remove_at(pts.size() - 1)
		pts.remove_at(0)
		var m: Node3D = city.model(CAR_MODELS[li % CAR_MODELS.size()])
		m.position.y = 0.155  # tekerlekler asfaltta
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = 2
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.1, 1.6, 4.4)
		cs.shape = bs
		cs.position = Vector3(0, 0.9, 0)
		body.add_child(cs)
		body.add_child(m)
		add_child(body)
		var start := (li * 3) % pts.size()
		body.position = pts[start]
		_cars.append({"node": body, "pts": pts, "i": (start + 1) % pts.size(), "speed": 0.0})


func _physics_process(delta: float) -> void:
	for p in _peds:
		var n: Node3D = p.node
		if p.pause > 0.0:
			p.pause -= delta
			continue
		var tgt: Vector3 = p.b if p.to_b else p.a
		var to := tgt - n.position
		if to.length() < 0.3:
			p.to_b = not p.to_b
			if _rng.randf() < 0.3:
				p.pause = _rng.randf_range(1.0, 3.0)
				n.call("play", "Idle")
			continue
		var step: Vector3 = to.normalized() * p.speed * delta
		n.position += step
		n.rotation.y = lerp_angle(n.rotation.y, atan2(step.x, step.z), clampf(delta * 8.0, 0, 1))
		n.call("play", "Walk")
	for c in _cars:
		var body: Node3D = c.node
		var pts: PackedVector3Array = c.pts
		var tgt: Vector3 = pts[c.i]
		var to := tgt - body.position
		to.y = 0
		if to.length() < 2.0:
			c.i = (c.i + 1) % pts.size()
			continue
		var dir := to.normalized()
		var want := 9.0
		if _blocked(body, dir):
			want = 0.0
		c.speed = move_toward(c.speed, want, delta * (14.0 if want == 0.0 else 5.0))
		var fwd := Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))
		var ang := Vector2(fwd.x, fwd.z).angle_to(Vector2(dir.x, dir.z))
		body.rotation.y -= clampf(ang, -2.5 * delta, 2.5 * delta)
		fwd = Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))
		body.position += fwd * c.speed * delta


## Önünde (8 m içinde) oyuncu, ekip aracı ya da başka araç varsa durur.
func _blocked(body: Node3D, dir: Vector3) -> bool:
	var others: Array[Vector3] = []
	if game.player and game.player.visible:
		others.append(game.player.global_position)
	if game.car:
		others.append(game.car.global_position)
	for c in _cars:
		if c.node != body:
			others.append(c.node.global_position)
	for o in others:
		var d := o - body.global_position
		d.y = 0
		if d.length() < 8.0 and d.normalized().dot(dir) > 0.7:
			return true
	return false
