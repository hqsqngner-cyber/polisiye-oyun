## Kıyıkent şehrini sehir/kiyikent.json düzeninden kurar: yollar, binalar, parklar, deniz, sokak eşyaları,
## özel yerler (büro, fırın) ve çarpışma kutuları. Yol ağında arama (araçla gitmek için) da buradadır.
##
## Görseller: KayKit City Builder / Restaurant / Furniture Bits (CC0) ve Kenney Starter Kit City Builder (CC0).
## Lisans kaydı: docs/LISANSLAR.md.
extends Node3D

const CITY_PATH := "res://sehir/kiyikent.json"
const KIT_SCALE := {"sehir": 5.0, "restoran": 0.75, "mobilya": 0.75}
const KIT_DIR := {"sehir": "res://assets/kaykit/sehir/", "restoran": "res://assets/kaykit/restoran/", "mobilya": "res://assets/kaykit/mobilya/"}
const KENNEY_DIR := "res://assets/kenney/sehir/"
const NATURE_DIR := "res://assets/quaternius/doga/"
## KayKit zemin karoları 0,5 m kalınlığında. Karolar ve binalar bu kadar indirilir; böylece kaldırımın
## (ve bina tabanlarının) üstü y=0 olur, yolun asfaltı ise ROAD_Y'de kalır. Kişiler kaldırımda y=0'da yürür.
const GROUND_Y := -0.5
const ROAD_Y := -0.15
## Yol karosunda kaldırım şeridinin başladığı uzaklık (karo merkezinden, m).
const CURB_FROM := 4.55
## Şehrin çevresine (oynanmayan) dolgu olarak eklenen halka genişliği, karo cinsinden.
const RING := 2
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
## Kamerayı kapatabilecek binalar: [{node, aabb}]
var occluders: Array[Dictionary] = []
## Girilebilen yerlerin kapıları: yer kimliği -> {pos (kapının önü, dünya), yaw, node}
var doors := {}
## İç mekân odaları (şehirden ayrı kurulur): oda kimliği -> {def, xf, door_pos, aabb, root}
var rooms := {}
var _rooms_root: Node3D
## İç mekânların şehirden uzaktaki kuruluş noktası
const ROOMS_ORIGIN := Vector3(-260.0, 0.0, -220.0)

var _scenes := {}
var _rng := RandomNumberGenerator.new()
var _static: StaticBody3D
var _world_aabb_top := 6.0
## Zemin karoları ve binalar (GROUND_Y kadar aşağıda)
var _ground: Node3D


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
	return place_point(place_id, Vector3(0, 0, 6.2 if _place_depth(place_id) > 0 else 6.2))


func _place_depth(_id: String) -> float:
	return 1.0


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
func lane_points(path: Array[Vector2i], lane := 2.3) -> PackedVector3Array:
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


## "sehir/road_straight" gibi kısa adla KayKit modeli oluşturur (ölçeği kitine göre ayarlı).
func model(short: String, scale_mul := 1.0) -> Node3D:
	var parts := short.split("/")
	var kit := parts[0]
	var path: String = KIT_DIR.get(kit, "") + parts[1] + ".gltf"
	var ps := _scene(path)
	if ps == null:
		push_error("Model yok: " + path)
		return Node3D.new()
	var n: Node3D = ps.instantiate()
	n.scale = Vector3.ONE * float(KIT_SCALE.get(kit, 1.0)) * scale_mul
	_matte(n, 0.5 if parts[1].begins_with("car_") else 0.88)
	return n


static var _matte_cache := {}


## KayKit malzemeleri parlak (pürüzlülük 0,4): gökyüzünü yansıtıp soluk görünür. Mat yapılır.
static func _matte(n: Node, roughness: float) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		for i in m.get_surface_count():
			var src := m.surface_get_material(i)
			if not (src is StandardMaterial3D):
				continue
			var key := [src.get_instance_id(), roughness]
			if not _matte_cache.has(key):
				var nm: StandardMaterial3D = (src as StandardMaterial3D).duplicate()
				nm.roughness = roughness
				nm.metallic_specular = 0.3
				_matte_cache[key] = nm
			(mi as MeshInstance3D).set_surface_override_material(i, _matte_cache[key])


func kenney(name: String, s: float) -> Node3D:
	var n: Node3D = _scene(KENNEY_DIR + name + ".glb").instantiate()
	n.scale = Vector3.ONE * s
	return n


static var _nature_mats := {}
var _lawn_mat: StandardMaterial3D


func _lawn_material() -> StandardMaterial3D:
	if _lawn_mat == null:
		_lawn_mat = StandardMaterial3D.new()
		_lawn_mat.albedo_color = Color("#6DA544")
		_lawn_mat.roughness = 1.0
	return _lawn_mat

## Quaternius ağacı/çalısı (CC0). Yapraklar şehrin paletine uygun yeşile boyanır.
func tree(name: String, s: float) -> Node3D:
	var n: Node3D = _scene(NATURE_DIR + name + ".fbx").instantiate()
	n.scale = Vector3.ONE * s
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		for i in m.get_surface_count():
			var src := m.surface_get_material(i)
			if src == null:
				continue
			var key := String(src.resource_name) + str(name.begins_with("Bush"))
			if not _nature_mats.has(key):
				var nm := StandardMaterial3D.new()
				if String(src.resource_name) == "Leaves":
					nm.albedo_color = Color("#5E9A3A") if not name.begins_with("Bush") else Color("#4E8A34")
				else:
					nm.albedo_color = Color("#6B4A30")
				nm.roughness = 0.9
				_nature_mats[key] = nm
			(mi as MeshInstance3D).set_surface_override_material(i, _nature_mats[key])
	return n


## Sokak lambalarının ampulleri (hepsi aynı malzeme; akşam yanar).
var lamp_material: StandardMaterial3D


func _lamp_head(lamp: Node3D) -> void:
	if lamp_material == null:
		lamp_material = StandardMaterial3D.new()
		lamp_material.albedo_color = Color(1.0, 0.95, 0.8)
		lamp_material.emission_enabled = true
		lamp_material.emission = Color(1.0, 0.82, 0.5)
		lamp_material.emission_energy_multiplier = 0.0
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.06
	bulb.mesh = sm
	bulb.position = Vector3(-0.2, 0.9, 0.0)
	bulb.material_override = lamp_material
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(bulb)


## Akşam/gece: 0 gündüz, 1 tam gece. Lambalar yanar.
func set_night(f: float) -> void:
	if lamp_material:
		lamp_material.emission_energy_multiplier = f * 4.0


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
	_ground = Node3D.new()
	_ground.name = "Zemin"
	_ground.position.y = GROUND_Y
	add_child(_ground)

	_build_ground()
	for z in range(-RING, height + RING):
		for x in range(-RING, width + RING):
			var inside := x >= 0 and z >= 0 and x < width and z < height
			var c := cell(x, z) if inside else _ring_cell(x, z)
			if c == "":
				continue
			match c:
				"#": _road(x, z, inside)
				"b": _building(x, z, inside)
				"g": _park(x, z)
				".": _plaza(x, z)
	for id in places:
		_place(places[id])
	_bounds()
	_water()
	_rooms_root = Node3D.new()
	_rooms_root.name = "IcMekanlar"
	add_child(_rooms_root)
	var i := 0
	for r in data.get("rooms", []):
		_room(r, Transform3D(Basis.IDENTITY, ROOMS_ORIGIN + Vector3(-i * 40.0, 0, 0)))
		i += 1


## Şehrin dışındaki halka: yollar dışarı doğru devam eder, kalan yerler bina olur, güneyde deniz.
func _ring_cell(x: int, z: int) -> String:
	if z >= height:
		return ""  # deniz
	var cx := clampi(x, 0, width - 1)
	var cz := clampi(z, 0, height - 1)
	if (x < 0 or x >= width) and is_road(cx, z) and (z >= 0):
		return "#" if cell(cx, z) == "#" and _row_is_road(z) else "b"
	if (z < 0) and is_road(x, cz) and _col_is_road(x):
		return "#"
	if z == height - 1:
		return "."
	return "b"


func _row_is_road(z: int) -> bool:
	return z >= 0 and z < height and String(grid[z]).count("#") == width


func _col_is_road(x: int) -> bool:
	for z in height - 1:
		if not is_road(x, z):
			return false
	return true


func _ring_is_road(x: int, z: int) -> bool:
	if x >= 0 and z >= 0 and x < width and z < height:
		return is_road(x, z)
	return _ring_cell(x, z) == "#"


func _build_ground() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2((width + RING * 2 + 8) * tile, (height + RING + 8) * tile)
	mi.mesh = pm
	mi.position = Vector3(width * tile / 2.0, GROUND_Y - 0.05, height * tile - pm.size.y / 2.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#6F8F5A")
	mat.roughness = 1.0
	mi.material_override = mat
	mi.name = "Zemin"
	add_child(mi)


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
	var name := "road_straight"
	var k := 0  # +90° adım sayısı
	match count:
		4:
			name = "road_junction"
		3:
			name = "road_tsplit"  # temel: K, D, G bağlı (B yok)
			var missing := con.find(false)
			k = (3 - missing + 4) % 4
		2:
			if con[0] and con[2]:
				name = "road_straight"
			elif con[1] and con[3]:
				name = "road_straight"
				k = 1
			else:
				name = "road_corner"  # temel: G ve D bağlı
				for kk in 4:
					if con[(2 - kk + 4) % 4] and con[(1 - kk + 4) % 4]:
						k = kk
						break
		_:
			k = 1 if (con[1] or con[3]) else 0
	# kavşağa komşu düz yollarda yaya geçidi
	if name == "road_straight" and inside:
		for d in DIRS:
			var n: Vector2i = Vector2i(x, z) + d
			if _junction_like(n.x, n.y) and (x + z) % 2 == 0:
				name = "road_straight_crossing"
				break
	var m := model("sehir/" + name)
	m.position = tile_center(x, z)
	m.rotation.y = k * PI / 2.0
	_ground.add_child(m)
	# sokak lambası
	if inside and name == "road_straight" and (x * 7 + z * 3) % 3 == 0:
		var lamp := model("sehir/streetlight")
		var side := 1.0 if (x + z) % 2 == 0 else -1.0
		var off := Vector3(4.6 * side, 0, 0) if k % 2 == 0 else Vector3(0, 0, 4.6 * side)
		lamp.position = tile_center(x, z) + off
		lamp.rotation.y = (k * PI / 2.0) + (PI if side < 0 else 0.0)
		_set_visibility_range(lamp, 140.0)
		add_child(lamp)
		_lamp_head(lamp)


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


func _building(x: int, z: int, inside: bool) -> void:
	var base := model("sehir/base")
	base.position = tile_center(x, z)
	_ground.add_child(base)
	var types := ["A", "B", "C", "D", "E", "F", "G", "H"]
	var t: String = types[(x * 5 + z * 3 + (x * z) % 7) % types.size()]
	var b := model("sehir/building_%s_withoutBase" % t)
	b.position = tile_center(x, z)
	b.rotation.y = _facing_road_yaw(x, z) + MODEL_FRONT_YAW
	_ground.add_child(b)
	var aabb := _world_aabb(b)
	if inside:
		_add_box_collider(aabb.get_center(), aabb.size)
		occluders.append({"node": b, "aabb": aabb})
		_street_props(x, z)


## KayKit binalarının girişi modelin +z yönünde; yola bakması için eklenen düzeltme.
const MODEL_FRONT_YAW := PI


func _street_props(x: int, z: int) -> void:
	var h := (x * 13 + z * 7) % 11
	var yaw0 := _facing_road_yaw(x, z)
	# kaldırım ağaçları (binanın önünde, köşelere yakın)
	if (x * 3 + z * 5) % 3 != 0:
		for side in [-1.0, 1.0]:
			if (x + z + int(side)) % 2 == 0:
				continue
			var t := tree(["Tree1", "Tree3"][(x + z) % 2], 1.25)
			t.position = tile_center(x, z) + Basis(Vector3.UP, yaw0) * Vector3(3.9 * side, 0, -4.5)
			t.rotation.y = float((x * 7 + z * 3) % 6)
			_set_visibility_range(t, 120.0)
			add_child(t)
	if h > 3:
		return
	var props := ["sehir/bench", "sehir/firehydrant", "sehir/dumpster", "sehir/trash_A"]
	var p := model(props[h])
	var yaw := yaw0
	var off := Basis(Vector3.UP, yaw) * Vector3(_rng.randf_range(-2.0, 2.0), 0, -4.3)
	p.position = tile_center(x, z) + off
	p.rotation.y = yaw + MODEL_FRONT_YAW
	_set_visibility_range(p, 90.0)
	add_child(p)


func _park(x: int, z: int) -> void:
	# kaldırım çerçeveli çimenlik
	var base := model("sehir/base")
	base.position = tile_center(x, z)
	_ground.add_child(base)
	var lawn := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(tile - 1.6, 0.1, tile - 1.6)
	lawn.mesh = lm
	lawn.material_override = _lawn_material()
	lawn.position = tile_center(x, z) + Vector3(0, 0.0, 0)
	add_child(lawn)
	# Quaternius ağaçları ve çalılar: parkı doldurur
	for i in 4:
		var a := float((x * 11 + z * 17 + i * 5) % 12) / 12.0 * TAU
		var r := 2.0 + float((x + z * 3 + i) % 3)
		var t := tree(["Tree2", "Tree4", "Tree1", "Bush1", "Bush2", "Bush3"][(x * 5 + z + i * 2) % 6], 0.9 + 0.15 * float(i))
		t.position = tile_center(x, z) + Vector3(cos(a) * r, 0, sin(a) * r)
		t.rotation.y = a
		_set_visibility_range(t, 150.0)
		add_child(t)
	if (x + z) % 3 == 0:
		var bench := model("sehir/bench")
		bench.position = tile_center(x, z) + Vector3(0, 0, 3.8)
		add_child(bench)


func _plaza(x: int, z: int) -> void:
	var base := model("sehir/base")
	base.position = tile_center(x, z)
	_ground.add_child(base)
	if x % 4 == 1:
		var lamp := model("sehir/streetlight")
		lamp.position = tile_center(x, z) + Vector3(0, 0, 3.5)
		lamp.rotation.y = PI
		add_child(lamp)
		_lamp_head(lamp)
	elif x % 4 == 2 and z == height - 1:
		var t := tree("Tree3", 1.2)
		t.position = tile_center(x, z) + Vector3(0, 0, -2.0)
		add_child(t)
	elif x % 4 == 3:
		var bench := model("sehir/bench")
		bench.position = tile_center(x, z) + Vector3(0, 0, 3.6)
		add_child(bench)


func _water() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2((width + RING * 2 + 40) * tile, 60 * tile)
	mi.mesh = pm
	pm.subdivide_width = 60
	pm.subdivide_depth = 30
	mi.position = Vector3(width * tile / 2.0, GROUND_Y - 0.6, height * tile + 30 * tile)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/game/deniz.gdshader")
	mi.material_override = mat
	mi.name = "Deniz"
	add_child(mi)
	# rıhtım kenarı
	var edge := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3((width + RING * 2) * tile, 1.4, 0.8)
	edge.mesh = bm
	edge.position = Vector3(width * tile / 2.0, -0.6, height * tile + 0.1)
	var em := StandardMaterial3D.new()
	em.albedo_color = Color("#9C9C94")
	edge.material_override = em
	add_child(edge)


func _bounds() -> void:
	var w := width * tile
	var h := height * tile
	_add_box_collider(Vector3(w / 2.0, 2, -0.5), Vector3(w + 2, 4, 1))
	_add_box_collider(Vector3(w / 2.0, 2, h + 0.3), Vector3(w + 2, 4, 1))
	_add_box_collider(Vector3(-0.5, 2, h / 2.0), Vector3(1, 4, h + 2))
	_add_box_collider(Vector3(w + 0.5, 2, h / 2.0), Vector3(1, 4, h + 2))


func _world_aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (mi as MeshInstance3D).get_aabb()
		var xf: Transform3D = n.transform * _relative_xf(n, mi)
		var wa := xf * a
		if first:
			out = wa
			first = false
		else:
			out = out.merge(wa)
	return out


static func _relative_xf(root: Node3D, child: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var c: Node = child
	while c != root and c != null:
		xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return xf


func _set_visibility_range(n: Node3D, dist: float) -> void:
	for mi in n.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).visibility_range_end = dist
		(mi as GeometryInstance3D).visibility_range_end_margin = 10.0


# ---------- Özel yerler ----------

func _place(p: Dictionary) -> void:
	var sz: Array = p.get("size", [1, 1])
	for dz in sz[1]:
		for dx in sz[0]:
			var base := model("sehir/base")
			base.position = tile_center(p.tile[0] + dx, p.tile[1] + dz)
			_ground.add_child(base)
	var xf := place_transform(p.id)
	var b := model("sehir/" + String(p.get("building", "building_A")) + "_withoutBase")
	b.transform = xf * Transform3D(Basis(Vector3.UP, MODEL_FRONT_YAW), Vector3.ZERO)
	b.scale = Vector3.ONE * KIT_SCALE.sehir
	_ground.add_child(b)
	var aabb := _world_aabb(b)
	_add_box_collider(aabb.get_center() + Vector3(0, GROUND_Y, 0), aabb.size)
	var front_z := _front_extent(aabb, xf)
	p["front_z"] = front_z
	# tabela: binanın ön cephesine asılı, yerin renginde bir pano
	var text: String = p.get("sign", p.name)
	var extra: Array[Node3D] = [_sign_board(text, Color(p.get("color", "#333333")), xf, 3.3, front_z + 0.12)]
	if p.get("enterable", false):
		extra.append(_door(p, xf, front_z))
	# bina kamerayı kapatınca tabelası ve kapısı da gizlenir
	occluders.append({"node": b, "aabb": aabb, "extra": extra})


## Ön cephedeki kapı (kutu parçalarından): çerçeve, kanat, cam ve kol. Önündeki nokta "Gir" yeri.
func _door(p: Dictionary, xf: Transform3D, front_z: float) -> Node3D:
	var d := _door_mesh(Color(p.get("color", "#6B4A30")).darkened(0.35))
	d.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, -(front_z + 0.04)))
	d.name = "Kapi_" + p.id
	add_child(d)
	doors[p.id] = {"pos": xf * Vector3(0, 0, -(front_z + 1.0)), "yaw": xf.basis.get_euler().y, "node": d}
	return d


func _door_mesh(leaf_color: Color) -> Node3D:
	var root := Node3D.new()
	var parts := [
		# [boyut, konum, renk]
		[Vector3(1.5, 2.5, 0.12), Vector3(0, 1.25, 0), Color("#EDE6D8")],
		[Vector3(1.2, 2.25, 0.1), Vector3(0, 1.13, -0.04), leaf_color],
		[Vector3(0.7, 0.8, 0.04), Vector3(0, 1.55, -0.1), Color("#9CC7D9")],
		[Vector3(0.08, 0.08, 0.14), Vector3(0.42, 1.05, -0.12), Color("#D4B04A")],
	]
	for pt in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = pt[0]
		mi.mesh = bm
		mi.position = pt[1]
		var m := StandardMaterial3D.new()
		m.albedo_color = pt[2]
		m.roughness = 0.35 if pt[2] == Color("#9CC7D9") else 0.8
		if pt[2] == Color("#D4B04A"):
			m.metallic = 0.8
		mi.material_override = m
		root.add_child(mi)
	return root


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
	var floor_colors := {"firin": "#C9B08E", "ofis": "#8A6F55", "sorgu": "#6E7378", "savci": "#7A5638", "lab": "#C9D2D6"}
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(floor_colors.get(kind, "#8C97A3"))
	floor_mat.roughness = 0.85
	var fl := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(half_w * 2 + 0.4, 0.2, half_d * 2 + 0.4)
	fl.mesh = fm
	fl.position = Vector3(0, -0.1, 0)
	fl.material_override = floor_mat
	root.add_child(fl)
	# odanın dışı karanlık bir zemin (duvarların arkası boş görünmesin)
	var dark := MeshInstance3D.new()
	var dm := PlaneMesh.new()
	dm.size = Vector2(36, 36)
	dark.mesh = dm
	dark.position = Vector3(0, -0.25, 0)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color("#14161C")
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.material_override = dmat
	root.add_child(dark)
	var walls := _room_walls(root, xf, half_w, half_d, kind != "sorgu")
	var aabb := AABB(xf * Vector3(-half_w, 0, -half_d), Vector3.ZERO).expand(xf * Vector3(half_w, WALL_HEIGHT, half_d))
	# kapının iç yüzü (ön duvarla birlikte gizlenir)
	var d := _door_mesh(Color("#5A3E2B"))
	d.position = Vector3(0, 0, -half_d + 0.2)
	d.rotation.y = PI
	root.add_child(d)
	walls.append({"node": d, "normal": xf.basis * Vector3(0, 0, -1)})
	interiors.append({"place": r.id, "walls": walls, "aabb": aabb.grow(0.3)})
	# ışık: sıcak tavan lambası (sorgu odasında soğuk ve sert)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.75, 0.85, 1.0) if kind in ["sorgu", "lab"] else Color(1.0, 0.85, 0.62)
	lamp.omni_range = maxf(half_w, half_d) * 2.2
	lamp.omni_attenuation = 0.7
	lamp.light_energy = 1.6
	lamp.shadow_enabled = true
	lamp.position = Vector3(0, 2.8, 0)
	root.add_child(lamp)
	var lamp_mesh := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.25
	lm.bottom_radius = 0.4
	lm.height = 0.2
	lamp_mesh.mesh = lm
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(1, 0.95, 0.85)
	lmat.emission_enabled = true
	lmat.emission = lamp.light_color
	lmat.emission_energy_multiplier = 2.5
	lamp_mesh.material_override = lmat
	lamp_mesh.position = Vector3(0, 3.0, 0)
	lamp_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lamp_mesh)
	rooms[r.id] = {"def": r, "xf": xf, "door_pos": xf * Vector3(0, 0, -(half_d - 1.1)), "aabb": aabb, "root": root}
	_furnish(kind, root, half_w, half_d)


func _sign_board(text: String, color: Color, xf: Transform3D, y: float, out_z: float) -> Node3D:
	var font := ThemeDB.fallback_font
	var fs := 64
	var px := 0.0068
	var ts := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
	var w := ts.x * px + 0.7
	var h := ts.y * px + 0.3
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h, 0.14)
	board.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color.darkened(0.1)
	mat.roughness = 0.6
	board.material_override = mat
	board.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, y, -out_z))
	board.name = "Tabela"
	add_child(board)
	var frame := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(w + 0.16, h + 0.16, 0.1)
	frame.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("#F3EBDD")
	frame.material_override = fmat
	frame.position = Vector3(0, 0, 0.04)
	board.add_child(frame)
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = fs
	lbl.pixel_size = px
	lbl.outline_size = 6
	lbl.modulate = Color("#FFF8EC")
	lbl.outline_modulate = color.darkened(0.5)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Label3D +z'ye bakar; panonun dış yüzü yerel -z
	lbl.rotation.y = PI
	lbl.position = Vector3(0, 0, -0.08)
	board.add_child(lbl)
	return board


## Binanın ön yüzünün yer merkezine uzaklığı (yerel +z yönünde).
func _front_extent(aabb: AABB, xf: Transform3D) -> float:
	var fwd := xf.basis * Vector3(0, 0, -1)
	var best := 0.0
	for i in 8:
		var c := aabb.get_endpoint(i) - xf.origin
		best = maxf(best, c.dot(fwd))
	return best


## Oda duvarları (KayKit restoran duvar parçaları). Ön duvarın ortasında kapı boşluğu; kamerayı kapatan
## duvarlar oyun sırasında gizlenir (main.gd).
func _room_walls(root: Node3D, xf: Transform3D, half_w: float, half_d: float, windows: bool) -> Array[Dictionary]:
	var walls: Array[Dictionary] = []
	var sides := [
		[Vector3(0, 0, -half_d), half_w * 2, Vector3(0, 0, -1), true],
		[Vector3(0, 0, half_d), half_w * 2, Vector3(0, 0, 1), false],
		[Vector3(-half_w, 0, 0), half_d * 2, Vector3(-1, 0, 0), false],
		[Vector3(half_w, 0, 0), half_d * 2, Vector3(1, 0, 0), false],
	]
	for sd in sides:
		var center: Vector3 = sd[0]
		var length: float = sd[1]
		var normal: Vector3 = sd[2]
		var front: bool = sd[3]
		var n := maxi(1, int(round(length / 3.0)))
		var seg := length / n
		var along := Vector3(normal.z, 0, -normal.x).abs()
		for i in n:
			var off := along * (-length / 2.0 + seg * (i + 0.5))
			var kind := "wall"
			if front and i == n / 2:
				kind = "wall_doorway"
			elif windows and (i % 2 == 1) and not front:
				kind = "wall_window_closed"
			var w := model("restoran/" + kind)
			w.scale = Vector3(seg / 4.0, 0.75, 0.75)
			w.position = center + off
			w.rotation.y = atan2(normal.x, normal.z) + PI
			root.add_child(w)
			walls.append({"node": w, "normal": xf.basis * normal})
			var wc := xf * (center + off + Vector3(0, WALL_HEIGHT / 2.0, 0))
			# kapı boşluğu da kapalı sayılır (kapı kapalı; çıkmak için "Çık")
			_add_box_collider(wc, _wall_size(along, seg), xf.basis.get_euler().y)
	return walls


func _wall_size(along: Vector3, length: float) -> Vector3:
	# yerel eksende: uzunluk boyunca, kalınlık dikine. Çarpışma kutusu yerin dönüşüyle döner.
	if along.x > 0.5:
		return Vector3(length, WALL_HEIGHT, WALL_THICK)
	return Vector3(WALL_THICK, WALL_HEIGHT, length)


## Odaların eşyaları (vaka değişse de büro aynı kalır; fırının eşyaları vaka dosyasındadır).
## Konumlar oda düzeninde: +z kapı tarafı.
func _furnish(kind: String, root: Node3D, half_w: float, half_d: float) -> void:
	var items := []
	match kind:
		"ofis":
			items = [
				["mobilya/table_medium_long", Vector3(-3.5, 0, -1.6), 0.0],
				["mobilya/chair_A", Vector3(-3.5, 0, -2.5), PI],
				["mobilya/lamp_table", Vector3(-2.6, 0.75, -1.5), 0.0],
				["mobilya/book_set", Vector3(-4.4, 0.75, -1.5), 0.0],
				["mobilya/table_medium_long", Vector3(3.0, 0, -1.6), 0.0],
				["mobilya/chair_B", Vector3(3.0, 0, -2.5), PI],
				["mobilya/lamp_table", Vector3(3.9, 0.75, -1.5), 0.0],
				["mobilya/cabinet_medium_decorated", Vector3(-half_w + 0.5, 0, 0.5), PI / 2.0],
				["mobilya/shelf_B_large_decorated", Vector3(0.0, 1.3, -half_d + 0.25), 0.0],
				["mobilya/couch", Vector3(half_w - 1.2, 0, 1.8), -PI / 2.0],
				["mobilya/table_low", Vector3(half_w - 2.4, 0, 1.8), 0.0],
				["mobilya/cactus_medium_A", Vector3(-half_w + 0.6, 0, half_d - 0.7), 0.0],
				["mobilya/rug_rectangle_A", Vector3(0.0, 0.01, 0.6), 0.0],
			]
			_board(root, Vector3(-1.6, 1.7, -half_d + 0.12))
		"sorgu":
			items = [
				["mobilya/table_medium", Vector3(0, 0, -0.4), 0.0],
				["mobilya/chair_A", Vector3(0, 0, -1.4), 0.0],
				["mobilya/chair_A", Vector3(0, 0, 0.7), PI],
				["mobilya/lamp_table", Vector3(0.5, 0.75, -0.4), 0.0],
			]
			_mirror(root, Vector3(half_w - 0.08, 1.5, 0.0), -PI / 2.0)
		"savci":
			items = [
				["mobilya/table_medium_long", Vector3(0, 0, -1.4), 0.0],
				["mobilya/chair_B", Vector3(0, 0, -2.3), PI],
				["mobilya/armchair", Vector3(-1.0, 0, 0.6), PI],
				["mobilya/armchair", Vector3(1.0, 0, 0.6), PI],
				["mobilya/shelf_B_large_decorated", Vector3(-1.8, 1.3, -half_d + 0.25), 0.0],
				["mobilya/shelf_B_large_decorated", Vector3(1.8, 1.3, -half_d + 0.25), 0.0],
				["mobilya/pictureframe_large_A", Vector3(0.0, 1.9, -half_d + 0.15), 0.0],
				["mobilya/lamp_standing", Vector3(half_w - 0.6, 0, -half_d + 0.7), 0.0],
				["mobilya/rug_rectangle_A", Vector3(0.0, 0.01, 0.2), 0.0],
				["mobilya/book_set", Vector3(0.7, 0.75, -1.3), 0.0],
			]
		"lab":
			items = [
				["mobilya/table_medium", Vector3(-2.6, 0, -1.6), 0.0],
				["mobilya/cabinet_small_decorated", Vector3(half_w - 0.5, 0, -1.4), -PI / 2.0],
				["mobilya/cabinet_medium", Vector3(half_w - 0.5, 0, 0.4), -PI / 2.0],
				["mobilya/lamp_standing", Vector3(0.9, 0, -0.9), 0.0],
				["mobilya/chair_B", Vector3(-2.6, 0, -0.8), PI],
			]
			_autopsy_table(root, Vector3(0.0, 0, 0.6))
	for it in items:
		var m := model(it[0])
		m.position = Vector3(it[1].x, it[1].y, -it[1].z)
		m.rotation.y = it[2]
		root.add_child(m)
		var a := _world_aabb(m)
		if a.size.y > 0.3 and it[1].y < 0.5:
			# büyük eşyalar çarpışsın (oyuncu içinden geçmesin)
			_add_box_collider(root.transform * a.get_center(), a.size * Vector3(0.9, 1, 0.9))


static func _box(root: Node3D, size: Vector3, pos: Vector3, color: Color, rough := 0.8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	mi.material_override = m
	root.add_child(mi)
	return mi


## Vaka panosu: mantar pano, iğnelenmiş kâğıtlar ve fotoğraflar, kırmızı ip.
func _board(root: Node3D, pos: Vector3) -> void:
	var p := Vector3(pos.x, pos.y, -pos.z)
	_box(root, Vector3(2.6, 1.4, 0.06), p, Color("#B48A5A"))
	var papers := [[-0.9, 0.3, "#F4F1E8"], [-0.3, -0.2, "#F4F1E8"], [0.4, 0.35, "#DDE6EE"], [0.9, -0.3, "#F7E7A6"], [0.1, 0.0, "#F4F1E8"]]
	for pp in papers:
		_box(root, Vector3(0.38, 0.46, 0.02), p + Vector3(pp[0], pp[1], 0.04), Color(pp[2]))
	var string := _box(root, Vector3(1.9, 0.025, 0.02), p + Vector3(0.0, 0.05, 0.06), Color("#C0392B"))
	string.rotation.z = 0.25


## Sorgu odasının tek yönlü aynası.
func _mirror(root: Node3D, pos: Vector3, yaw: float) -> void:
	var m := _box(root, Vector3(2.4, 1.1, 0.05), Vector3(pos.x, pos.y, -pos.z), Color("#1E2630"), 0.05)
	m.rotation.y = yaw
	(m.material_override as StandardMaterial3D).metallic = 0.6


## Adli tıp: çelik masa ve üstü örtülü ceset.
func _autopsy_table(root: Node3D, pos: Vector3) -> void:
	var p := Vector3(pos.x, pos.y, -pos.z)
	var top := _box(root, Vector3(1.0, 0.08, 2.2), p + Vector3(0, 0.9, 0), Color("#B8C2C8"), 0.25)
	(top.material_override as StandardMaterial3D).metallic = 0.7
	_box(root, Vector3(0.15, 0.9, 0.15), p + Vector3(0, 0.45, -0.8), Color("#8C969C"), 0.3)
	_box(root, Vector3(0.15, 0.9, 0.15), p + Vector3(0, 0.45, 0.8), Color("#8C969C"), 0.3)
	var sheet := _box(root, Vector3(0.7, 0.22, 1.8), p + Vector3(0, 1.05, 0), Color("#E8EEF0"), 0.9)
	sheet.scale = Vector3(1, 1, 1)
	_add_box_collider(root.transform * (p + Vector3(0, 0.6, 0)), Vector3(1.0, 1.2, 2.2))
