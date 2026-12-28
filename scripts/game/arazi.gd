## Şehrin çevresindeki doğa: kuzeyi saran makilik ve çamlı tepeler, yamaç evleri, tepedeki kale, iki yanda denize inen burunlar.
## Oynanan alanın dışındadır (çarpışması yoktur); ufku kapatır ve şehre bir yer duygusu verir.
extends Node3D

const Gorsel := preload("res://scripts/game/gorsel.gd")
const Batcher := preload("res://scripts/game/batcher.gd")
const YapiDizi := preload("res://scripts/game/yapi_dizi.gd")

## Arazinin şehrin kenarından ne kadar uzağa gittiği ve ızgara aralığı (m)
const UZUNLUK := 640.0
const ARALIK := 20.0

var _gurultu := FastNoiseLite.new()
var _ince := FastNoiseLite.new()
var _en: float
var _boy: float
## Kalenin durduğu tepe (dünya x, z)
var kale: Vector2


func kur(city) -> void:
	_en = city.width * city.tile
	_boy = city.height * city.tile
	kale = Vector2(_en * 0.30, -235.0)
	_gurultu.seed = 7
	_gurultu.frequency = 1.0 / 230.0
	_gurultu.fractal_octaves = 3
	_ince.seed = 11
	_ince.frequency = 1.0 / 48.0
	_ince.fractal_octaves = 2
	_ag()
	_duzlukler(city)
	_agaclar()
	_yamac_evleri()
	city.yapilar.kale(Transform3D(Basis(Vector3.UP, 0.25), Vector3(kale.x, yukseklik(kale.x, kale.y) - 0.6, kale.y)))


## Arazinin yüksekliği. Şehrin kenarında 0, uzaklaştıkça tepeler; güneyde kıyıya doğru alçalıp denizin altına iner.
func yukseklik(x: float, z: float) -> float:
	var kx := maxf(maxf(-10.0 - x, x - _en - 10.0), 0.0)
	var kz := maxf(-10.0 - z, 0.0)
	var d := Vector2(kx, kz).length()
	var n := _gurultu.get_noise_2d(x, z) * 0.5 + 0.5
	var h := smoothstep(4.0, 330.0, d) * (34.0 + 92.0 * n) + smoothstep(0.0, 40.0, d) * (_ince.get_noise_2d(x, z) + 0.35) * 3.4
	# kale tepesi: üstü düz
	h = maxf(h, 62.0 * smoothstep(120.0, 34.0, Vector2(x, z).distance_to(kale)))
	# kıyı: burunların ucu girintili
	var kiyi := _boy + 16.0 + _ince.get_noise_1d(x * 1.7) * 22.0 + kx * 0.10
	var f := clampf((kiyi - z) / 170.0, 0.0, 1.0)
	h *= f * f * (3.0 - 2.0 * f)
	if z > kiyi - 14.0:
		h = minf(h, lerpf(0.0, -4.0, clampf((z - kiyi + 14.0) / 22.0, 0.0, 1.0)))
	return h


func _icinde(x: float, z: float, pay := 0.0) -> bool:
	return x > -10.0 - pay and x < _en + 10.0 + pay and z > -10.0 - pay


func _malzeme() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(Gorsel.GOLGE + "arazi.gdshader")
	m.set_shader_parameter("renk_dizi", load("res://assets/sehir/zemin_renk.webp"))
	m.set_shader_parameter("normal_dizi", load("res://assets/sehir/zemin_normal.webp"))
	m.set_shader_parameter("gurultu", Gorsel.doku("gurultu"))
	return m


func _ag() -> void:
	var x0 := -10.0 - UZUNLUK
	var z0 := -10.0 - UZUNLUK
	var nx := int((_en + 20.0 + UZUNLUK * 2.0) / ARALIK)
	var nz := int((_boy + 10.0 + UZUNLUK + 80.0) / ARALIK)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var ix := PackedInt32Array()
	for j in nz + 1:
		for i in nx + 1:
			var x := x0 + i * ARALIK
			var z := z0 + j * ARALIK
			var h := yukseklik(x, z)
			v.append(Vector3(x, h, z))
			n.append(Vector3(yukseklik(x - 6.0, z) - yukseklik(x + 6.0, z), 12.0, yukseklik(x, z - 6.0) - yukseklik(x, z + 6.0)).normalized())
	for j in nz:
		for i in nx:
			var x := x0 + (i + 0.5) * ARALIK
			var z := z0 + (j + 0.5) * ARALIK
			if _icinde(x, z):
				continue
			var a := j * (nx + 1) + i
			ix.append_array([a, a + 1, a + nx + 2, a, a + nx + 2, a + nx + 1])
	_ekle(v, n, ix, "Tepeler")


## Oynanan alanın kenarındaki zeytinlik karolarının toprağı.
func _duzlukler(city) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var ix := PackedInt32Array()
	for z in range(-1, city.height):
		for x in range(-1, city.width + 1):
			var ic: bool = x >= 0 and z >= 0 and x < city.width
			if (city.cell(x, z) if ic else city._ring_cell(x, z)) != "z":
				continue
			var i := v.size()
			var t: float = city.tile
			v.append_array([Vector3(x * t, 0, z * t), Vector3((x + 1) * t, 0, z * t), Vector3((x + 1) * t, 0, (z + 1) * t), Vector3(x * t, 0, (z + 1) * t)])
			n.append_array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
			ix.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
	_ekle(v, n, ix, "Zeytinlik")


func _ekle(v: PackedVector3Array, n: PackedVector3Array, ix: PackedInt32Array, ad: String) -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, _malzeme())
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = ad
	add_child(mi)


## Uzak ağaç: yaprak dokusunun iki hücresinden üç çapraz kart (6 üçgen). tur 0: geniş yapraklı, 1: çam
func _agac_agi(tur: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hucre := Vector2(0, 0) if tur == 0 else Vector2(1, 1)
	for k in 3:
		var yon := Vector3(cos(k * PI / 3.0), 0, sin(k * PI / 3.0))
		var c := [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]
		for i in [0, 1, 2, 0, 2, 3]:
			var q: Vector2 = c[i]
			st.set_normal((yon * q.x * 0.8 + Vector3.UP * (0.25 + q.y)).normalized())
			st.set_color(Color(0.42 + 0.55 * q.y, 0.35 + 0.15 * k, 0.0))
			st.set_uv((hucre + Vector2(0.10 + 0.80 * (q.x * 0.5 + 0.5), 0.90 - 0.80 * q.y)) / Vector2(4, 2))
			st.add_vertex(yon * q.x * 0.62 + Vector3.UP * (q.y * 1.15 - 0.12))
	var m := st.commit()
	m.surface_set_material(0, Gorsel.agac_yaprak("cinar_b" if tur == 0 else "fistik_cami"))
	return m


## Tepelerdeki ağaçlar: gürültünün yüksek olduğu yerde orman, arada maki.
func _agaclar() -> void:
	var b := Batcher.new()
	b.chunk = 240.0
	var ag := [_agac_agi(0), _agac_agi(1)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in 30000:
		var x := rng.randf_range(-10.0 - UZUNLUK * 0.8, _en + 10.0 + UZUNLUK * 0.8)
		var z := rng.randf_range(-UZUNLUK * 0.8, _boy + 10.0)
		if _icinde(x, z, 3.0) or Vector2(x, z).distance_to(kale) < 46.0:
			continue
		var d := Vector2(maxf(maxf(-x, x - _en), 0.0), maxf(-z, 0.0)).length()
		# yakında sık, uzakta seyrek ama daha iri kümeler
		var s := _ince.get_noise_2d(x * 0.55 + 400.0, z * 0.55)
		if s < -0.22 + d * 0.0003 or rng.randf() > 0.66:
			continue
		var h := yukseklik(x, z)
		if h < 0.4:
			continue
		var olcek := rng.randf_range(3.0, 5.6) * (1.0 + d * 0.0022)
		var tur := 1 if _gurultu.get_noise_2d(x + 900.0, z) > -0.05 else 0
		b.add_mesh(ag[tur], Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(olcek, olcek * rng.randf_range(0.8, 1.15), olcek)), Vector3(x, h - 0.2, z)), false)
	b.flush(self)


## Şehre bakan yamaçlardaki evler: uzak kopyalar, bölge bölge tek ağ.
func _yamac_evleri() -> void:
	var uzaklar := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var turler := ["ev_a", "ev_b", "ev_c", "apt_d", "apt_h", "apt_f", "villa", "apt_i"]
	var dolu: Array[Vector2] = []
	for i in 900:
		if dolu.size() >= 130:
			break
		var p := Vector2(rng.randf_range(-190.0, _en + 190.0), rng.randf_range(-210.0, _boy - 70.0))
		if _icinde(p.x, p.y, 14.0) or p.distance_to(kale) < 95.0 or _gurultu.get_noise_2d(p.x * 1.6, p.y * 1.6 + 300.0) < -0.02:
			continue
		var bos := true
		for q in dolu:
			bos = bos and p.distance_to(q) > 13.5
		if not bos:
			continue
		dolu.append(p)
		# ön yüz (yerel -z) şehrin ortasına bakar; yamaçta alçak kalan köşe toprağa gömülür
		var yon := Vector2(clampf(p.x, 60.0, _en - 60.0), maxf(p.y, 60.0)) - p
		var yaw := roundf(atan2(-yon.x, -yon.y) / (PI / 8.0)) * PI / 8.0
		var alt := INF
		for q in [Vector2(-5, -5), Vector2(5, -5), Vector2(5, 5), Vector2(-5, 5)]:
			alt = minf(alt, yukseklik(p.x + q.x, p.y + q.y))
		var h := absi(hash(p))
		YapiDizi.uzak_ekle(uzaklar, 260.0, turler[h % turler.size()], Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, alt - 0.3, p.y)),
				Color(h % 24, h / 24 % 12, float(h % 991) / 991.0, 0))
	YapiDizi.uzaklari_kur(uzaklar, 260.0, self, 0.0)
