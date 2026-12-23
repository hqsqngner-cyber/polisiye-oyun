## Şehir halkı ve trafik: kaldırımlarda yürüyen insanlar ve bloklar arasında dolaşan arabalar.
## Oyunun kurallarına etkisi yoktur; şehri canlı gösterir. Yoldan geçenlere dokunulunca kısa bir şey söylerler.
extends Node3D

const Person := preload("res://scripts/game/person.gd")

const Araba := preload("res://scripts/game/araba.gd")

const PEDESTRIAN_COUNT := 44
## Trafikteki arabalar: [tür, boya, metalik]. Türkiye'de en çok binilen modellerin biçimleri; "taksi" sarıdır.
const TRAFIK := [
	["ufuk", "#E6E6E2", 0.2], ["simge", "taksi", 0.1], ["odak", "#24282D", 0.6], ["meltem", "#E6E6E2", 0.2], ["firtina", "#2F5E8F", 0.6],
	["simge", "#9AA0A5", 0.6], ["ufuk", "#9E1F1B", 0.4], ["meltem", "taksi", 0.1], ["odak", "#C4C8CA", 0.6], ["firtina", "#E6E6E2", 0.2],
	["simge", "#E1E0DA", 0.2], ["meltem", "#4B5259", 0.6], ["ufuk", "#6A7177", 0.6], ["odak", "#2B4668", 0.6], ["simge", "taksi", 0.1],
	["firtina", "#8E2A22", 0.4], ["meltem", "#1D2024", 0.6], ["ufuk", "#2D3E52", 0.6],
]
const TAKSI_SARISI := Color("#E3A814")
## Oyuncudan bu kadar uzaktaki arabalar ve yayalar hareket ettirilmez (m).
const UZAK := 150.0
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
var _segments := []
var _turlar_hepsi := []
var _tasima := 0.0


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
	_segments = segments
	for i in PEDESTRIAN_COUNT:
		if segments.is_empty():
			break
		var p := Person.new()
		p.setup(Person.HALK[i % Person.HALK.size()], Color(PED_COLORS[_rng.randi() % PED_COLORS.size()]) .lightened(0.45) if i >= Person.HALK.size() else Color.WHITE)
		add_child(p)
		var d := {"node": p, "speed": _rng.randf_range(1.1, 1.6), "pause": 0.0, "line": _rng.randi() % PED_LINES.size()}
		_yaya_koy(d, segments[_rng.randi() % segments.size()])
		_peds.append(d)


## Yayayı bir yol karosunun kaldırımına koyar (asfaltta değil; y=0 kaldırım yüksekliği).
func _yaya_koy(d: Dictionary, sg: Array) -> void:
	var c: Vector3 = game.city.tile_center(sg[0], sg[1])
	var yan := 5.5 if _rng.randf() < 0.5 else -5.5
	var boy := Vector3(0, 0, 8.0) if sg[2] else Vector3(8.0, 0, 0)
	c += Vector3(yan, 0, 0) if sg[2] else Vector3(0, 0, yan)
	d.a = c - boy
	d.b = c + boy
	d.to_b = _rng.randf() < 0.5
	(d.node as Node3D).position = (d.a as Vector3).lerp(d.b, _rng.randf())


## Şehrin yol ağından kapalı turlar çıkarır: dört yanı kesintisiz yol olan dikdörtgenler.
func _turlar() -> Array:
	var city = game.city
	var kavsak := []
	for z in city.height:
		for x in city.width:
			if city.is_road(x, z) and (city.is_road(x - 1, z) or city.is_road(x + 1, z)) and (city.is_road(x, z - 1) or city.is_road(x, z + 1)):
				kavsak.append(Vector2i(x, z))
	var out := []
	for a: Vector2i in kavsak:
		var x := a.x + 1
		while x - a.x <= 13 and city.is_road(x, a.y):
			if city.is_road(x, a.y + 1):
				var z := a.y + 1
				while z - a.y <= 9 and city.is_road(a.x, z) and city.is_road(x, z):
					if z - a.y >= 3 and x - a.x >= 3:
						var uygun := true
						for q in range(a.x, x + 1):
							uygun = uygun and city.is_road(q, z)
						if uygun:
							out.append([a, Vector2i(x, a.y), Vector2i(x, z), Vector2i(a.x, z)])
					z += 1
			x += 1
	return out


func _spawn_traffic() -> void:
	var city = game.city
	var turlar := _turlar()
	# hep aynı sırayla karıştırılır; turlar şehre yayılır
	for i in range(turlar.size() - 1, 0, -1):
		var j := _rng.randi() % (i + 1)
		var t: Array = turlar[i]
		turlar[i] = turlar[j]
		turlar[j] = t
	_turlar_hepsi = turlar
	for li in mini(TRAFIK.size(), turlar.size()):
		var pts := _tur_noktalari(turlar[li], li % 2 == 1)
		var tanim: Array = TRAFIK[li]
		var taksi: bool = tanim[1] == "taksi"
		var m := Araba.new()
		m.kur(tanim[0], TAKSI_SARISI if taksi else Color(tanim[1]), city.plaka(li + 500), tanim[2], true)
		m.gece_isiklari()
		if taksi:
			m.taksi_tabelasi()
		m.position.y = city.ROAD_Y
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = 2
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(float(m.bilgi.en) + 0.1, 1.6, float(m.bilgi.boy) + 0.1)
		cs.shape = bs
		cs.position = Vector3(0, 0.75, 0)
		body.add_child(cs)
		body.add_child(m)
		add_child(body)
		var start := (li * 5) % pts.size()
		body.position = pts[start]
		var sonra := pts[(start + 1) % pts.size()] - pts[start]
		body.rotation.y = atan2(sonra.x, sonra.z)
		_cars.append({"node": body, "araba": m, "pts": pts, "i": (start + 1) % pts.size(), "speed": 6.0, "yaw": 0.0, "fren": false})


## Turun şerit üstündeki noktaları (ters: saat yönünün tersine).
func _tur_noktalari(kose: Array, ters: bool) -> PackedVector3Array:
	var corners := kose.duplicate()
	if ters:
		corners.reverse()
	var tiles: Array[Vector2i] = []
	for ci in corners.size():
		var from: Vector2i = corners[ci]
		var to: Vector2i = corners[(ci + 1) % corners.size()]
		var d := (to - from).sign()
		while from != to:
			tiles.append(from)
			from += d
	var loop: Array[Vector2i] = tiles.duplicate()
	loop.append(tiles[0])
	loop.append(tiles[1])
	var pts: PackedVector3Array = game.city.lane_points(loop)
	pts.remove_at(pts.size() - 1)
	pts.remove_at(0)
	return pts


## Oyuncudan uzaklaşan yayalar ve arabalar oyuncunun çevresindeki sokaklara taşınır: şehir büyük olsa da her yer
## canlı görünür. Yeni yer hep görüş dışında, en az 60 m (araba 95 m) uzakta seçilir.
func _tasi(bak: Vector3) -> void:
	for p in _peds:
		var n: Node3D = p.node
		if n.position.distance_to(bak) < 105.0:
			continue
		for deneme in 12:
			var sg: Array = _segments[_rng.randi() % _segments.size()]
			var c: Vector3 = game.city.tile_center(sg[0], sg[1])
			var d := c.distance_to(bak)
			if d < 60.0 or d > 95.0:
				continue
			_yaya_koy(p, sg)
			break
	for a in _cars:
		var body: Node3D = a.node
		if body.position.distance_to(bak) < 175.0:
			continue
		for deneme in 10:
			var pts := _tur_noktalari(_turlar_hepsi[_rng.randi() % _turlar_hepsi.size()], _rng.randf() < 0.5)
			var k := _rng.randi() % pts.size()
			var d := pts[k].distance_to(bak)
			if d < 95.0 or d > 160.0:
				continue
			var bos := true
			for b in _cars:
				bos = bos and (b == a or (b.node as Node3D).position.distance_to(pts[k]) > 12.0)
			if not bos:
				continue
			body.position = pts[k]
			a.pts = pts
			a.i = (k + 1) % pts.size()
			var yon := pts[a.i] - pts[k]
			body.rotation.y = atan2(yon.x, yon.z)
			break


func _physics_process(delta: float) -> void:
	var bak: Vector3 = game.car.global_position if game.in_car else game.player.global_position
	_tasima -= delta
	if _tasima <= 0.0 and game.current_room == "":
		_tasima = 1.5
		_tasi(bak)
	for p in _peds:
		var n: Node3D = p.node
		var mesafe := n.position.distance_to(bak)
		n.visible = mesafe < 75.0
		if not n.visible:
			continue
		n.seyrek = 1 if mesafe < 18.0 else (2 if mesafe < 35.0 else 4)
		if p.pause > 0.0:
			p.pause -= delta
			continue
		var tgt: Vector3 = p.b if p.to_b else p.a
		var to := tgt - n.position
		if to.length() < 0.3:
			p.to_b = not p.to_b
			if _rng.randf() < 0.3:
				p.pause = _rng.randf_range(1.0, 3.0)
				n.set_speed(0.0)
			continue
		var step: Vector3 = to.normalized() * p.speed * delta
		n.position += step
		n.rotation.y = lerp_angle(n.rotation.y, atan2(step.x, step.z), clampf(delta * 8.0, 0, 1))
		n.set_speed(p.speed)
	for c in _cars:
		var body: Node3D = c.node
		var uzak := body.position.distance_to(bak)
		body.visible = uzak < UZAK
		if uzak > UZAK:
			continue
		var pts: PackedVector3Array = c.pts
		var tgt: Vector3 = pts[c.i]
		var to := tgt - body.position
		to.y = 0
		if to.length() < 2.0:
			c.i = (c.i + 1) % pts.size()
			continue
		var dir := to.normalized()
		var want := 9.0 if to.length() > 7.0 or absf(_donus(pts, c.i)) < 0.5 else 5.5  # köşeye yavaşlayarak girer
		if _blocked(body, dir):
			want = 0.0
		c.speed = move_toward(c.speed, want, delta * (14.0 if want == 0.0 else 5.0))
		var fwd := Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))
		var ang := Vector2(fwd.x, fwd.z).angle_to(Vector2(dir.x, dir.z))
		var don := clampf(ang, -2.5 * delta, 2.5 * delta)
		body.rotation.y -= don
		fwd = Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))
		body.position += fwd * c.speed * delta
		var araba: Araba = c.araba
		c.yaw = lerpf(c.yaw, clampf(-ang * 1.6, -0.55, 0.55), clampf(delta * 6.0, 0, 1))
		araba.don(c.speed * delta / araba.TEKER_YARICAPI, c.yaw)
		var fren: bool = want == 0.0
		if fren != c.fren:
			c.fren = fren
			araba.fren(fren)


## Sıradaki noktadaki yön değişimi (rad).
func _donus(pts: PackedVector3Array, i: int) -> float:
	var n := pts.size()
	var a := pts[i] - pts[(i - 1 + n) % n]
	var b := pts[(i + 1) % n] - pts[i]
	return Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))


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
