## Kıyıkent şehrini sehir/kiyikent.json düzeninden kurar: yollar, binalar, parklar, deniz, sokak eşyaları,
## özel yerler (büro, fırın) ve çarpışma kutuları. Yol ağında arama (araçla gitmek için) da buradadır.
##
## Yapılar, yollar ve sokak eşyaları tools/blender altındaki araçlarla üretilir (bkz. yapi_dizi.gd), odalar oda.gd'dedir.
## Doku ve modellerin lisans kaydı: docs/LISANSLAR.md.
extends Node3D

const Gorsel := preload("res://scripts/game/gorsel.gd")
const Batcher := preload("res://scripts/game/batcher.gd")
const CityDecor := preload("res://scripts/game/city_decor.gd")
const Oda := preload("res://scripts/game/oda.gd")
const Yapilar := preload("res://scripts/game/yapilar.gd")
const YapiDizi := preload("res://scripts/game/yapi_dizi.gd")
const Arazi := preload("res://scripts/game/arazi.gd")
const Araba := preload("res://scripts/game/araba.gd")

const CITY_PATH := "res://sehir/kiyikent.json"
const TREE_DIR := "res://assets/agac/"
## Kaldırım y=0, asfalt ROAD_Y; şehrin altındaki geniş arazi GROUND_Y yüksekliğinde.
const GROUND_Y := -0.5
const ROAD_Y := -0.15
## Yol karosunda kaldırım şeridinin başladığı uzaklık (karo merkezinden, m).
const CURB_FROM := 4.55
## Şerit ortasının ve kaldırım kenarına park etmiş arabaların yol ortasına uzaklığı (m).
const LANE := 1.75
const PARK := 3.72
## Şehrin çevresine (oynanmayan) dolgu olarak eklenen halka genişliği, karo cinsinden.
const RING := 1
const WALL_HEIGHT := 3.0
const WALL_THICK := 0.3
const COLLISION_LAYER_WORLD := 1

const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]  # K, D, G, B
const FACING_YAW := {"N": 0.0, "E": -90.0, "S": 180.0, "W": 90.0}

var data: Dictionary
var tile := 10.0
var grid: Array = []
var width := 0
var height := 0
var places := {}  # kimlik -> yer tanımı
## İç mekânlar: {place, walls: [{node, normal}], aabb (dünya)}
var interiors: Array[Dictionary] = []
## Girilebilen yerlerin kapıları: yer kimliği -> {pos (kapının önü, dünya), yaw, kapi (kapı kanadının yeri)}
var doors := {}
## İç mekân odaları (şehirden ayrı kurulur): oda kimliği -> {def, xf, door_pos, aabb, root}
var rooms := {}
var _rooms_root: Node3D
## İç mekânların şehirden uzaktaki kuruluş noktası
const ROOMS_ORIGIN := Vector3(-1500.0, 0.0, -1500.0)

var _scenes := {}
var _rng := RandomNumberGenerator.new()
var _static: StaticBody3D
## Çok tekrarlanan sabit nesnelerin toplu çizimi
var batch := Batcher.new()
## Binalar: her birinin yakın ve uzak kopyası vardır (yapi_dizi.gd)
var bina_batch := Batcher.new()
## Yapıların uzaktan görünen sade kopyaları: bölge -> [ad, dönüşüm, renk bilgisi] (yapi_dizi.gd birleştirir)
var _uzak_yapilar := {}
## Yol ve kaldırım karoları
var zemin_batch := Batcher.new()
var decor: CityDecor
var yapilar := Yapilar.new()
var arazi: Arazi


func load_layout() -> void:
	var f := FileAccess.open(CITY_PATH, FileAccess.READ)
	data = JSON.parse_string(f.get_as_text())
	tile = float(data.get("tileSize", 10.0))
	grid = data.grid
	height = grid.size()
	width = String(grid[0]).length()
	for p in data.places:
		places[p.id] = p


# ---------- Koordinatlar ----------

func cell(x: int, z: int) -> String:
	if z < 0 or z >= height or x < 0 or x >= width:
		return ""
	return String(grid[z])[x]


func is_road(x: int, z: int) -> bool:
	return cell(x, z) == "#"


func tile_center(x: int, z: int) -> Vector3:
	return Vector3((x + 0.5) * tile, 0.0, (z + 0.5) * tile)


func world_to_tile(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / tile), floori(p.z / tile))


func size_world() -> Vector2:
	return Vector2(width * tile, height * tile)


## Yerin dönüşümü: merkezi yerin karolarının ortası; yerel +z (veri düzeninde) yerin ön yüzünün baktığı yöndür.
func place_transform(place_id: String) -> Transform3D:
	var p: Dictionary = places.get(place_id, {})
	if p.is_empty():
		push_error("Şehirde yer yok: " + place_id)
		return Transform3D.IDENTITY
	var t: Array = p.tile
	var sz: Array = p.get("size", [1, 1])
	var origin := Vector3((t[0] + sz[0] / 2.0) * tile, 0.0, (t[1] + sz[1] / 2.0) * tile)
	var yaw := deg_to_rad(FACING_YAW.get(p.get("facing", "N"), 0.0))
	return Transform3D(Basis(Vector3.UP, yaw), origin)


## Vaka verisindeki yere göre konum ("position": [x, y, z]; z ekseni veri düzeninde ters).
func place_point(place_id: String, pos: Vector3) -> Vector3:
	return place_transform(place_id) * Vector3(pos.x, pos.y, -pos.z)


func place_yaw(place_id: String) -> float:
	return place_transform(place_id).basis.get_euler().y


## Yerin önündeki kaldırım noktası (yürüyerek ya da araçla gelince inilen yer).
func place_entrance(place_id: String) -> Vector3:
	var sz: Array = places.get(place_id, {}).get("size", [1, 1])
	var depth := float(sz[1] if String(places.get(place_id, {}).get("facing", "N")) in ["N", "S"] else sz[0])
	return place_point(place_id, Vector3(0, 0, depth * tile * 0.5 + 1.2))


func place_name(place_id: String) -> String:
	return places.get(place_id, {}).get("name", place_id)


## Bir noktanın içinde bulunduğu yer (yer karolarının üstündeyse); yoksa boş metin.
func place_at(p: Vector3) -> String:
	var t := world_to_tile(p)
	for id in places:
		var pl: Dictionary = places[id]
		var sz: Array = pl.get("size", [1, 1])
		if t.x >= pl.tile[0] and t.x < pl.tile[0] + sz[0] and t.y >= pl.tile[1] and t.y < pl.tile[1] + sz[1]:
			return id
	return ""


# ---------- Yol ağı (araçla gitme) ----------

func nearest_road_tile(p: Vector3) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := INF
	for z in height:
		for x in width:
			if is_road(x, z):
				var d := tile_center(x, z).distance_squared_to(Vector3(p.x, 0, p.z))
				if d < best_d:
					best_d = d
					best = Vector2i(x, z)
	return best


## İki yol karosu arasında en kısa yol (genişlik öncelikli arama). Karolar listesi döner.
func road_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not is_road(from.x, from.y) or not is_road(to.x, to.y):
		return out
	var prev := {from: from}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if c == to:
			break
		for d in DIRS:
			var n: Vector2i = c + d
			if is_road(n.x, n.y) and not prev.has(n):
				prev[n] = c
				queue.append(n)
	if not prev.has(to):
		return out
	var c := to
	while c != from:
		out.push_front(c)
		c = prev[c]
	out.push_front(from)
	return out


## Karo yolunu sağ şeritten giden ara noktalara çevirir.
func lane_points(path: Array[Vector2i], lane := LANE) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in path.size():
		var c := tile_center(path[i].x, path[i].y)
		var din := Vector2.ZERO
		var dout := Vector2.ZERO
		if i > 0:
			din = Vector2(path[i] - path[i - 1])
		if i < path.size() - 1:
			dout = Vector2(path[i + 1] - path[i])
		if din == Vector2.ZERO:
			din = dout
		if dout == Vector2.ZERO:
			dout = din
		# sağ taraf: (x, z) düzleminde yön (dx, dz) için sağ = (-dz, dx)
		var r := (Vector2(-din.y, din.x) + Vector2(-dout.y, dout.x))
		if r.length() > 0.01:
			r = r.normalized() * (lane if din == dout else lane * 1.41)
		pts.append(c + Vector3(r.x, 0, r.y))
	return pts


# ---------- Kurulum ----------

func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path)
	return _scenes[path]


## Kaldırım karosu. yapi: karoda bina var (önüne yumuşak gölge düşer). Semte göre taşı değişir.
func _base(x: int, z: int, yapi := false, yaw := 0.0, ad := "taban") -> void:
	zemin_batch.add_mesh(YapiDizi.sokak(ad), Transform3D(Basis(Vector3.UP, yaw), tile_center(x, z)), false, 0.0,
			Color(kaldirim(x, z), 1.0 if yapi else 0.0, 0.0, 0.0))


## Kaldırım taşı (zemin dizisi dilimi): 2 kilitli parke, 3 karo, 4 küp taş.
func kaldirim(x: int, z: int) -> float:
	var c := cell(clampi(x, 0, width - 1), clampi(z, 0, height - 1))
	if c == "e":
		return 4.0
	if c == "#":
		for d in DIRS:
			if cell(x + d.x, z + d.y) == "e":
				return 4.0
	if c in ["a", "k", "v", "t"]:
		return 2.0
	return 3.0


## Kendi ürettiğimiz ağaç (tools/agac_uret.py): cinar_a, cinar_b, zeytin, servi, palmiye, cali.
func tree(name: String, s: float) -> Node3D:
	if not ResourceLoader.exists(TREE_DIR + name + ".glb"):
		name = "zeytin"
	var n: Node3D = _scene(TREE_DIR + name + ".glb").instantiate()
	n.scale = Vector3.ONE * s
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var leaf := String(mi.mesh.surface_get_material(i).resource_name) == "yaprak"
			mi.set_surface_override_material(i, Gorsel.agac_yaprak(name) if leaf else Gorsel.agac_govde(name == "palmiye"))
	return n


## Sokak lambalarının ampulleri (hepsi aynı malzeme; akşam yanar).
var lamp_material: StandardMaterial3D


## Sokak lambası ampullerinin dünya konumları (en yakınlarına gerçek ışık konur, bkz. night_lights.gd).
var lamp_points := PackedVector3Array()


func lamp_malzemesi() -> StandardMaterial3D:
	if lamp_material == null:
		lamp_material = StandardMaterial3D.new()
		lamp_material.albedo_color = Color(1.0, 0.95, 0.8)
		lamp_material.emission_enabled = true
		lamp_material.emission = Color(1.0, 0.76, 0.42)
		lamp_material.emission_energy_multiplier = 0.0
		lamp_material.roughness = 0.4
	return lamp_material


## Sokak lambası: ışık lekesi, hale ve ampul gece görünür. Gerçek ışıklar yalnızca oyuncunun yakınındaki birkaç
## lambada yanar (telefonda ışık sayısı sınırlı, bkz. night_lights.gd). Lambanın kolu yerel -z yönüne uzanır.
func _lamba(xf: Transform3D, eski := false) -> void:
	_esya("lamba_eski" if eski else "lamba", xf.origin, xf.basis.get_euler().y, 150.0)
	for h: Vector3 in ([Vector3(0.5, 3.75, 0), Vector3(-0.5, 3.75, 0)] if eski else [Vector3(0, 7.36, -1.7)]):
		var p := xf * h
		var ampul := _ampul_agi(eski)
		_glow_batch.add_mesh(ampul, Transform3D(xf.basis, p), false, 170.0)
		var halo := Gorsel.hale(1.5 if eski else 3.0, Color(1.0, 0.70, 0.38), 0.70)
		_glow_batch.add_mesh(_glow_batch.mesh_with(halo.mesh, halo.material_override), Transform3D(halo.basis, p), false, 170.0)
		halo.free()
	var orta := xf * (Vector3(0, 3.7, 0) if eski else Vector3(0, 7.3, -1.7))
	lamp_points.append(orta)
	var pool := Gorsel.isik_lekesi(Vector2(9, 9) if eski else Vector2(15, 15), Color(1.0, 0.64, 0.30), 0.18)
	_glow_batch.add_mesh(_glow_batch.mesh_with(pool.mesh, pool.material_override), Transform3D(pool.basis, Vector3(orta.x, 0.03, orta.z)), false, 150.0)
	pool.free()


var _ampuller := {}


func _ampul_agi(eski: bool) -> Mesh:
	if not _ampuller.has(eski):
		var m: PrimitiveMesh
		if eski:
			m = SphereMesh.new()
			m.radius = 0.11
			m.height = 0.24
			m.radial_segments = 10
			m.rings = 5
		else:
			m = BoxMesh.new()
			m.size = Vector3(0.24, 0.02, 0.5)
		m.material = lamp_malzemesi()
		_ampuller[eski] = m
	return _ampuller[eski]


## Lamba lekeleri ve haleleri ayrı düğümde: gündüz hiç çizilmez.
var _glow_batch := Batcher.new()
var _glow_root: Node3D

## Akşam/gece: 0 gündüz, 1 tam gece. Lambalar yanar.
func set_night(f: float) -> void:
	if lamp_material:
		lamp_material.emission_energy_multiplier = f * 3.0
	if _glow_root:
		_glow_root.visible = f > 0.05


## Bir noktadaki yürünen zeminin yüksekliği: kaldırım ve bina önleri 0, yol asfaltı ROAD_Y.
func ground_height(p: Vector3) -> float:
	var t := world_to_tile(p)
	if not _ring_is_road(t.x, t.y):
		return 0.0
	var c := tile_center(t.x, t.y)
	var lx := p.x - c.x
	var lz := p.z - c.z
	var strips: Array[int] = []
	if lz < -CURB_FROM: strips.append(0)
	if lx > CURB_FROM: strips.append(1)
	if lz > CURB_FROM: strips.append(2)
	if lx < -CURB_FROM: strips.append(3)
	if strips.is_empty():
		return ROAD_Y
	var connected := 0
	for i in strips:
		var d: Vector2i = DIRS[i]
		if _ring_is_road(t.x + d.x, t.y + d.y) or _off_map_continues(t.x, t.y, d):
			connected += 1
		else:
			return 0.0
	if strips.size() == 2 and connected == 2:
		return 0.0  # kavşak köşesi kaldırımı
	return ROAD_Y


func build() -> void:
	_rng.seed = 1977
	load_layout()
	_static = StaticBody3D.new()
	_static.name = "SehirCarpisma"
	_static.collision_layer = COLLISION_LAYER_WORLD
	add_child(_static)

	bina_batch.chunk = 60.0
	bina_batch.ad = "YakinYapi"
	zemin_batch.chunk = 120.0
	batch.chunk = 60.0
	yapilar.city = self
	decor = CityDecor.new()
	decor.city = self
	decor.name = "Susler"
	add_child(decor)
	_build_ground()
	for z in range(-RING, height + RING):
		for x in range(-RING, width + RING):
			var inside := x >= 0 and z >= 0 and x < width and z < height
			var c := cell(x, z) if inside else _ring_cell(x, z)
			if c == "":
				continue
			match c:
				"#": _road(x, z, inside)
				"b", "a", "e", "k", "t", "c", "v": _bina_karosu(x, z, c, inside)
				"g": _park(x, z)
				"s": _servilik(x, z)
				"z": _zeytinlik(x, z)
				".": _plaza(x, z)
	for id in places:
		_place(places[id])
	_bounds()
	_water()
	decor.setup()
	batch.flush(self)
	bina_batch.flush(self)
	YapiDizi.uzaklari_kur(_uzak_yapilar, bina_batch.chunk, self)
	zemin_batch.flush(self)
	_glow_root = Node3D.new()
	_glow_root.name = "GeceParlamasi"
	add_child(_glow_root)
	_glow_batch.flush(_glow_root)
	_rooms_root = Node3D.new()
	_rooms_root.name = "IcMekanlar"
	add_child(_rooms_root)
	var i := 0
	for r in data.get("rooms", []):
		_room(r, Transform3D(Basis.IDENTITY, ROOMS_ORIGIN + Vector3(-i * 40.0, 0, 0)))
		i += 1


## Şehrin dışındaki halka: yollar dışarı doğru devam eder, kalan yerler zeytinlik; güneyde deniz.
func _ring_cell(x: int, z: int) -> String:
	if z >= height:
		return ""  # deniz
	if x >= 0 and x < width and z >= 0:
		return cell(x, z)
	if z >= 0 and _row_is_road(z):
		return "#"
	return "." if z == height - 1 else "z"


func _row_is_road(z: int) -> bool:
	return z >= 0 and z < height and String(grid[z]).count("#") == width


func _ring_is_road(x: int, z: int) -> bool:
	if x >= 0 and z >= 0 and x < width and z < height:
		return is_road(x, z)
	return _ring_cell(x, z) == "#"


## Şehrin altındaki düz zemin (karoların arasından görünürse diye) ve çevredeki tepeler (arazi.gd).
func _build_ground() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(width * tile, height * tile)
	mi.mesh = pm
	mi.position = Vector3(width * tile / 2.0, GROUND_Y - 0.05, height * tile / 2.0)
	mi.material_override = Gorsel.duz(Color("#5B594F"), 1.0)
	mi.name = "Zemin"
	add_child(mi)
	arazi = Arazi.new()
	arazi.name = "Arazi"
	add_child(arazi)
	arazi.kur(self)


func _add_box_collider(center: Vector3, size: Vector3, yaw := 0.0) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(Basis(Vector3.UP, yaw), center)
	_static.add_child(cs)


func _road(x: int, z: int, inside: bool) -> void:
	var con: Array[bool] = []
	for d in DIRS:
		var n: Vector2i = Vector2i(x, z) + d
		con.append(_ring_is_road(n.x, n.y) or _off_map_continues(x, z, d))
	var count := con.count(true)
	var name := "yol_duz"
	var k := 0  # +90° adım sayısı
	match count:
		4:
			name = "yol_kavsak"
		3:
			name = "yol_t"  # temel: K, D, G bağlı (B yok)
			k = (3 - con.find(false) + 4) % 4
		2:
			if con[1] and con[3]:
				k = 1
			elif not (con[0] and con[2]):
				name = "yol_kose"  # temel: G ve D bağlı
				for kk in 4:
					if con[(2 - kk + 4) % 4] and con[(1 - kk + 4) % 4]:
						k = kk
						break
		_:
			name = "yol_son"  # temel: G bağlı
			k = (2 - maxi(con.find(true), 0) + 4) % 4
	var duz := name == "yol_duz"
	var parke := kaldirim(x, z) == 4.0
	# kavşağa komşu düz yollarda yaya geçidi
	if duz and inside and not parke:
		for d in DIRS:
			var n: Vector2i = Vector2i(x, z) + d
			if _junction_like(n.x, n.y) and (x + z) % 2 == 0:
				name = "yol_gecit"
				break
	var c := tile_center(x, z)
	zemin_batch.add_mesh(YapiDizi.sokak(name), Transform3D(Basis(Vector3.UP, k * PI / 2.0), c), false, 0.0,
			Color(kaldirim(x, z), 0.0, 1.0 if parke else 0.0, 0.0))
	if not inside:
		return
	var on: Array = _yer_onu(x, z)
	if name == "yol_gecit":
		for side in [1.0, -1.0]:
			_esya("levha_yaya", c + Basis(Vector3.UP, k * PI / 2.0) * Vector3(4.8 * side, 0, 2.2 * side), k * PI / 2.0 + (PI if side > 0 else 0.0), 70.0)
	# sokak lambası: iki karoda bir, kolu yola uzanır; eski mahallede ve sahilde dökme demir fener
	if duz and (x + z) % 2 == 0:
		# lamba bir yerin kapısının önüne gelmesin: gerekirse karşı kaldırıma geçer
		var side := -1.0 if on.has(1 if k % 2 == 0 else 2) else 1.0
		var off := Vector3(4.82 * side, 0, 0) if k % 2 == 0 else Vector3(0, 0, 4.82 * side)
		var yaw := (PI / 2.0 if side > 0 else -PI / 2.0) if k % 2 == 0 else (0.0 if side > 0 else PI)
		_lamba(Transform3D(Basis(Vector3.UP, yaw), c + off), parke)
	# kaldırım kenarına park etmiş arabalar
	if duz and on.is_empty() and name == "yol_duz":
		for side in [1.0, -1.0]:
			var h := absi(hash([x, z, side])) % 100
			if h >= (44 if not parke else 18):
				continue
			var yaw := k * PI / 2.0 + (0.0 if side < 0 else PI)
			var o := Vector3(PARK * side, 0, float(h % 5) - 2.0) if k % 2 == 0 else Vector3(float(h % 5) - 2.0, 0, PARK * side)
			if k % 2 == 1:
				yaw = PI / 2.0 if side > 0 else -PI / 2.0
			park_et(Transform3D(Basis(Vector3.UP, yaw), c + o + Vector3.UP * ROAD_Y), h * 7 + x * 3 + z)


## Sokak eşyası (tools/blender/sokak_uret.py): toplu çizime eklenir. engel: çarpışma kutusu boyu (sıfır: yok)
func _esya(ad: String, p: Vector3, yaw := 0.0, uzak := 80.0, engel := Vector3.ZERO, olcek := 1.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	batch.add_mesh(YapiDizi.sokak(ad), Transform3D(b.scaled(Vector3.ONE * olcek), p), true, uzak,
			Color(absi(hash(p)) % 24, 0, float(absi(hash(p)) % 997) / 997.0, 0))
	if engel != Vector3.ZERO:
		_add_box_collider(p + Vector3.UP * engel.y * 0.5, engel, yaw)


## Yol karosunun hangi yanlarında (0 K, 1 D, 2 G, 3 B) özel bir yer var? Oralara lamba ve park etmiş araba konmaz.
func _yer_onu(x: int, z: int) -> Array:
	var out := []
	for i in 4:
		if cell(x + DIRS[i].x, z + DIRS[i].y) == "P":
			out.append(i)
	return out


## Trafikte ve park yerlerinde görülen arabalar: [tür, boya]. Renkler Türkiye'de en çok görülenler.
const ARABALAR := [["ufuk", "#E4E4E0"], ["simge", "#8C9298"], ["odak", "#23272C"], ["meltem", "#E4E4E0"], ["firtina", "#8E2A22"],
	["simge", "#D9D8D2"], ["ufuk", "#7E1F1C"], ["meltem", "#50575E"], ["odak", "#2B4668"], ["firtina", "#2F5E8F"], ["ufuk", "#5F666C"],
	["odak", "#C9CCCD"], ["meltem", "#1D2024"], ["simge", "#3C2F2A"], ["firtina", "#E4E4E0"]]


## Uydurma plaka: Türkiye'de 82 il kodu yoktur.
static func plaka(i: int) -> String:
	var h := "ABCDEFGHJKLMNPRSTUVYZ"
	var a := absi(hash([i, 7]))
	return "82 %s%s %03d" % [h[a % h.length()], h[(a / 29) % h.length()], (a / 977) % 900 + 100]


## Sabit (hareketsiz) araba: toplu çizime eklenir, çarpışması vardır.
func park_et(xf: Transform3D, i: int) -> void:
	var tanim: Array = ARABALAR[absi(i) % ARABALAR.size()]
	var a := Araba.new()
	a.kur(tanim[0], Color(tanim[1]), plaka(i))
	a.transform = xf * Transform3D(a.basis, Vector3.ZERO)
	for l: Label3D in a.find_children("*", "Label3D", true, false):
		var gxf: Transform3D = l.transform
		var p := l.get_parent()
		while p != a:
			gxf = (p as Node3D).transform * gxf
			p = p.get_parent()
		l.get_parent().remove_child(l)
		l.transform = a.transform * gxf
		add_child(l)
	var b: Dictionary = a.bilgi
	var boya := Color(tanim[1]).srgb_to_linear()
	var malzeme := Araba.toplu_malzeme(tanim[0])
	for mi: MeshInstance3D in a.get_child(0).find_children("*", "MeshInstance3D", true, false):
		var mxf := a.transform * (a.get_child(0) as Node3D).transform * mi.transform
		batch.add_mesh(batch.mesh_with(mi.mesh, malzeme), mxf, true, 60.0 if String(mi.name).begins_with("teker") else 120.0, Color(boya.r, boya.g, boya.b, 0.5))
	var govde := a.get_child(0)
	a.remove_child(govde)
	govde.free()
	batch.add_model(a, true, 120.0)
	_add_box_collider(xf * Vector3(0, 0.8, 0), Vector3(float(b.en) + 0.1, 1.6, float(b.boy) + 0.1), xf.basis.get_euler().y)


func _off_map_continues(x: int, z: int, d: Vector2i) -> bool:
	var n := Vector2i(x, z) + d
	var inside := n.x >= -RING and n.y >= -RING and n.x < width + RING and n.y < height
	if inside:
		return false
	# halkanın da dışı: karşı yönde yol varsa düz devam eder
	var o := Vector2i(x, z) - d
	return _ring_is_road(o.x, o.y)


func _junction_like(x: int, z: int) -> bool:
	if not is_road(x, z):
		return false
	var n := 0
	for d in DIRS:
		if is_road(x + d.x, z + d.y):
			n += 1
	return n >= 3


## En yakın yolun yönüne bakan dönüş açısı (karonun önü yola dönük olsun).
func _facing_road_yaw(x: int, z: int) -> float:
	for i in 4:
		var d: Vector2i = DIRS[i]
		if _ring_is_road(x + d.x, z + d.y):
			return [0.0, -PI / 2.0, PI, PI / 2.0][i]
	return [0.0, -PI / 2.0, PI, PI / 2.0][_rng.randi() % 4]


## Karodaki yapının türü: semt harfine göre seçilir, yan yana aynı bina gelmez.
const TURLER := {
	"b": ["apt_a", "is_a", "apt_e", "apt_b", "apt_f", "apt_c", "apt_d", "is_b"],
	"a": ["apt_g", "apt_i", "apt_c", "apt_h", "apt_a", "apt_e", "apt_f"],
	"e": ["ev_a", "ev_c", "ev_b", "apt_d", "ev_c", "ev_a", "ev_b"],
	"k": ["blok_a", "blok_b"], "t": ["atolye_a", "atolye_b", "atolye_a"], "c": ["insaat"], "v": ["villa"],
}


func _bina_karosu(x: int, z: int, c: String, inside: bool) -> void:
	var yolu_var := false
	for d in DIRS:
		yolu_var = yolu_var or _ring_is_road(x + d.x, z + d.y)
	if not yolu_var:
		_avlu(x, z, c)
		return
	var liste: Array = TURLER[c]
	var h := absi(hash([x, z, 11]))
	var ad: String = liste[(x * 5 + z * 3 + h % 3 * 2) % liste.size()]
	if c in ["a", "b"] and h % 37 == 0 and inside:
		ad = "insaat"
	var yaw := _facing_road_yaw(x, z)
	if c == "v":
		_base(x, z, false, yaw, "taban_cim")
	else:
		_base(x, z, true, yaw)
	yapi_koy(ad, Transform3D(Basis(Vector3.UP, yaw), tile_center(x, z)), float(h % 9973) / 9973.0, inside)
	if c == "v":
		_villa_bahcesi(x, z, yaw, h)
	elif inside:
		_street_props(x, z, yaw, ad, c)


## Yapıyı çizime ekler, çarpışma kutularını koyar.
func yapi_koy(ad: String, xf: Transform3D, tohum: float, engel := true, ana := -1, tabela := -1) -> void:
	YapiDizi.ekle(bina_batch, _uzak_yapilar, ad, xf, tohum, ana, -1, tabela)
	if not engel:
		return
	for e in YapiDizi._bilgi()[ad].engel:
		var a := Vector3(e[0], e[1], e[2])
		var b := Vector3(e[3], e[4], e[5])
		_add_box_collider(xf * ((a + b) * 0.5), b - a, xf.basis.get_euler().y)


## Ada içi: binaların arkasında kalan avlu. Ağaçlar, park etmiş araba, çamaşır ipi, kömürlük.
func _avlu(x: int, z: int, c: String) -> void:
	var h := absi(hash([x, z, 5]))
	_base(x, z, false, 0.0, "taban_cim" if h % 3 == 0 else "taban")
	var o := tile_center(x, z)
	for i in 1 + h % 3:
		var a := float((h / 7 + i * 5) % 12) / 12.0 * TAU
		var t := tree(["zeytin", "cinar_b", "cali"][(h + i) % 3], 0.8 + 0.1 * float(i))
		t.position = o + Vector3(cos(a) * 2.6, 0, sin(a) * 2.6)
		t.rotation.y = a
		batch.add_model(t, true, 90.0)
	if h % 3 == 1 and c != "e":
		park_et(Transform3D(Basis(Vector3.UP, (h % 4) * PI / 2.0), o + Vector3(1.0, 0.0, -1.0)), h)


## Villa bahçesi: parmaklıklı duvar ya da çit, birkaç ağaç, bazen araba.
func _villa_bahcesi(x: int, z: int, yaw: float, h: int) -> void:
	var o := tile_center(x, z)
	var b := Basis(Vector3.UP, yaw)
	_esya("bahce_duvari" if h % 3 != 0 else "cit", o + b * Vector3(0, 0, -4.7), yaw, 110.0)
	for s in [-1.0, 1.0]:
		_add_box_collider(o + b * Vector3(3.25 * s, 0.7, -4.7), Vector3(3.5, 1.4, 0.35), yaw)
	for i in 3:
		var t := tree(["zeytin", "servi", "cali", "cinar_b", "palmiye"][(h / 3 + i) % 5], 0.75 + 0.08 * float(i))
		t.position = o + b * [Vector3(-4.0, 0, -3.6), Vector3(4.2, 0, 3.8), Vector3(4.1, 0, -3.4)][i]
		batch.add_model(t, true, 130.0)


## Bina önü: kaldırımın yol kenarına (yerel z = -5) dizilen eşyalar ve ağaçlar.
func _street_props(x: int, z: int, yaw: float, ad: String, c: String) -> void:
	var h := absi(hash([x, z, 23]))
	var o := tile_center(x, z)
	var b := Basis(Vector3.UP, yaw)
	var koy := func(ne: String, p: Vector3, don := 0.0, uzak := 80.0, engel := Vector3.ZERO) -> void:
		_esya(ne, o + b * p, yaw + don, uzak, engel)
	if h % 3 == 0:
		var t := tree("turunc", 0.9 + 0.05 * float(h % 5))
		t.position = o + b * Vector3([-3.6, 3.4][h / 3 % 2], 0, -5.0)
		t.rotation.y = float(h % 6)
		batch.add_model(t, true, 130.0)
	match c:
		"t":
			koy.call("kasa_yigini", Vector3(3.6, 0, -4.4), 0.0, 80.0, Vector3(2.4, 0.7, 0.8))
			if h % 2 == 0:
				koy.call("konteyner", Vector3(-4.4, 0, -4.6), 0.0, 90.0, Vector3(1.4, 1.4, 1.1))
			return
		"k":
			if h % 2 == 0:
				koy.call("bank", Vector3(2.6, 0, -4.3), PI)
			else:
				koy.call("saksi", Vector3(-2.4, 0, -4.4), 0.0, 80.0, Vector3(0.9, 1.0, 0.9))
			return
	match h % 11:
		0, 5: koy.call("konteyner", Vector3(-2.2, 0, -4.98), 0.0, 90.0, Vector3(1.4, 1.4, 1.0))
		1: koy.call("cop_kutusu", Vector3(1.8, 0, -5.1), PI)
		2, 7: koy.call("pano", Vector3(4.4, 0, -4.15), 0.0, 80.0, Vector3(0.9, 1.3, 0.4))
		3:
			for i in 5:
				koy.call("duba", Vector3(-3.0 + i * 1.5, 0, -5.22), 0.0, 60.0)
		4: koy.call("manav", Vector3(-2.6 if ad != "apt_d" else 2.8, 0, -4.45), 0.0, 70.0, Vector3(2.4, 1.0, 0.9)) if c == "b" else koy.call("saksi", Vector3(2.6, 0, -4.9), 0.0)
		6: koy.call("bank", Vector3(1.6, 0, -4.1), 0.0)
		8: koy.call("saksi", Vector3(1.5, 0, -5.0), 0.0, 80.0, Vector3(0.9, 1.0, 0.9))
		9: koy.call("levha_park", Vector3(-1.5, 0, -5.2), 0.0, 60.0)
	# elektrik direkleri ve telleri: konut ve eski mahalle sokaklarında iki karoda bir
	var boyuna := z if absf(sin(yaw)) > 0.5 else x
	if c in ["a", "e"] and boyuna % 2 == 0:
		koy.call("direk", Vector3(-4.75, 0, -5.2), PI / 2.0, 120.0, Vector3(0.35, 3.0, 0.35))
		var dd: Vector3 = b * Vector3(-1, 0, 0)
		var n := Vector2i(x + int(round(dd.x)) * 2, z + int(round(dd.z)) * 2)
		if cell(n.x, n.y) in ["a", "e"] and is_equal_approx(_facing_road_yaw(n.x, n.y), yaw):
			koy.call("tel20", Vector3(-4.75, 0, -5.2), PI / 2.0, 70.0)


func _park(x: int, z: int) -> void:
	_base(x, z, false, 0.0, "taban_cim")
	# ağaçlar ve çalılar
	for i in 4:
		var a := float((x * 11 + z * 17 + i * 5) % 12) / 12.0 * TAU
		var r := 1.7 + float((x + z * 3 + i) % 3) * 0.7
		var t := tree(["cinar_b", "cali", "cinar_a", "cali", "fistik_cami", "cali"][(x * 5 + z + i * 2) % 6], 0.85 + 0.10 * float(i))
		t.position = tile_center(x, z) + Vector3(cos(a) * r, 0.05, sin(a) * r)
		t.rotation.y = a
		batch.add_model(t, true, 150.0)
	if (x + z) % 2 == 0:
		_esya("bank", tile_center(x, z) + Vector3(0, 0, 4.35), PI, 90.0)
	if (x * 3 + z) % 4 == 0:
		_esya("cop_kutusu", tile_center(x, z) + Vector3(2.2, 0, 4.5), 0.0)


func _servilik(x: int, z: int) -> void:
	_base(x, z)
	for i in 2:
		var t := tree("servi", 0.85 + 0.12 * float((x + z + i) % 3))
		t.position = tile_center(x, z) + Vector3(-2.4 + 4.8 * i, 0, 1.5 - 3.0 * float((x + i) % 2))
		t.rotation.y = float((x * 5 + z * 3 + i) % 6)
		batch.add_model(t, true, 170.0)
	var c := tree("cali", 1.2)
	c.position = tile_center(x, z) + Vector3(0, 0, -2.5)
	batch.add_model(c, true, 90.0)


## Şehrin kıyısındaki zeytinlik: toprak zemin (arazi.gd) üstünde sıra sıra ağaçlar, tek tük çalı.
func _zeytinlik(x: int, z: int) -> void:
	for i in 3:
		var h := absi(hash([x, z, i, 3]))
		if h % 7 == 0:
			continue
		var t := tree(["zeytin", "zeytin", "cali", "fistik_cami", "zeytin"][h % 5], 0.8 + float(h % 40) / 100.0)
		t.position = tile_center(x, z) + Vector3(float(h % 90) / 10.0 - 4.5, 0, float(h / 90 % 90) / 10.0 - 4.5)
		t.rotation.y = float(h % 6)
		batch.add_model(t, true, 150.0)


func _plaza(x: int, z: int) -> void:
	_base(x, z)
	var c := tile_center(x, z)
	if x % 4 == 1:
		_lamba(Transform3D(Basis.IDENTITY, c + Vector3(0, 0, 3.5)), true)
	elif x % 2 == 0:
		# sahil ve meydan palmiyeleri
		var t := tree("palmiye", 0.95 + 0.1 * float((x + z) % 3))
		t.position = c + Vector3(0, 0, -2.0)
		t.rotation.y = float((x * 5 + z) % 6)
		batch.add_model(t, true, 170.0)
	elif x % 4 == 3:
		_esya("bank", c + Vector3(0, 0, 3.4), 0.0, 90.0)
		if x % 8 == 7:
			_esya("simit", c + Vector3(2.8, 0, 1.0), 0.4, 80.0, Vector3(1.5, 1.9, 0.7))


func _water() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2((width + 160) * tile, 110 * tile)
	mi.mesh = pm
	pm.subdivide_width = 90
	pm.subdivide_depth = 30
	mi.position = Vector3(width * tile / 2.0, GROUND_Y - 0.6, height * tile + 55 * tile - 40.0)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/game/golge/deniz.gdshader")
	mat.set_shader_parameter("gurultu", Gorsel.doku("gurultu"))
	mat.set_shader_parameter("kiyi_z", height * tile)
	mi.material_override = mat
	mi.name = "Deniz"
	add_child(mi)
	# rıhtım kenarı
	var edge := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var plaj_x := float(places.plaj.size[0]) * tile if places.has("plaj") else 0.0
	bm.size = Vector3((width + RING) * tile - plaj_x, 1.4, 0.8)
	edge.mesh = bm
	edge.position = Vector3(plaj_x + bm.size.x * 0.5, -0.6, height * tile + 0.1)
	edge.material_override = Gorsel.yapi("tas")
	mat.set_shader_parameter("plaj_x", plaj_x)
	add_child(edge)


func _bounds() -> void:
	var w := width * tile
	var h := height * tile
	_add_box_collider(Vector3(w / 2.0, 2, -0.5), Vector3(w + 2, 4, 1))
	_add_box_collider(Vector3(w / 2.0, 2, h + 0.3), Vector3(w + 2, 4, 1))
	_add_box_collider(Vector3(-0.5, 2, h / 2.0), Vector3(1, 4, h + 2))
	_add_box_collider(Vector3(w + 0.5, 2, h / 2.0), Vector3(1, 4, h + 2))


# ---------- Özel yerler ----------

func _place(p: Dictionary) -> void:
	var sz: Array = p.get("size", [1, 1])
	var xf := place_transform(p.id)
	for dz in sz[1]:
		for dx in sz[0]:
			if p.get("yapi", "") == "plaj":
				continue  # kumunu kendi serer
			var kose: bool = p.get("yapi", "") == "havuz" and dx != 1 and dz != 1
			_base(p.tile[0] + dx, p.tile[1] + dz, not p.has("yapi"), xf.basis.get_euler().y, "taban_cim" if kose else "taban")
	if p.has("yapi"):
		p["front_z"] = tile * 0.5
		yapilar.kur(p, xf)
		return
	var ad: String = p.get("bina", "apt_a")
	yapi_koy(ad, xf, float(p.get("tohum", 0.37)), true, int(p.get("renk", -1)), int(p.get("tabela", -1)))
	p["front_z"] = 3.8
	if p.get("enterable", false):
		doors[p.id] = {"pos": xf * Vector3(0, 0, -5.0), "yaw": xf.basis.get_euler().y, "kapi": xf * Vector3(0, 0, -3.62)}


## Bir yerin içindeki odalar (fırın: tek oda; büro: ofis, sorgu, savcı, adli tıp).
func room_ids_of(place_id: String) -> Array[String]:
	var out: Array[String] = []
	for id in rooms:
		if rooms[id].def.place == place_id:
			out.append(id)
	return out


func room_name(room_id: String) -> String:
	return rooms.get(room_id, {}).get("def", {}).get("name", room_id)


## Oda içindeki konum (vaka verisindeki "position"; yerlerdeki gibi z ekseni ters, +z kapı tarafı).
func room_point(room_id: String, pos: Vector3) -> Vector3:
	return (rooms[room_id].xf as Transform3D) * Vector3(pos.x, pos.y, -pos.z)


func room_yaw(room_id: String) -> float:
	return (rooms[room_id].xf as Transform3D).basis.get_euler().y


## Oyuncu hangi odada? (yoksa boş metin)
func room_at(p: Vector3) -> String:
	for id in rooms:
		if (rooms[id].aabb as AABB).grow(1.0).has_point(p + Vector3.UP * 0.5):
			return id
	return ""


## İçerideyken şehir gizlenir (yalnızca odalar ve çarpışmalar kalır).
func set_outdoor_visible(v: bool) -> void:
	for c in get_children():
		if c == _rooms_root or c == _static:
			continue
		if c is Node3D:
			(c as Node3D).visible = v
	_rooms_root.visible = true


## Şehirden ayrı kurulan oda: zemin, dört duvar (önde kapı), ışık ve türüne göre eşya.
func _room(r: Dictionary, xf: Transform3D) -> void:
	var half_w: float = float(r.size[0]) / 2.0
	var half_d: float = float(r.size[1]) / 2.0
	var root := Node3D.new()
	root.name = "Oda_" + r.id
	root.transform = xf
	_rooms_root.add_child(root)
	var kind: String = r.get("kind", "ofis")
	var o := Oda.new()
	root.add_child(o)
	o.kur(kind, half_w * 2.0, half_d * 2.0, WALL_HEIGHT)
	var kutu := AABB(xf * Vector3(-half_w, 0, -half_d), Vector3.ZERO).expand(xf * Vector3(half_w, WALL_HEIGHT, half_d))
	for d in 4:
		var yan := d > 1
		var n := Vector3(1 if d == 2 else -1, 0, 0) if yan else Vector3(0, 0, 1 if d == 0 else -1)
		var c := n * ((half_w if yan else half_d) + WALL_THICK * 0.5) + Vector3(0, WALL_HEIGHT * 0.5, 0)
		_add_box_collider(xf * c, Vector3(WALL_THICK, WALL_HEIGHT, half_d * 2.0 + 0.4) if yan else Vector3(half_w * 2.0 + 0.4, WALL_HEIGHT, WALL_THICK), 0.0)
	for c in o.carpismalar():
		_add_box_collider(xf * (c.pos as Vector3), c.size, c.yaw)
	# kapıdan giren, kamera arkasında sığsın diye odanın içine doğru yürümüş durur; önünde eşya varsa ona değmeden
	var ic := 2.4
	while ic > 1.15 and o.carpismalar().any(func(c: Dictionary) -> bool:
			var f: Vector3 = (Vector3(0, 0, ic - half_d) - c.pos).rotated(Vector3.UP, -c.yaw).abs() - c.size * 0.5
			return f.x < 0.42 and f.z < 0.42):
		ic -= 0.1
	interiors.append({"place": r.id, "walls": o.duvarlar, "aabb": kutu.grow(0.3)})
	rooms[r.id] = {"def": r, "xf": xf, "door_pos": xf * Vector3(0, 0, -(half_d - 1.1)), "giris": xf * Vector3(0, 0, ic - half_d), "aabb": kutu, "root": root, "oda": o}


