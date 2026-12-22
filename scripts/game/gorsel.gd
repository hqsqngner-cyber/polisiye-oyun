## Görsel yardımcılar: yüzey malzemeleri (doku ve gölgelendiriciler), temas gölgeleri, ışık lekeleri, yağmur.
## Malzemeler önbellekte tutulur; aynı malzemeyi kullanan nesneler birlikte çizilir (mobilde önemli).
extends RefCounted

const GOLGE := "res://scripts/game/golge/"
const DOKU := "res://assets/doku/"

static var _mats := {}
static var _quad_leke: PlaneMesh


static func doku(ad: String) -> Texture2D:
	return load(DOKU + ad + ".png")


static func _yeni(golge: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(GOLGE + golge + ".gdshader")
	return m


static func _atlas_of(src: Material) -> Texture2D:
	return (src as BaseMaterial3D).albedo_texture if src is BaseMaterial3D else null


# ---------- Şehir ----------

## Yol ve kaldırım karosu. duz: düz yol (bordür gölgesi), bina_yari: karodaki binanın yarı genişliği.
static func zemin(atlas: Texture2D, duz := false, bina_yari := 0.0) -> ShaderMaterial:
	var key := ["zemin", atlas, duz, bina_yari]
	if not _mats.has(key):
		var m := _yeni("sehir_zemin")
		m.set_shader_parameter("atlas", atlas)
		m.set_shader_parameter("asfalt_doku", doku("asfalt"))
		m.set_shader_parameter("kaldirim_doku", doku("kaldirim"))
		m.set_shader_parameter("gurultu", doku("gurultu"))
		m.set_shader_parameter("duz_yol", 1.0 if duz else 0.0)
		m.set_shader_parameter("bina_yari", bina_yari)
		_mats[key] = m
	return _mats[key]


## Bina cephesi. renk.a > 0 ise bina bu renge boyanır (özel yerler), yoksa rengini konumundan seçer.
static func bina(atlas: Texture2D, renk := Color(0, 0, 0, 0), tugla := false) -> ShaderMaterial:
	var key := ["bina", atlas, renk, tugla]
	if not _mats.has(key):
		var m := _yeni("sehir_bina")
		m.set_shader_parameter("atlas", atlas)
		m.set_shader_parameter("tugla_doku", doku("tugla"))
		m.set_shader_parameter("siva_doku", doku("siva"))
		m.set_shader_parameter("gurultu", doku("gurultu"))
		m.set_shader_parameter("renk_ozel", renk)
		m.set_shader_parameter("tugla_ozel", 1.0 if tugla else 0.0)
		_mats[key] = m
	return _mats[key]


static func esya(atlas: Texture2D, puruz: float, doygunluk: float, disarida: bool, araba := false, carpan := Color.WHITE) -> ShaderMaterial:
	var key := ["esya", atlas, puruz, doygunluk, disarida, araba, carpan]
	if not _mats.has(key):
		var m := _yeni("esya")
		m.set_shader_parameter("atlas", atlas)
		m.set_shader_parameter("puruz_taban", puruz)
		m.set_shader_parameter("doygunluk", doygunluk)
		m.set_shader_parameter("yansima", 0.5 if araba else 0.3)
		m.set_shader_parameter("disarida", 1.0 if disarida else 0.0)
		m.set_shader_parameter("araba", 1.0 if araba else 0.0)
		m.set_shader_parameter("carpan", carpan)
		_mats[key] = m
	return _mats[key]


static func yaprak(alt: Color, ust: Color, boy: float, salinim: float, yumusat := 0.88) -> ShaderMaterial:
	var key := ["yaprak", alt, ust, snappedf(boy, 0.5), salinim, yumusat]
	if not _mats.has(key):
		var m := _yeni("bitki")
		m.set_shader_parameter("alt_renk", alt)
		m.set_shader_parameter("ust_renk", ust)
		m.set_shader_parameter("boy", snappedf(boy, 0.5))
		m.set_shader_parameter("salinim", salinim)
		m.set_shader_parameter("yumusat", yumusat)
		_mats[key] = m
	return _mats[key]


## Ağaç yapraklarının türe göre [koyu, açık, sararan] renkleri ve sararan payı, salınımı. Mevsim sonbahar.
const YAPRAKLAR := {
	"cinar_a": ["#1D2E12", "#7C8C38", "#C08A2C", 0.30, 0.11], "cinar_b": ["#1A2C14", "#64803A", "#B87A28", 0.16, 0.12],
	"zeytin": ["#24301F", "#8A9670", "#9A9A5C", 0.10, 0.08], "servi": ["#101F14", "#3F5A34", "#55602F", 0.12, 0.05],
	"palmiye": ["#1C2E14", "#748C3C", "#A88A3C", 0.12, 0.10], "cali": ["#1C2E16", "#6C8440", "#A65A34", 0.15, 0.04],
}


static func agac_yaprak(tur: String) -> ShaderMaterial:
	var key := ["agac", tur]
	if not _mats.has(key):
		var r: Array = YAPRAKLAR.get(tur, YAPRAKLAR.cinar_a)
		var m := _yeni("agac")
		m.set_shader_parameter("yaprak", load("res://assets/agac/yaprak.png"))
		m.set_shader_parameter("koyu", Color(r[0]))
		m.set_shader_parameter("acik", Color(r[1]))
		m.set_shader_parameter("kuru", Color(r[2]))
		m.set_shader_parameter("kuru_pay", r[3])
		m.set_shader_parameter("salinim", r[4])
		_mats[key] = m
	return _mats[key]


static func agac_govde(palmiye := false) -> ShaderMaterial:
	var key := ["govde", palmiye]
	if not _mats.has(key):
		var m := _yeni("kabuk")
		m.set_shader_parameter("gurultu", doku("gurultu"))
		if palmiye:
			m.set_shader_parameter("renk_koyu", Color("#5A4A38"))
			m.set_shader_parameter("renk_acik", Color("#9A8468"))
			m.set_shader_parameter("halka", 1.0)
		_mats[key] = m
	return _mats[key]


## yapilar.gd'nin malzemeleri: [renk, pürüz, metal]
const YAPI := {
	"beyaz": ["#D9D6CC", 0.7, 0.0], "koyu": ["#1E2124", 0.6, 0.0], "demir": ["#3A4046", 0.5, 0.4], "ahsap": ["#5B3F29", 0.85, 0.0],
	"ahsap_acik": ["#97734D", 0.85, 0.0], "tente_kirmizi": ["#A23A2E", 0.85, 0.0], "tente_yesil": ["#3F6B4A", 0.85, 0.0],
	"tente_mavi": ["#355E86", 0.85, 0.0], "tente_sari": ["#C2973A", 0.85, 0.0], "toprak": ["#A5603F", 0.9, 0.0], "yesil": ["#4B7434", 0.85, 0.0],
	"panel": ["#16233A", 0.12, 0.5], "altin": ["#C89B3C", 0.3, 0.85], "su": ["#2E5B66", 0.06, 0.2], "hali_a": ["#35682F", 0.95, 0.0],
	"hali_b": ["#3F7637", 0.95, 0.0], "cizgi": ["#D8D8D0", 0.8, 0.0], "domates": ["#B5311F", 0.4, 0.0], "limon": ["#D9B93A", 0.45, 0.0],
	"patlican": ["#3B2140", 0.35, 0.0], "portakal": ["#D07A25", 0.5, 0.0], "kursun": ["#697880", 0.42, 0.35],
}


static func yapi(ad: String) -> Material:
	var key := ["yapi", ad]
	if _mats.has(key):
		return _mats[key]
	var m: Material
	if ad == "kiremit":
		m = _yeni("kiremit")
		m.set_shader_parameter("gurultu", doku("gurultu"))
	elif ad == "bayrak":
		m = _yeni("bayrak")
	elif ad == "kadran":
		var k := duz(Color("#EFE6D0"), 0.6).duplicate() as StandardMaterial3D
		k.emission_enabled = true
		k.emission = Color("#FFE2A8")
		k.emission_energy_multiplier = 0.25
		m = k
	elif ad == "korkuluk":
		var t := duz(Color("#3A4046"), 0.55).duplicate() as StandardMaterial3D
		t.albedo_texture = _korkuluk_dokusu()
		t.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		t.alpha_scissor_threshold = 0.4
		t.uv1_scale = Vector3(1.0, 1.0 / 0.97, 1.0)
		m = t
	elif ad == "tel":
		var t := duz(Color("#59626A"), 0.6).duplicate() as StandardMaterial3D
		t.albedo_texture = _tel_dokusu()
		t.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		t.alpha_scissor_threshold = 0.4
		t.uv1_scale = Vector3(2.5, 2.5, 1.0)
		m = t
	elif ad == "tas" or ad == "asfalt":
		var d := duz(Color("#C9BCA2") if ad == "tas" else Color("#4A4C50"), 0.9).duplicate() as StandardMaterial3D
		m = d
	else:
		var r: Array = YAPI.get(ad, YAPI.beyaz)
		m = duz(Color(r[0]), r[1], r[2])
	_mats[key] = m
	return m


## Balkon korkuluğu: metrede dört çubuk, üstte ve altta küpeşte.
static func _korkuluk_dokusu() -> Texture2D:
	var n := 128
	var im := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var dolu := y < 8 or (y > 112 and y < 118) or (x + 16) % 32 < 5
			im.set_pixel(x, y, Color(1, 1, 1, 1.0 if dolu else 0.0))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


## Tel örgü: baklava desenli saydam doku.
static func _tel_dokusu() -> Texture2D:
	var n := 64
	var im := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var a := absf(fposmod(float(x + y) / n * 2.0, 1.0) - 0.5) * 2.0
			var b := absf(fposmod(float(x - y) / n * 2.0, 1.0) - 0.5) * 2.0
			im.set_pixel(x, y, Color(1, 1, 1, 1.0 if maxf(a, b) > 0.90 else 0.0))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


static func cim() -> ShaderMaterial:
	if not _mats.has("cim"):
		var m := _yeni("cim")
		m.set_shader_parameter("cim_doku", doku("cim"))
		m.set_shader_parameter("gurultu", doku("gurultu"))
		_mats["cim"] = m
	return _mats["cim"]


## Modelin bütün yüzeylerine, kaynak malzemesinin atlasından üretilen malzemeyi takar.
static func giydir(n: Node, uret: Callable) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		for i in m.get_surface_count():
			var atlas := _atlas_of(m.surface_get_material(i))
			if atlas:
				(mi as MeshInstance3D).set_surface_override_material(i, uret.call(atlas))


static var _pencereli := {}


## Bina modelindeki her pencereye (birbirine bağlı cam üçgenleri) kendi rastgele sayısını UV2.x'e yazar;
## böylece gece her pencere ayrı yanar. UV2.y = 1: giriş katındaki vitrin. Model başına bir kez hesaplanır.
static func pencere_numarala(mesh: Mesh) -> ArrayMesh:
	if _pencereli.has(mesh):
		return _pencereli[mesh]
	var out := ArrayMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var uv2 := PackedVector2Array()
		uv2.resize(pos.size())
		var kok := {}  # konum anahtarı -> üst anahtar (birleşim-bulma)
		var bul := func(k: Vector3i) -> Vector3i:
			while kok[k] != k:
				k = kok[k]
			return k
		var cam := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var c := uv[idx[t]]
			if fposmod(c.y, 1.0) < 0.75 or fposmod(c.x, 1.0) >= 0.25:
				continue
			var ks: Array[Vector3i] = []
			for j in 3:
				cam.append(idx[t + j])
				var k := Vector3i((pos[idx[t + j]] * 200.0).round())
				if not kok.has(k):
					kok[k] = k
				ks.append(bul.call(k))
			kok[ks[1]] = ks[0]
			kok[bul.call(ks[2])] = bul.call(ks[0])
		var sayi := {}
		for v in cam:
			var r: Vector3i = bul.call(Vector3i((pos[v] * 200.0).round()))
			if not sayi.has(r):
				sayi[r] = rng.randf()
			uv2[v] = Vector2(sayi[r], 1.0 if r.y < 165 else 0.0)
		a[Mesh.ARRAY_TEX_UV2] = uv2
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(s, mesh.surface_get_material(s))
	_pencereli[mesh] = out
	return out


# ---------- İç mekân ----------

static func ic_duvar(atlas: Texture2D, o: Dictionary) -> ShaderMaterial:
	var key := ["duvar", atlas, o.get("ad")]
	if not _mats.has(key):
		var m := _yeni("ic_duvar")
		m.set_shader_parameter("atlas", atlas)
		m.set_shader_parameter("gurultu", doku("gurultu"))
		m.set_shader_parameter("alt_doku", doku(o.alt_doku))
		m.set_shader_parameter("ust_doku", doku(o.ust_doku))
		m.set_shader_parameter("alt_renk", Color(o.alt_renk))
		m.set_shader_parameter("ust_renk", Color(o.ust_renk))
		m.set_shader_parameter("cerceve_renk", Color(o.cerceve))
		m.set_shader_parameter("alt_olcek", o.get("alt_olcek", 2.0))
		m.set_shader_parameter("alt_dondur", 1.0 if o.alt_doku == "parke" else 0.0)
		_mats[key] = m
	return _mats[key]


static func ic_zemin(o: Dictionary, half_w: float, half_d: float) -> ShaderMaterial:
	var m := _yeni("ic_zemin")
	m.set_shader_parameter("doku", doku(o.zemin_doku))
	m.set_shader_parameter("gurultu", doku("gurultu"))
	m.set_shader_parameter("renk_a", Color(o.zemin_a))
	m.set_shader_parameter("renk_b", Color(o.get("zemin_b", o.zemin_a)))
	m.set_shader_parameter("dama", o.get("dama", 0.0))
	m.set_shader_parameter("olcek", o.get("zemin_olcek", 2.0))
	m.set_shader_parameter("parlaklik", o.get("parlaklik", 1.0))
	m.set_shader_parameter("yari", Vector2(half_w, half_d))
	return m


# ---------- Gölge ve ışık lekeleri ----------

## Yere yatık, yumuşak temas gölgesi (boyut: x, z metre).
static func golge_lekesi(boyut: Vector2, koyuluk := 0.55, koseli := false) -> MeshInstance3D:
	var key := ["leke", koyuluk, koseli]
	if not _mats.has(key):
		var m := _yeni("leke")
		m.set_shader_parameter("koyuluk", koyuluk)
		m.set_shader_parameter("kose", 1.0 if koseli else 0.0)
		m.render_priority = -1
		_mats[key] = m
	return _leke(boyut, _mats[key], "TemasGolgesi")


## Yere düşen ışık parıltısı. hep: gündüz de görünsün mü. koni: far hüzmesi (yerel +z yönünde uzar).
static func isik_lekesi(boyut: Vector2, renk: Color, guc: float, hep := false, koni := false) -> MeshInstance3D:
	return _leke(boyut, _isik_mat(renk, guc, hep, koni, false), "IsikLekesi")


## Kameraya dönük ışık halesi (lamba ampulünün çevresi).
static func hale(cap: float, renk: Color, guc: float, hep := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mi.mesh = q
	mi.scale = Vector3.ONE * cap
	mi.material_override = _isik_mat(renk, guc, hep, false, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Hale"
	return mi


static func _isik_mat(renk: Color, guc: float, hep: bool, koni: bool, tabela: bool) -> ShaderMaterial:
	var key := ["isik", renk, guc, hep, koni, tabela]
	if not _mats.has(key):
		var m := _yeni("isik_lekesi")
		m.set_shader_parameter("renk", renk)
		m.set_shader_parameter("guc", guc)
		m.set_shader_parameter("us", 3.0 if tabela else 1.7)
		m.set_shader_parameter("hep", 1.0 if hep else 0.0)
		m.set_shader_parameter("koni", 1.0 if koni else 0.0)
		m.set_shader_parameter("tabela", 1.0 if tabela else 0.0)
		_mats[key] = m
	return _mats[key]


## Pencereden giren gün ışığı parçası (bkz. isik_lekesi.gdshader, "pencere").
static func pencere_isigi(boyut: Vector2, tur: int, guc: float) -> MeshInstance3D:
	var key := ["pencere", tur, guc]
	if not _mats.has(key):
		var m := _yeni("isik_lekesi")
		m.set_shader_parameter("renk", Color(1.0, 0.86, 0.66))
		m.set_shader_parameter("guc", guc)
		m.set_shader_parameter("gunduz", 1.0)
		m.set_shader_parameter("pencere", float(tur))
		_mats[key] = m
	return _leke(boyut, _mats[key], "PencereIsigi")


static func _leke(boyut: Vector2, mat: Material, ad: String) -> MeshInstance3D:
	if _quad_leke == null:
		_quad_leke = PlaneMesh.new()
		_quad_leke.size = Vector2.ONE
	var mi := MeshInstance3D.new()
	mi.mesh = _quad_leke
	mi.scale = Vector3(boyut.x, 1.0, boyut.y)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = ad
	return mi


# ---------- Yağmur ----------

static func yagmur_dugumu(damla := 900) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	mm.instance_count = damla
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in damla:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = _yeni("yagmur")
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-5000, -100, -5000), Vector3(10000, 300, 10000))
	n.name = "Yagmur"
	n.visible = false
	return n


## Dalgalanan olay yeri şeridi (yerel x boyunca, ortası düğümün konumunda).
static func serit(uzunluk: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(uzunluk, 0.16)
	q.subdivide_width = 12
	mi.mesh = q
	var m := _yeni("serit")
	m.set_shader_parameter("uzunluk", uzunluk)
	mi.material_override = m
	mi.name = "Serit"
	return mi


static func duz(renk: Color, puruz := 0.8, metal := 0.0) -> StandardMaterial3D:
	var key := ["duz", renk, puruz, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = renk
		m.roughness = puruz
		m.metallic = metal
		_mats[key] = m
	return _mats[key]


static func isikli(renk: Color, guc: float) -> StandardMaterial3D:
	var key := ["isikli", renk, guc]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = renk
		m.emission_enabled = true
		m.emission = renk
		m.emission_energy_multiplier = guc
		_mats[key] = m
	return _mats[key]
