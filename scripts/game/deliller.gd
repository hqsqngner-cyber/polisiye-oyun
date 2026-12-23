## Delillerin ve fırının kendi modelleri: kürek, un lekesi, taban izi, tebeşir çizgisi, sözleşme, telefon, yazar kasa,
## anahtarlık, boyalı kapı kolu, güvenlik kamerası ve taş fırın. Hepsi kodla kurulur; dokuları tools/delil_uret.py üretir.
## Vaka dosyasında "model": "delil/<ad>" ile kullanılır. Yerel eksen: y=0 nesnenin oturduğu yüzey, önü -z.
extends RefCounted

const Gorsel := preload("res://scripts/game/gorsel.gd")
const DOKU := "res://assets/doku/delil/"

static var _mats := {}


static func yap(ad: String) -> Node3D:
	var k := Node3D.new()
	match ad:
		"kurek": _kurek(k)
		"un": _yer_resmi(k, "un", Vector2(2.7, 2.2), 0.012)
		"ayak_izi": _yer_resmi(k, "ayak_izi", Vector2(0.17, 0.38), 0.018)
		"tebesir": _yer_resmi(k, "tebesir", Vector2(2.05, 1.17), 0.014)
		"sozlesme": _sozlesme(k)
		"telefon": _telefon(k)
		"kasa": _kasa(k)
		"paralar": _paralar(k)
		"anahtarlik": _anahtarlik(k)
		"kapi_kolu": _kapi_kolu(k)
		"kamera": _kamera(k)
		"tas_firin": _tas_firin(k)
		_: push_error("Bilinmeyen delil modeli: " + ad)
	return k


# ---------- Parçalar ----------

static func _parca(k: Node3D, ag: Mesh, yer: Vector3, mat: Material, don := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = ag
	mi.position = yer
	mi.rotation = don
	mi.material_override = mat
	k.add_child(mi)
	return mi


static func _kutu(k: Node3D, boy: Vector3, yer: Vector3, mat: Material, don := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = boy
	return _parca(k, b, yer, mat, don)


static func _silindir(k: Node3D, r1: float, r2: float, h: float, yer: Vector3, mat: Material, don := Vector3.ZERO) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r1
	c.bottom_radius = r2
	c.height = h
	c.radial_segments = 16
	c.rings = 1
	return _parca(k, c, yer, mat, don)


static func _resim_mat(ad: String, saydam := false, puruz := 0.9) -> StandardMaterial3D:
	var key := [ad, saydam, puruz]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(DOKU + ad + ".png")
		m.roughness = puruz
		if saydam:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mats[key] = m
	return _mats[key]


## Yerdeki iz ya da leke: zemine serilen saydam resim. Üst üste gelenlerin sırası yüksekliğinden bulunur.
static func _yer_resmi(k: Node3D, ad: String, boy: Vector2, y: float) -> void:
	var q := PlaneMesh.new()
	q.size = boy
	var mi := _parca(k, q, Vector3(0, y, 0), _resim_mat(ad, true))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.sorting_offset = y * 100.0


static func _metal(renk := "#A9AEB2", puruz := 0.35) -> Material:
	return Gorsel.duz(Color(renk), puruz, 0.75)


# ---------- Deliller ----------

## Demir fırın küreği: uzun sap, yassı ağız; ucunda kurumuş koyu leke.
static func _kurek(k: Node3D) -> void:
	var demir := _metal("#7D8286", 0.42)
	_silindir(k, 0.017, 0.017, 1.75, Vector3(0, 0.035, -0.32), _metal("#94999D", 0.3), Vector3(PI / 2.0, 0, 0))
	_silindir(k, 0.024, 0.024, 0.26, Vector3(0, 0.035, -1.10), Gorsel.duz(Color("#5E432C"), 0.85), Vector3(PI / 2.0, 0, 0))
	_kutu(k, Vector3(0.05, 0.03, 0.18), Vector3(0, 0.03, 0.60), demir)
	_kutu(k, Vector3(0.30, 0.012, 0.36), Vector3(0, 0.022, 0.84), demir)
	_silindir(k, 0.15, 0.15, 0.012, Vector3(0, 0.022, 1.02), demir)
	for p in [[Vector3(0.05, 0.029, 1.10), 0.055], [Vector3(0.0, 0.029, 1.06), 0.035], [Vector3(0.09, 0.029, 1.03), 0.02]]:
		_silindir(k, p[1], p[1], 0.003, p[0], Gorsel.duz(Color("#4A1712"), 0.7))


static func _sozlesme(k: Node3D) -> void:
	var q := PlaneMesh.new()
	q.size = Vector2(0.30, 0.40)
	# altında başka kâğıtlar, üstünde imzasız sözleşme ve kırmızı kalem
	for i in 3:
		_kutu(k, Vector3(0.30, 0.003, 0.40), Vector3(0.012 * i, 0.002 + i * 0.003, -0.008 * i), Gorsel.duz(Color("#DDD6C6"), 0.95), Vector3(0, 0.05 * (i - 1), 0))
	_parca(k, q, Vector3(0, 0.0125, 0), _resim_mat("sozlesme"), Vector3(0, 0.08 + PI, 0))
	_silindir(k, 0.006, 0.006, 0.17, Vector3(0.20, 0.008, 0.04), Gorsel.duz(Color("#B3241C"), 0.4), Vector3(PI / 2.0, 0.5, 0))


static func _telefon(k: Node3D) -> void:
	_kutu(k, Vector3(0.105, 0.012, 0.205), Vector3(0, 0.006, 0), Gorsel.duz(Color("#15181C"), 0.3, 0.3))
	var q := PlaneMesh.new()
	q.size = Vector2(0.096, 0.192)
	if not _mats.has("ekran"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("#101418")
		m.emission_enabled = true
		m.emission_texture = load(DOKU + "telefon.png")
		m.emission_energy_multiplier = 1.4
		m.roughness = 0.15
		_mats["ekran"] = m
	_parca(k, q, Vector3(0, 0.0125, 0), _mats["ekran"], Vector3(0, PI, 0))


## Yazar kasa: çekmecesi açık, içinde bozuk paralar.
static func _kasa(k: Node3D) -> void:
	var govde := Gorsel.duz(Color("#3C4248"), 0.45)
	var acik := Gorsel.duz(Color("#C9CCC8"), 0.5)
	_kutu(k, Vector3(0.44, 0.12, 0.40), Vector3(0, 0.06, 0), govde)
	_kutu(k, Vector3(0.40, 0.10, 0.24), Vector3(0, 0.165, 0.05), govde, Vector3(-0.32, 0, 0))
	for x in 5:
		for z in 3:
			_kutu(k, Vector3(0.042, 0.016, 0.042), Vector3(-0.13 + x * 0.056, 0.212 + z * 0.018, -0.02 + z * 0.056), acik if x < 3 else Gorsel.duz(Color("#C0503C") if x == 4 else Color("#D9A441"), 0.5), Vector3(-0.32, 0, 0))
	_silindir(k, 0.016, 0.016, 0.14, Vector3(0.10, 0.29, 0.14), govde)
	_kutu(k, Vector3(0.26, 0.10, 0.04), Vector3(0.02, 0.39, 0.14), govde)
	var ekran := _kutu(k, Vector3(0.21, 0.055, 0.01), Vector3(0.02, 0.39, 0.117), Gorsel.isikli(Color("#7CE0A0"), 0.8))
	ekran.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# açık çekmece (önü -z)
	_kutu(k, Vector3(0.40, 0.012, 0.26), Vector3(0, 0.018, -0.31), govde)
	_kutu(k, Vector3(0.42, 0.10, 0.015), Vector3(0, 0.055, -0.44), acik)
	for i in 4:
		_kutu(k, Vector3(0.008, 0.05, 0.24), Vector3(-0.195 + i * 0.13, 0.045, -0.31), govde)
	for p in [Vector3(-0.13, 0.03, -0.30), Vector3(-0.10, 0.03, -0.36), Vector3(0.0, 0.03, -0.33), Vector3(0.03, 0.03, -0.27)]:
		_silindir(k, 0.02, 0.02, 0.012, p, _metal("#C9A24C", 0.3))
	_kutu(k, Vector3(0.10, 0.012, 0.17), Vector3(0.13, 0.034, -0.31), Gorsel.duz(Color("#7FA08A"), 0.9))


## Yere saçılmış bozuk paralar ve banknotlar.
static func _paralar(k: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var pirinc := _metal("#C9A24C", 0.3)
	var gumus := _metal("#C4C9CD", 0.25)
	for i in 14:
		_silindir(k, 0.022, 0.022, 0.005, Vector3(rng.randf_range(-0.7, 0.7), 0.004, rng.randf_range(-0.28, 0.35)), pirinc if i % 3 else gumus)
	for i in 5:
		_kutu(k, Vector3(0.15, 0.003, 0.07), Vector3(rng.randf_range(-0.6, 0.6), 0.004 + i * 0.001, rng.randf_range(-0.2, 0.3)),
				Gorsel.duz([Color("#7FA08A"), Color("#B08A6A"), Color("#8E86B0")][i % 3], 0.9), Vector3(0, rng.randf() * TAU, 0))


## Halka, üç anahtar ve mavi spor salonu künyesi. Yerde fark edilsin diye gerçeğinden biraz büyük.
static func _anahtarlik(k: Node3D) -> void:
	var pirinc := _metal("#D9B04A", 0.28)
	var celik := _metal("#C4C9CD", 0.25)
	var h := TorusMesh.new()
	h.inner_radius = 0.040
	h.outer_radius = 0.050
	h.rings = 20
	h.ring_segments = 8
	_parca(k, h, Vector3(0, 0.008, 0), celik)
	for i in 3:
		var a := -0.5 + i * 0.55
		var g := Node3D.new()
		g.position = Vector3(sin(a), 0, cos(a)) * 0.045 + Vector3.UP * (0.006 + i * 0.004)
		g.rotation.y = a
		k.add_child(g)
		var m := pirinc if i != 1 else celik
		_silindir(g, 0.028, 0.028, 0.006, Vector3(0, 0, 0.03), m)
		_kutu(g, Vector3(0.013, 0.006, 0.10), Vector3(0, 0, 0.10), m)
		for d in 3:
			_kutu(g, Vector3(0.012, 0.006, 0.010), Vector3(0.010, 0, 0.115 + d * 0.016), m)
	var q := PlaneMesh.new()
	q.size = Vector2(0.17, 0.085)
	_kutu(k, Vector3(0.176, 0.008, 0.091), Vector3(-0.09, 0.006, -0.085), Gorsel.duz(Color("#163A66"), 0.5), Vector3(0, 0.6, 0))
	_parca(k, q, Vector3(-0.09, 0.0108, -0.085), _resim_mat("kunye", false, 0.4), Vector3(0, 0.6 + PI, 0))


## Kapı kolu: rozet, topuz ve üstünde mavi araç boyası lekesi (önü -z: sokak tarafı).
static func _kapi_kolu(k: Node3D) -> void:
	var pirinc := _metal("#C9A35A", 0.3)
	_silindir(k, 0.05, 0.05, 0.014, Vector3.ZERO, pirinc, Vector3(PI / 2.0, 0, 0))
	_silindir(k, 0.013, 0.013, 0.07, Vector3(0, 0, -0.03), pirinc, Vector3(PI / 2.0, 0, 0))
	var s := SphereMesh.new()
	s.radius = 0.038
	s.height = 0.07
	_parca(k, s, Vector3(0, 0, -0.075), pirinc)
	var b := SphereMesh.new()
	b.radius = 0.030
	b.height = 0.058
	_parca(k, b, Vector3(0.010, 0.010, -0.082), Gorsel.duz(Color("#2F63D6"), 0.25))


static func _kamera(k: Node3D) -> void:
	var ak := Gorsel.duz(Color("#D8DCDE"), 0.4)
	_kutu(k, Vector3(0.10, 0.10, 0.03), Vector3(0, 0.12, 0.20), ak)
	_silindir(k, 0.02, 0.02, 0.22, Vector3(0, 0.10, 0.11), ak, Vector3(PI / 2.0, 0, 0))
	var g := Node3D.new()
	g.rotation = Vector3(-0.35, 0.0, 0)
	k.add_child(g)
	_kutu(g, Vector3(0.15, 0.13, 0.34), Vector3(0, 0, -0.05), ak)
	_kutu(g, Vector3(0.19, 0.02, 0.40), Vector3(0, 0.08, -0.08), Gorsel.duz(Color("#AEB4B8"), 0.4))
	_silindir(g, 0.05, 0.05, 0.03, Vector3(0, 0, -0.23), Gorsel.duz(Color("#0E1114"), 0.1), Vector3(PI / 2.0, 0, 0))
	_kutu(g, Vector3(0.018, 0.018, 0.01), Vector3(0.05, 0.045, -0.222), Gorsel.isikli(Color("#FF3B2A"), 3.0))


## Odun ateşli taş fırın: tuğla gövde, kemerli ağız, köz ışığı, davlumbaz ve baca.
static func _tas_firin(k: Node3D) -> void:
	if not _mats.has("tugla"):
		var t := StandardMaterial3D.new()
		t.albedo_texture = Gorsel.doku("tugla")
		t.albedo_color = Color("#B07C62")
		t.uv1_triplanar = true
		t.uv1_scale = Vector3.ONE * 0.5
		t.roughness = 0.92
		_mats["tugla"] = t
		var a := StandardMaterial3D.new()
		a.albedo_texture = load(DOKU + "firin_agzi.png")
		a.emission_enabled = true
		a.emission_texture = load(DOKU + "firin_agzi_isik.png")
		a.emission_energy_multiplier = 1.8
		a.roughness = 0.9
		_mats["agiz"] = a
	var w := 1.9
	var d := 1.45
	_kutu(k, Vector3(w, 1.9, d), Vector3(0, 0.95, 0), _mats["tugla"])
	var q := QuadMesh.new()
	q.size = Vector2(w, 1.9)
	_parca(k, q, Vector3(0, 0.95, -d / 2.0 - 0.004), _mats["agiz"], Vector3(0, PI, 0))
	_kutu(k, Vector3(w + 0.14, 0.09, d + 0.14), Vector3(0, 1.94, 0), Gorsel.duz(Color("#8D8478"), 0.9))
	_kutu(k, Vector3(1.36, 0.07, 0.22), Vector3(0, 0.42, -d / 2.0 - 0.09), Gorsel.duz(Color("#77706A"), 0.85))
	_kutu(k, Vector3(0.62, 0.95, 0.55), Vector3(0, 2.44, 0.2), _mats["tugla"])
	var l := OmniLight3D.new()
	l.light_color = Color("#FF8A3C")
	l.light_energy = 1.3
	l.omni_range = 3.2
	l.omni_attenuation = 1.3
	l.position = Vector3(0, 0.85, -d / 2.0 - 0.45)
	k.add_child(l)
	var hale := Gorsel.isik_lekesi(Vector2(2.4, 2.0), Color("#FF8A3C"), 0.35, true)
	hale.position = Vector3(0, 0.02, -d / 2.0 - 0.9)
	k.add_child(hale)
