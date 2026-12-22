## Şehrin süsleri (oynanışa etkisi yok, çarpışması yok): çatılar, trafik ışıkları, park otları, rıhtım
## korkuluğu ve ışık zinciri, balıkçı tekneleri, deniz feneri, olay yeri şeridi. Hepsi kodla kurulur.
extends Node3D

const Gorsel := preload("res://scripts/game/gorsel.gd")

var city
var _box := BoxMesh.new()
var _boats: Array[Node3D] = []
var _beam: Node3D
var _t := 0.0


func setup() -> void:
	_parks()
	_traffic_lights()
	_seafront()
	_boats_and_lighthouse()


func _process(delta: float) -> void:
	_t += delta
	for i in _boats.size():
		var b := _boats[i]
		b.position.y = -1.0 + sin(_t * 0.9 + i * 2.1) * 0.09
		b.rotation.x = sin(_t * 0.8 + i * 1.7) * 0.03
		b.rotation.z = sin(_t * 1.1 + i) * 0.05
	if _beam:
		_beam.rotation.y = _t * 0.7


func _put(size: Vector3, xf: Transform3D, color: Color, rough := 0.85, shadow := true, range_end := 0.0) -> void:
	city.batch.add_mesh(city.batch.mesh_with(_box, Gorsel.duz(color, rough)), xf * Transform3D(Basis.from_scale(size), Vector3.ZERO), shadow, range_end)


## Çatı eşyaları: baca, su deposu, klima dış ünitesi, anten. Binanın konumundan seçilir.
func roof(aabb: AABB) -> void:
	var c := aabb.get_center()
	var h := int(absf(c.x * 7.0 + c.z * 13.0)) % 12
	var top := aabb.end.y - 0.25
	var at := func(x: float, y: float, z: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(c.x + x, top + y, c.z + z))
	if h % 3 != 2:
		_put(Vector3(0.55, 1.1, 0.55), at.call(-1.7, 0.55, 1.4 if h % 2 == 0 else -1.5), Color("#7A4A3A"), 0.95, true, 130.0)
		_put(Vector3(0.70, 0.14, 0.70), at.call(-1.7, 1.12, 1.4 if h % 2 == 0 else -1.5), Color("#B9B2A6"), 0.9, true, 130.0)
	if h % 4 == 1:
		var w: Node3D = city.model("sehir/watertower")
		w.transform = at.call(1.2, 0.0, 0.8) * Transform3D(Basis.from_scale(Vector3.ONE * 3.2), Vector3.ZERO)
		city.batch.add_model(w, true, 150.0)
	elif h % 4 == 3:
		_put(Vector3(1.0, 0.7, 0.5), at.call(1.3, 0.35, -1.0), Color("#C9CBC8"), 0.6, true, 110.0)
		_put(Vector3(1.0, 0.7, 0.5), at.call(1.3, 0.35, 0.4), Color("#B8BBB9"), 0.6, true, 110.0)
	elif h % 4 == 2:
		# güneş enerjisi: su deposu ve eğik panel
		city.batch.add_mesh(city.yapilar.gunes_enerjisi_agi(), at.call(0.9, 0.12, 0.4), true, 130.0)
	elif h % 4 == 0:
		_put(Vector3(0.05, 2.2, 0.05), at.call(1.6, 1.1, 1.2), Color("#5D6166"), 0.5, false, 90.0)
		for i in 3:
			_put(Vector3(1.0 - i * 0.22, 0.035, 0.035), at.call(1.6, 1.4 + i * 0.32, 1.2), Color("#5D6166"), 0.5, false, 90.0)


## Parklarda ot kümeleri ve kır çiçekleri.
func _parks() -> void:
	var tuft := _tuft_mesh()
	var grass: Mesh = city.batch.mesh_with(tuft, Gorsel.yaprak(Color("#3B4D20"), Color("#8E9A45"), 0.5, 0.05, 0.9))
	var flower := SphereMesh.new()
	flower.radius = 0.055
	flower.height = 0.07
	flower.radial_segments = 6
	flower.rings = 3
	var colors := [Color("#E8DFC8"), Color("#D9A441"), Color("#B4566B")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for z in city.height:
		for x in city.width:
			if city.cell(x, z) != "g":
				continue
			var c: Vector3 = city.tile_center(x, z)
			for i in 55:
				var p := c + Vector3(rng.randf_range(-3.9, 3.9), 0.05, rng.randf_range(-3.9, 3.9))
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.25))
				city.batch.add_mesh(grass, Transform3D(b, p), false, 45.0)
				if i % 7 == 0:
					city.batch.add_mesh(city.batch.mesh_with(flower, Gorsel.duz(colors[rng.randi() % 3], 0.8)),
							Transform3D(Basis.IDENTITY, p + Vector3(0.1, 0.22, 0.05)), false, 40.0)


## Beş ince yapraktan bir ot kümesi.
func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var a := i * TAU / 5.0
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x) * 0.035
		var foot := d * 0.05
		st.set_normal((Vector3.UP + d * 0.4).normalized())
		for v in [foot - s, foot + s, d * 0.16 + Vector3.UP * (0.30 + 0.05 * (i % 3))]:
			st.add_vertex(v)
	return st.commit()


## Kavşakların karşılıklı iki köşesinde trafik ışığı.
func _traffic_lights() -> void:
	for z in city.height:
		for x in city.width:
			if not city.is_road(x, z) or not city.is_road(x - 1, z) or not city.is_road(x + 1, z) or not city.is_road(x, z - 1) or not city.is_road(x, z + 1):
				continue
			for s in [-1.0, 1.0]:
				var t: Node3D = city.model("sehir/trafficlight_A")
				t.position = city.tile_center(x, z) + Vector3(5.6 * s, 0, 5.6 * s)
				t.rotation.y = 0.0 if s > 0 else PI
				city.batch.add_model(t, true, 100.0)


## Rıhtım: korkuluk, babalar ve direkler arasında ışık zinciri.
func _seafront() -> void:
	var z: float = city.height * city.tile - 0.35
	var w: float = city.width * city.tile
	var steel := Color("#3D454C")
	var x := 1.25
	while x < w:
		_put(Vector3(0.07, 1.0, 0.07), Transform3D(Basis.IDENTITY, Vector3(x, 0.5, z)), steel, 0.5, true, 90.0)
		for y in [0.55, 1.0]:
			_put(Vector3(2.5, 0.05, 0.05), Transform3D(Basis.IDENTITY, Vector3(x + 1.25, y, z)), steel, 0.5, true, 90.0)
		x += 2.5
	var bulb := SphereMesh.new()
	bulb.radius = 0.09
	bulb.height = 0.18
	bulb.radial_segments = 8
	bulb.rings = 4
	var bulb_mesh: Mesh = city.batch.mesh_with(bulb, city.lamp_material)
	var wire := Color("#22262B")
	for i in range(0, city.width):
		var px := i * 10.0 + 5.0
		var pz := z - 1.6
		_put(Vector3(0.10, 3.9, 0.10), Transform3D(Basis.IDENTITY, Vector3(px, 1.95, pz)), steel, 0.6, true, 130.0)
		if i == city.width - 1:
			break
		var prev := Vector3(px, 3.85, pz)
		for k in range(1, 9):
			var u := k / 8.0
			var p := Vector3(px + 10.0 * u, 3.85 - sin(u * PI) * 0.85, pz)
			var d := p - prev
			_put(Vector3(d.length(), 0.025, 0.025), Transform3D(Basis(Vector3.BACK, atan2(d.y, d.x)), (p + prev) * 0.5), wire, 0.9, false, 80.0)
			if k < 8:
				city.batch.add_mesh(bulb_mesh, Transform3D(Basis.IDENTITY, p + Vector3.DOWN * 0.1), false, 160.0)
			prev = p


func _boats_and_lighthouse() -> void:
	var shore: float = city.height * city.tile
	var hulls := [[62.0, 5.0, "#2F6E86", 0.15], [142.0, 6.5, "#A8432F", PI - 0.2], [201.0, 13.0, "#D8D2C2", 0.6], [285.0, 5.5, "#3E7A55", 0.1],
			[336.0, 8.0, "#2F6E86", PI / 2.0], [354.5, 11.0, "#C2973A", -PI / 2.0], [338.5, 17.0, "#A8432F", PI / 2.0 + 0.1], [395.0, 9.0, "#D8D2C2", 0.4]]
	for h in hulls:
		var b := _boat(Color(h[2]))
		b.position = Vector3(h[0], -1.0, shore + h[1])
		b.rotation.y = h[3]
		add_child(b)
		_boats.append(b)
	# fener: kayalık üstünde kırmızı-beyaz kule; gece hüzmesi döner
	var root := Node3D.new()
	root.name = "Fener"
	root.position = Vector3(262.0, -1.2, shore + 82.0)
	add_child(root)
	var rock := SphereMesh.new()
	rock.radius = 9.0
	rock.height = 6.0
	rock.radial_segments = 9
	rock.rings = 4
	_mesh(root, rock, Vector3(0, 0, 0), Gorsel.duz(Color("#6B655C"), 0.95))
	for i in 5:
		var c := CylinderMesh.new()
		c.bottom_radius = 2.1 - i * 0.22
		c.top_radius = 2.1 - (i + 1) * 0.22
		c.height = 3.0
		c.radial_segments = 14
		_mesh(root, c, Vector3(0, 4.0 + i * 3.0, 0), Gorsel.duz(Color("#E9E3D6") if i % 2 == 0 else Color("#A83A2E"), 0.8))
	var deck := CylinderMesh.new()
	deck.bottom_radius = 1.6
	deck.top_radius = 1.6
	deck.height = 0.3
	_mesh(root, deck, Vector3(0, 17.6, 0), Gorsel.duz(Color("#30353B"), 0.6))
	var glass := CylinderMesh.new()
	glass.bottom_radius = 0.8
	glass.top_radius = 0.8
	glass.height = 1.6
	_mesh(root, glass, Vector3(0, 18.5, 0), city.lamp_material)
	var cap := CylinderMesh.new()
	cap.bottom_radius = 1.2
	cap.top_radius = 0.05
	cap.height = 1.1
	_mesh(root, cap, Vector3(0, 19.8, 0), Gorsel.duz(Color("#A83A2E"), 0.7))
	var halo := Gorsel.hale(13.0, Color(1.0, 0.80, 0.50), 0.8)
	halo.position = Vector3(0, 18.5, 0)
	root.add_child(halo)
	_beam = Node3D.new()
	_beam.position = Vector3(0, 18.5, 0)
	root.add_child(_beam)
	for s in 2:
		var ray := Gorsel.isik_lekesi(Vector2(16, 80), Color(1.0, 0.86, 0.60), 0.30, false, true)
		var arm := Node3D.new()
		arm.rotation.y = s * PI
		ray.position = Vector3(0, 0, 40.0)
		arm.add_child(ray)
		_beam.add_child(arm)


func _mesh(root: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	root.add_child(mi)
	return mi


## Küçük balıkçı teknesi: kesitlerden örülen gövde, kamara, direk.
func _boat(color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Tekne"
	_mesh(root, _hull(), Vector3.ZERO, Gorsel.duz(color, 0.6))
	_mesh(root, _box, Vector3(-0.1, 0.62, 0), Gorsel.duz(Color("#8A6A48"), 0.9)).scale = Vector3(3.6, 0.06, 1.35)
	_mesh(root, _box, Vector3(-0.7, 1.2, 0), Gorsel.duz(Color("#E9E3D6"), 0.7)).scale = Vector3(1.3, 1.1, 1.0)
	_mesh(root, _box, Vector3(-0.7, 1.35, 0), Gorsel.duz(Color("#24313A"), 0.15)).scale = Vector3(1.34, 0.36, 1.04)
	_mesh(root, _box, Vector3(-0.7, 1.8, 0), Gorsel.duz(color.darkened(0.15), 0.7)).scale = Vector3(1.6, 0.1, 1.2)
	_mesh(root, _box, Vector3(0.7, 1.7, 0), Gorsel.duz(Color("#6B4A30"), 0.9)).scale = Vector3(0.08, 2.4, 0.08)
	return root


func _hull() -> ArrayMesh:
	# kesit: [x, yarı genişlik, üst kenar yüksekliği, omurga derinliği]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var secs := [[-2.4, 0.72, 0.85, -0.10], [-1.2, 0.95, 0.75, -0.30], [0.4, 0.95, 0.80, -0.30], [1.7, 0.60, 1.00, -0.15], [2.7, 0.04, 1.25, 0.35]]
	var ring := func(s: Array) -> PackedVector3Array:
		return PackedVector3Array([Vector3(s[0], s[2], -s[1]), Vector3(s[0], s[3] + 0.18, -s[1] * 0.72), Vector3(s[0], s[3], 0),
				Vector3(s[0], s[3] + 0.18, s[1] * 0.72), Vector3(s[0], s[2], s[1])])
	for i in secs.size() - 1:
		var a: PackedVector3Array = ring.call(secs[i])
		var b: PackedVector3Array = ring.call(secs[i + 1])
		for k in 4:
			for v in [a[k], b[k], b[k + 1], a[k], b[k + 1], a[k + 1]]:
				st.add_vertex(v)
	var t: PackedVector3Array = ring.call(secs[0])
	for k in range(1, 4):
		for v in [t[0], t[k], t[k + 1]]:
			st.add_vertex(v)
	st.generate_normals()
	var m := st.commit()
	return m


## Olay yeri şeridi: yerin önünde, kapıya geçit bırakacak biçimde.
func crime_scene(place_id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "OlayYeriSeridi"
	root.transform = city.place_transform(place_id)
	add_child(root)
	var front: float = city.places[place_id].get("front_z", 3.2)
	var z := -(front + 1.35)
	var pts := [Vector3(-3.4, 0, -(front - 0.1)), Vector3(-3.4, 0, z), Vector3(-1.25, 0, z), Vector3(1.25, 0, z), Vector3(3.4, 0, z), Vector3(3.4, 0, -(front - 0.1))]
	for p in pts.slice(1, 5):
		var pole := CylinderMesh.new()
		pole.top_radius = 0.035
		pole.bottom_radius = 0.035
		pole.height = 1.05
		pole.radial_segments = 8
		_mesh(root, pole, p + Vector3.UP * 0.52, Gorsel.duz(Color("#D8D5CC"), 0.5))
		var foot := CylinderMesh.new()
		foot.top_radius = 0.16
		foot.bottom_radius = 0.2
		foot.height = 0.06
		foot.radial_segments = 12
		_mesh(root, foot, p + Vector3.UP * 0.03, Gorsel.duz(Color("#2A2D31"), 0.7))
	for i in [0, 1, 3, 4]:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var tape := Gorsel.serit(a.distance_to(b))
		tape.position = (a + b) * 0.5 + Vector3.UP * 0.93
		tape.rotation.y = atan2(-(b.z - a.z), b.x - a.x)
		root.add_child(tape)
		if absf(a.z - b.z) < 0.1:
			var lbl := Label3D.new()
			lbl.text = "OLAY YERİ  •  GİRMEK YASAKTIR"
			lbl.font_size = 40
			lbl.pixel_size = 0.0024
			lbl.outline_size = 0
			lbl.modulate = Color("#161616")
			lbl.position = tape.position + Vector3(0, -0.045, -0.05)
			lbl.rotation.y = PI
			root.add_child(lbl)
	return root
