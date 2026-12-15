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

var _scenes := {}
var _rng := RandomNumberGenerator.new()
var _static: StaticBody3D
var _world_aabb_top := 6.0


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
	return n


func kenney(name: String, s: float) -> Node3D:
	var n: Node3D = _scene(KENNEY_DIR + name + ".glb").instantiate()
	n.scale = Vector3.ONE * s
	return n


func build() -> void:
	_rng.seed = 1977
	load_layout()
	_static = StaticBody3D.new()
	_static.name = "SehirCarpisma"
	_static.collision_layer = COLLISION_LAYER_WORLD
	add_child(_static)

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
	mi.position = Vector3(width * tile / 2.0, -0.05, height * tile / 2.0 - 4 * tile)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#7FA36B")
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
	add_child(m)
	# sokak lambası
	if inside and name == "road_straight" and (x * 7 + z * 3) % 3 == 0:
		var lamp := model("sehir/streetlight")
		var side := 1.0 if (x + z) % 2 == 0 else -1.0
		var off := Vector3(4.6 * side, 0, 0) if k % 2 == 0 else Vector3(0, 0, 4.6 * side)
		lamp.position = tile_center(x, z) + off
		lamp.rotation.y = (k * PI / 2.0) + (PI if side < 0 else 0.0)
		_set_visibility_range(lamp, 140.0)
		add_child(lamp)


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
	add_child(base)
	var types := ["A", "B", "C", "D", "E", "F", "G", "H"]
	var t: String = types[(x * 5 + z * 3 + (x * z) % 7) % types.size()]
	var b := model("sehir/building_%s_withoutBase" % t)
	b.position = tile_center(x, z)
	b.rotation.y = _facing_road_yaw(x, z) + MODEL_FRONT_YAW
	add_child(b)
	var aabb := _world_aabb(b)
	if inside:
		_add_box_collider(aabb.get_center(), aabb.size)
		occluders.append({"node": b, "aabb": aabb})
		_street_props(x, z)


## KayKit binalarının girişi modelin +z yönünde; yola bakması için eklenen düzeltme.
const MODEL_FRONT_YAW := PI


func _street_props(x: int, z: int) -> void:
	var h := (x * 13 + z * 7) % 11
	if h > 3:
		return
	var props := ["sehir/bench", "sehir/firehydrant", "sehir/dumpster", "sehir/bush"]
	var p := model(props[h])
	var yaw := _facing_road_yaw(x, z)
	var off := Basis(Vector3.UP, yaw) * Vector3(_rng.randf_range(-3.0, 3.0), 0, -4.3)
	p.position = tile_center(x, z) + off
	p.rotation.y = yaw + MODEL_FRONT_YAW
	_set_visibility_range(p, 90.0)
	add_child(p)


func _park(x: int, z: int) -> void:
	var g := kenney("grass-trees-tall" if (x + z) % 2 == 0 else "grass-trees", tile)
	g.position = tile_center(x, z)
	g.rotation.y = ((x * 3 + z) % 4) * PI / 2.0
	add_child(g)
	if (x + z) % 3 == 0:
		var bench := model("sehir/bench")
		bench.position = tile_center(x, z) + Vector3(0, 0, 3.8)
		add_child(bench)


func _plaza(x: int, z: int) -> void:
	var base := model("sehir/base")
	base.position = tile_center(x, z)
	add_child(base)
	if x % 4 == 1:
		var lamp := model("sehir/streetlight")
		lamp.position = tile_center(x, z) + Vector3(0, 0, 3.5)
		lamp.rotation.y = PI
		add_child(lamp)
	elif x % 4 == 3:
		var bench := model("sehir/bench")
		bench.position = tile_center(x, z) + Vector3(0, 0, 3.6)
		add_child(bench)


func _water() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2((width + RING * 2 + 40) * tile, 60 * tile)
	mi.mesh = pm
	mi.position = Vector3(width * tile / 2.0, -0.4, height * tile + 30 * tile)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#2E86C1")
	mat.roughness = 0.2
	mat.metallic_specular = 0.8
	mi.material_override = mat
	mi.name = "Deniz"
	add_child(mi)
	# rıhtım kenarı
	var edge := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3((width + RING * 2) * tile, 0.6, 0.6)
	edge.mesh = bm
	edge.position = Vector3(width * tile / 2.0, 0.0, height * tile)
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
			add_child(base)
	var xf := place_transform(p.id)
	var depth := 8.0
	var front_z := 4.0
	if p.has("interior"):
		var half_w: float = sz[0] * tile / 2.0 - 0.4
		_interior(p, xf, half_w, depth / 2.0)
	else:
		var b := model("sehir/" + String(p.get("building", "building_A")) + "_withoutBase")
		b.transform = xf * Transform3D(Basis(Vector3.UP, MODEL_FRONT_YAW), Vector3.ZERO)
		b.scale = Vector3.ONE * KIT_SCALE.sehir
		add_child(b)
		var aabb := _world_aabb(b)
		_add_box_collider(aabb.get_center(), aabb.size)
		occluders.append({"node": b, "aabb": aabb})
		front_z = _front_extent(aabb, xf)
		_world_aabb_top = aabb.end.y
	# tabela
	var sign := Label3D.new()
	sign.text = p.get("sign", p.name)
	sign.font_size = 72
	sign.pixel_size = 0.0075
	sign.outline_size = 14
	sign.modulate = Color.WHITE
	sign.outline_modulate = Color(p.get("color", "#333333")).darkened(0.3)
	sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	var top := WALL_HEIGHT + 0.7
	if not p.has("interior"):
		top = minf(_world_aabb_top, 7.0) + 0.6
	sign.position = xf * Vector3(0, top, -(front_z + 0.3))
	sign.no_depth_test = false
	add_child(sign)


## Binanın ön yüzünün yer merkezine uzaklığı (yerel +z yönünde).
func _front_extent(aabb: AABB, xf: Transform3D) -> float:
	var fwd := xf.basis * Vector3(0, 0, -1)
	var best := 0.0
	for i in 8:
		var c := aabb.get_endpoint(i) - xf.origin
		best = maxf(best, c.dot(fwd))
	return best


## Çatısız iç mekân: zemin ve kamerayı kapatırsa saklanan duvarlar. Ön duvarın ortasında kapı.
func _interior(p: Dictionary, xf: Transform3D, half_w: float, half_d: float) -> void:
	var root := Node3D.new()
	root.name = "Ic_" + p.id
	root.transform = xf
	add_child(root)
	# zemin
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#B9A68C") if p.interior == "firin" else Color("#8C97A3")
	floor_mat.roughness = 0.95
	var fl := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(half_w * 2, 0.1, half_d * 2)
	fl.mesh = fm
	fl.position = Vector3(0, 0.02, 0)
	fl.material_override = floor_mat
	root.add_child(fl)
	var walls: Array[Dictionary] = []
	# duvarlar: (merkez, uzunluk, normal) — yerel düzende ön yüz -z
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
			elif (i % 2 == 1) and not front:
				kind = "wall_window_closed"
			var w := model("restoran/" + kind)
			w.scale = Vector3(seg / 4.0, 0.75, 0.75)
			w.position = center + off
			w.rotation.y = atan2(normal.x, normal.z) + PI
			root.add_child(w)
			walls.append({"node": w, "normal": xf.basis * normal})
			var wc := xf * (center + off + Vector3(0, WALL_HEIGHT / 2.0, 0))
			if kind == "wall_doorway":
				# kapı boşluğunun iki yanı
				var side_len := seg * 0.3
				for s in [-1.0, 1.0]:
					var sc: Vector3 = xf * (center + off + along * s * (seg / 2.0 - side_len / 2.0) + Vector3(0, WALL_HEIGHT / 2.0, 0))
					_add_box_collider(sc, _wall_size(along, side_len), xf.basis.get_euler().y)
			else:
				_add_box_collider(wc, _wall_size(along, seg), xf.basis.get_euler().y)
	var aabb := AABB(xf * Vector3(-half_w, 0, -half_d), Vector3.ZERO).expand(xf * Vector3(half_w, WALL_HEIGHT, half_d))
	interiors.append({"place": p.id, "walls": walls, "aabb": aabb.grow(0.3)})
	# içeride yumuşak bir lamba
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.86, 0.65)
	lamp.omni_range = maxf(half_w, half_d) * 1.8
	lamp.light_energy = 0.9
	lamp.position = Vector3(0, 2.6, 0)
	root.add_child(lamp)
	if p.interior == "buro":
		_furnish_buro(root, half_w, half_d)


func _wall_size(along: Vector3, length: float) -> Vector3:
	# yerel eksende: uzunluk boyunca, kalınlık dikine. Çarpışma kutusu yerin dönüşüyle döner.
	if along.x > 0.5:
		return Vector3(length, WALL_HEIGHT, WALL_THICK)
	return Vector3(WALL_THICK, WALL_HEIGHT, length)


## Büronun eşyaları (vaka değişse de büro aynı kalır).
func _furnish_buro(root: Node3D, half_w: float, half_d: float) -> void:
	var items := [
		# Leyla'nın masası (batı)
		["mobilya/table_medium_long", Vector3(-5.5, 0, 1.4), 0.0],
		["mobilya/chair_A", Vector3(-5.5, 0, 0.5), PI],
		["mobilya/lamp_table", Vector3(-4.6, 0.75, 1.5), 0.0],
		["mobilya/book_set", Vector3(-6.4, 0.75, 1.5), 0.0],
		["mobilya/cabinet_medium_decorated", Vector3(-8.2, 0, 2.2), PI / 2.0],
		["mobilya/shelf_B_large_decorated", Vector3(-3.0, 1.3, half_d - 0.25), PI],
		# Selin'in laboratuvarı (doğu)
		["mobilya/table_medium", Vector3(5.6, 0, 1.0), 0.0],
		["mobilya/cabinet_small_decorated", Vector3(8.4, 0, 2.6), -PI / 2.0],
		["mobilya/cabinet_medium", Vector3(8.4, 0, -0.6), -PI / 2.0],
		["mobilya/lamp_standing", Vector3(3.6, 0, 3.0), 0.0],
		# bekleme köşesi
		["mobilya/rug_rectangle_A", Vector3(0.0, 0.02, 0.2), 0.0],
		["mobilya/couch", Vector3(0.0, 0, 2.6), PI],
		["mobilya/table_low", Vector3(0.0, 0, 0.8), 0.0],
		["mobilya/cactus_medium_A", Vector3(-1.9, 0, -3.2), 0.0],
		["mobilya/pictureframe_large_A", Vector3(2.6, 1.7, half_d - 0.2), PI],
	]
	for it in items:
		var m := model(it[0])
		m.position = Vector3(it[1].x, it[1].y, -it[1].z)
		m.rotation.y = it[2]
		root.add_child(m)
