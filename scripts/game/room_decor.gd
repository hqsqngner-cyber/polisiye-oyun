## Odaların görünüşü: her oda türünün duvar, zemin ve ışık stili ile oynanışı etkilemeyen süsleri
## (çarpışmaları yoktur; yolu kapatmayacak yerlere, duvar diplerine ve masaların üstüne konur).
extends RefCounted

const Gorsel := preload("res://scripts/game/gorsel.gd")

## alt/ust: duvarın alt ve üst bölümü; isik: tavan ışığı; dolgu: genel dolgu ışığı
const STYLES := {
	"firin": {"ad": "firin", "alt_doku": "fayans", "alt_renk": "#C9C2B0", "alt_olcek": 1.3, "ust_doku": "siva", "ust_renk": "#D2B98E",
		"cerceve": "#8A6848", "zemin_doku": "fayans", "zemin_a": "#B09A7C", "zemin_b": "#7E5241", "dama": 0.5, "zemin_olcek": 2.0,
		"isik": "#FFD09A", "isik_guc": 1.7, "dolgu": "#C9B8A6", "dolgu_guc": 0.62},
	"ofis": {"ad": "ofis", "alt_doku": "parke", "alt_renk": "#7A6048", "alt_olcek": 1.6, "ust_doku": "siva", "ust_renk": "#9CAAA6",
		"cerceve": "#CFC8B8", "zemin_doku": "parke", "zemin_a": "#8A6847", "zemin_olcek": 2.4,
		"isik": "#FFE0B5", "isik_guc": 1.6, "dolgu": "#B8BCC2", "dolgu_guc": 0.60},
	"sorgu": {"ad": "sorgu", "alt_doku": "siva", "alt_renk": "#2F4246", "alt_olcek": 2.0, "ust_doku": "siva", "ust_renk": "#5F7073",
		"cerceve": "#3C4448", "zemin_doku": "siva", "zemin_a": "#5A5E60", "zemin_olcek": 3.0, "parlaklik": 0.7,
		"isik": "#FFE9C4", "isik_guc": 2.6, "dolgu": "#6F8794", "dolgu_guc": 0.34},
	"savci": {"ad": "savci", "alt_doku": "parke", "alt_renk": "#5C3B27", "alt_olcek": 1.6, "ust_doku": "siva", "ust_renk": "#556A5C",
		"cerceve": "#B99A62", "zemin_doku": "parke", "zemin_a": "#6E4A30", "zemin_olcek": 2.0, "parlaklik": 0.7,
		"isik": "#FFD39C", "isik_guc": 1.6, "dolgu": "#B3A999", "dolgu_guc": 0.55},
	"lab": {"ad": "lab", "alt_doku": "fayans", "alt_renk": "#A9C0C0", "alt_olcek": 1.2, "ust_doku": "siva", "ust_renk": "#C3CECC",
		"cerceve": "#8FA0A4", "zemin_doku": "fayans", "zemin_a": "#A7B4B6", "zemin_b": "#8C9CA0", "dama": 1.0, "zemin_olcek": 2.0, "parlaklik": 0.7,
		"isik": "#DCEBFF", "isik_guc": 1.6, "dolgu": "#A9BAC6", "dolgu_guc": 0.62},
}


## Pencereden içeri düşen gün ışığı: duvardaki pencereden zemine inen hüzme ve yerdeki aydınlık.
static func window_light(at: Vector3, normal: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = atan2(-normal.x, -normal.z)  # yerel +z odanın içine bakar
	var patch := Gorsel.pencere_isigi(Vector2(1.5, 2.2), 1, 0.22)
	patch.position = Vector3(0, 0.015, 2.3)
	root.add_child(patch)
	var shaft := Gorsel.pencere_isigi(Vector2(1.6, 3.1), 2, 0.10)
	shaft.position = Vector3(0, 1.15, 1.25)
	shaft.rotation.x = 0.72
	root.add_child(shaft)
	return root


static func decorate(city, kind: String, root: Node3D, hw: float, hd: float, style: Dictionary) -> void:
	_lights(kind, root, hw, hd, style)
	var back := -hd  # yerel -z: kapının olduğu ön duvar; +z: arka duvar
	match kind:
		"firin": _bakery(root, hw, hd)
		"ofis": _office(city, root, hw, hd)
		"sorgu": _interrogation(root, hw, hd)
		"savci": _prosecutor(root, hw, hd)
		"lab": _lab(root, hw, hd)


static func _lights(kind: String, root: Node3D, hw: float, hd: float, style: Dictionary) -> void:
	var main := OmniLight3D.new()
	main.light_color = Color(style.isik)
	main.light_energy = style.isik_guc
	main.omni_range = maxf(hw, hd) * 2.3
	main.omni_attenuation = 0.8
	main.shadow_enabled = true
	main.shadow_blur = 2.2
	main.shadow_opacity = 0.75
	main.position = Vector3(0, 2.75, 0)
	root.add_child(main)
	if kind == "sorgu":
		# masanın üstünde asılı lamba: ışık masada toplanır, köşeler karanlık kalır
		main.position = Vector3(0, 2.25, 0.4)
		main.omni_range = 5.2
		main.omni_attenuation = 1.3
		var shade := CylinderMesh.new()
		shade.top_radius = 0.05
		shade.bottom_radius = 0.27
		shade.height = 0.20
		_mesh(root, shade, Vector3(0, 2.42, 0.4), Gorsel.duz(Color("#1E2A2C"), 0.5), false)
		var bulb := SphereMesh.new()
		bulb.radius = 0.09
		bulb.height = 0.16
		_mesh(root, bulb, Vector3(0, 2.30, 0.4), Gorsel.isikli(Color("#FFE7BE"), 3.0), false)
		_box(root, Vector3(0.02, 0.9, 0.02), Vector3(0, 2.95, 0.4), Color("#15181A"))
		var pool := Gorsel.isik_lekesi(Vector2(4.6, 4.6), Color(style.isik), 0.10, true)
		pool.position = Vector3(0, 0.02, 0.4)
		root.add_child(pool)


static func _mesh(root: Node3D, mesh: Mesh, pos: Vector3, mat: Material, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


static var _unit_box: BoxMesh


static func _box(root: Node3D, size: Vector3, pos: Vector3, color: Color, rough := 0.8, yaw := 0.0) -> MeshInstance3D:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	var mi := _mesh(root, _unit_box, pos, Gorsel.duz(color, rough))
	mi.scale = size
	mi.rotation.y = yaw
	return mi


static func _cyl(root: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, color: Color, rough := 0.7) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = 14
	return _mesh(root, c, pos, Gorsel.duz(color, rough))


## Duvarda ya da masada ışıklı yüzey (ekran).
static func _screen(root: Node3D, pos: Vector3, yaw: float) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = yaw
	root.add_child(g)
	_box(g, Vector3(0.66, 0.42, 0.04), Vector3(0, 0.36, 0), Color("#1B1E22"), 0.4)
	_box(g, Vector3(0.08, 0.16, 0.06), Vector3(0, 0.09, -0.02), Color("#1B1E22"), 0.4)
	_box(g, Vector3(0.30, 0.02, 0.20), Vector3(0, 0.01, -0.02), Color("#1B1E22"), 0.4)
	var s := _box(g, Vector3(0.60, 0.36, 0.01), Vector3(0, 0.36, 0.025), Color.BLACK)
	s.material_override = Gorsel.isikli(Color("#5E9FC2"), 0.9)
	_box(g, Vector3(0.46, 0.025, 0.16), Vector3(0, 0.015, 0.32), Color("#2A2E33"), 0.5)


static func _papers(root: Node3D, pos: Vector3, count: int, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in count:
		_box(root, Vector3(0.21, 0.008, 0.30), pos + Vector3(rng.randf_range(-0.25, 0.25), i * 0.009, rng.randf_range(-0.15, 0.15)),
				Color("#E9E4D6").darkened(rng.randf() * 0.12), 0.95, rng.randf_range(-0.6, 0.6))


static func _filing_cabinet(root: Node3D, pos: Vector3, yaw: float, color := Color("#5C6A70")) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = yaw
	root.add_child(g)
	_box(g, Vector3(0.62, 1.45, 0.55), Vector3(0, 0.725, 0), color, 0.5)
	for i in 4:
		_box(g, Vector3(0.56, 0.31, 0.02), Vector3(0, 0.22 + i * 0.345, 0.28), color.lightened(0.10), 0.45)
		_box(g, Vector3(0.16, 0.03, 0.03), Vector3(0, 0.28 + i * 0.345, 0.30), Color("#C9CDD0"), 0.3)


static func _wall_clock(root: Node3D, pos: Vector3) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation.x = -PI / 2.0
	root.add_child(g)
	_cyl(g, 0.24, 0.24, 0.05, Vector3.ZERO, Color("#2B2F33"))
	_cyl(g, 0.205, 0.205, 0.056, Vector3.ZERO, Color("#EFEADD"))
	_box(g, Vector3(0.02, 0.062, 0.15), Vector3(0, 0, -0.06), Color("#1C1C1C"))
	_box(g, Vector3(0.11, 0.062, 0.02), Vector3(0.05, 0, 0), Color("#1C1C1C"))


static func _bakery(root: Node3D, hw: float, hd: float) -> void:
	# un çuvalları (köşede) ve arka duvarda ekmek rafları
	for p in [Vector3(-hw + 0.55, 0.32, -hd + 1.5), Vector3(-hw + 0.6, 0.32, -hd + 2.2), Vector3(-hw + 0.55, 0.78, -hd + 1.85)]:
		var s := SphereMesh.new()
		s.radius = 0.36
		s.height = 0.66
		s.radial_segments = 12
		s.rings = 6
		_mesh(root, s, p, Gorsel.duz(Color("#D6C7A6"), 0.95)).scale = Vector3(1.0, 0.95, 1.05)
	for y in [1.75, 2.25]:
		_box(root, Vector3(2.6, 0.06, 0.34), Vector3(hw - 2.3, y, hd - 0.32), Color("#6E4E34"), 0.85)
		for i in 6:
			var loaf := CapsuleMesh.new()
			loaf.radius = 0.09
			loaf.height = 0.38
			loaf.radial_segments = 10
			loaf.rings = 3
			var l := _mesh(root, loaf, Vector3(hw - 3.4 + i * 0.43, y + 0.11, hd - 0.34), Gorsel.duz(Color("#B5753A").lightened(0.06 * (i % 3)), 0.8))
			l.rotation = Vector3(PI / 2.0, 0.25 * (i % 2), 0)
	_wall_clock(root, Vector3(-1.9, 2.35, hd - 0.22))


static func _office(city, root: Node3D, hw: float, hd: float) -> void:
	_screen(root, Vector3(-3.9, 0.75, 1.55), PI)
	_papers(root, Vector3(-3.1, 0.76, 1.45), 5, 3)
	_screen(root, Vector3(2.6, 0.75, 1.55), PI)
	_papers(root, Vector3(3.3, 0.76, 1.35), 4, 8)
	for i in 2:
		_filing_cabinet(root, Vector3(hw - 0.5, 0, 2.35 + i * 0.68), -PI / 2.0, Color("#56656B") if i != 1 else Color("#6A6F66"))
	_wall_clock(root, Vector3(3.2, 2.45, hd - 0.22))
	# duvarda şehir haritası (gerçek şehir planından çizilir)
	var q := QuadMesh.new()
	q.size = Vector2(2.3, 1.32)
	var m := StandardMaterial3D.new()
	m.albedo_texture = city_map_texture(city)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.9
	var map := _mesh(root, q, Vector3(-4.5, 1.95, hd - 0.21), m)
	map.rotation.y = PI
	_box(root, Vector3(2.42, 1.44, 0.03), Vector3(-4.5, 1.95, hd - 0.19), Color("#5A4634"), 0.7)
	_cyl(root, 0.16, 0.12, 0.34, Vector3(-2.2, 0.17, 2.4), Color("#3D4549"))


## Kıyıkent'in plan çizimi: duvardaki harita için küçük bir doku.
static func city_map_texture(city) -> ImageTexture:
	var s := 12
	var img := Image.create(city.width * s, (city.height + 1) * s, true, Image.FORMAT_RGB8)
	img.fill(Color("#D9CDB2"))
	for z in city.height:
		for x in city.width:
			var c: String = city.cell(x, z)
			var r := Rect2i(x * s, z * s, s, s)
			if c == "#":
				img.fill_rect(r, Color("#F1E9D6"))
			elif c == "g":
				img.fill_rect(r.grow(-1), Color("#9DB07C"))
			elif c != ".":
				img.fill_rect(r.grow(-2), Color("#B49E7E") if c == "b" else Color("#A6483C"))
	img.fill_rect(Rect2i(0, city.height * s, city.width * s, s), Color("#7FA6B2"))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _interrogation(root: Node3D, hw: float, hd: float) -> void:
	# kayıt cihazı, bardak, dosya; köşede güvenlik kamerası
	_box(root, Vector3(0.30, 0.07, 0.20), Vector3(-0.42, 0.80, 0.42), Color("#24282B"), 0.4)
	var led := _box(root, Vector3(0.025, 0.02, 0.025), Vector3(-0.33, 0.845, 0.36), Color.RED)
	led.material_override = Gorsel.isikli(Color("#FF3B2A"), 3.0)
	_cyl(root, 0.045, 0.035, 0.11, Vector3(-0.15, 0.82, 0.72), Color("#D9DEE0"), 0.2)
	_box(root, Vector3(0.24, 0.015, 0.32), Vector3(0.12, 0.775, 0.18), Color("#B99A62"), 0.9, 0.2)
	var cam := Node3D.new()
	cam.position = Vector3(-hw + 0.45, 2.65, hd - 0.45)
	cam.rotation = Vector3(0.45, 2.36, 0)
	root.add_child(cam)
	_box(cam, Vector3(0.16, 0.14, 0.34), Vector3.ZERO, Color("#C7CCCE"), 0.4)
	_box(cam, Vector3(0.10, 0.10, 0.04), Vector3(0, 0, 0.18), Color("#101214"), 0.1)
	var l2 := _box(cam, Vector3(0.02, 0.02, 0.02), Vector3(0.06, 0.05, 0.18), Color.RED)
	l2.material_override = Gorsel.isikli(Color("#FF3B2A"), 3.0)


static func _prosecutor(root: Node3D, hw: float, hd: float) -> void:
	_papers(root, Vector3(-0.55, 0.76, 1.25), 6, 5)
	_screen(root, Vector3(0.05, 0.75, 1.55), PI)
	for i in 5:
		_box(root, Vector3(0.24, 0.05, 0.32), Vector3(-0.95, 0.78 + i * 0.05, 1.45), [Color("#7A2E2A"), Color("#2F4A5C"), Color("#8A7440"), Color("#3E5A44"), Color("#6A4A32")][i], 0.85, 0.08 * (i % 3))
	_filing_cabinet(root, Vector3(-hw + 0.5, 0, 0.6), PI / 2.0, Color("#6A4A34"))
	# adalet terazisi (rafta değil, dolabın üstünde)
	var g := Node3D.new()
	g.position = Vector3(-hw + 0.5, 1.45, 0.6)
	g.rotation.y = PI / 2.0
	root.add_child(g)
	var brass := Color("#B8924A")
	_cyl(g, 0.02, 0.09, 0.04, Vector3(0, 0.02, 0), brass, 0.35)
	_cyl(g, 0.015, 0.015, 0.42, Vector3(0, 0.23, 0), brass, 0.35)
	_box(g, Vector3(0.40, 0.02, 0.02), Vector3(0, 0.42, 0), brass, 0.35)
	for s in [-1.0, 1.0]:
		_box(g, Vector3(0.008, 0.16, 0.008), Vector3(0.19 * s, 0.34, 0), brass, 0.35)
		_cyl(g, 0.075, 0.03, 0.03, Vector3(0.19 * s, 0.25, 0), brass, 0.35)


static func _lab(root: Node3D, hw: float, hd: float) -> void:
	# soğuk hava dolabı kapakları (arka duvar)
	for ix in 3:
		for iy in 2:
			var p := Vector3(hw - 1.1 - ix * 0.98, 0.55 + iy * 0.92, hd - 0.42)
			_box(root, Vector3(0.96, 0.90, 0.5), p, Color("#8E9BA0"), 0.35)
			_box(root, Vector3(0.86, 0.80, 0.04), p + Vector3(0, 0, -0.26), Color("#B4C0C4"), 0.3)
			_box(root, Vector3(0.22, 0.04, 0.05), p + Vector3(0.2, 0, -0.30), Color("#4A555A"), 0.3)
	# mikroskop, şişeler, ekran
	_screen(root, Vector3(-3.0, 0.75, 1.75), PI)
	var g := Node3D.new()
	g.position = Vector3(-2.2, 0.75, 1.55)
	root.add_child(g)
	_box(g, Vector3(0.20, 0.03, 0.26), Vector3(0, 0.015, 0), Color("#D7DCDD"), 0.4)
	_box(g, Vector3(0.06, 0.32, 0.06), Vector3(0, 0.17, 0.09), Color("#D7DCDD"), 0.4)
	_cyl(g, 0.035, 0.035, 0.24, Vector3(0, 0.30, -0.02), Color("#22272A"), 0.3).rotation.x = -0.35
	for i in 4:
		_cyl(root, 0.035, 0.045, 0.16, Vector3(-hw + 0.45, 1.02, -0.6 + i * 0.16), [Color("#4E8FA3"), Color("#A3574E"), Color("#C2A24C"), Color("#6D9A63")][i], 0.15)
	_box(root, Vector3(0.55, 0.92, 1.5), Vector3(-hw + 0.45, 0.46, -0.4), Color("#A9B5B9"), 0.4)
