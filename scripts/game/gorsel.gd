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


# ---------- Şehir ----------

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
	"cinar_a": ["#182410", "#66763A", "#A8803A", 0.24, 0.11], "cinar_b": ["#162512", "#556B36", "#9C7434", 0.12, 0.12],
	"zeytin": ["#20291C", "#7E8A68", "#8C8C58", 0.10, 0.08], "servi": ["#0E1A11", "#35492E", "#4B5230", 0.12, 0.05],
	"palmiye": ["#1A2914", "#5F7538", "#9A8048", 0.14, 0.10], "cali": ["#1A2914", "#58703A", "#8A6236", 0.10, 0.04],
	"turunc": ["#122310", "#3F6130", "#6C7A34", 0.08, 0.05], "fistik_cami": ["#13200F", "#466034", "#6B6A38", 0.08, 0.06],
	"begonvil": ["#1A2914", "#58703A", "#8A6236", 0.08, 0.05],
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


## Şehir doku dizisinden serilen malzemeler (golge/uclu.gdshader): [dizi, dilim, metre, renk, pürüz çarpanı, metal, kir]
const DOKULU := {
	"tas": ["cephe", 5, 2.4, "#FFFFFF", 1.0, 0.0, 1.0], "duvar": ["cephe", 5, 2.4, "#F2E9D6", 1.0, 0.0, 1.0], "sove": ["cephe", 19, 1.6, "#EDE6D8", 1.0, 0.0, 0.7],
	"kursun": ["cephe", 28, 1.0, "#8D9AA3", 0.55, 0.35, 0.6], "ahsap": ["cephe", 9, 1.6, "#A98C74", 1.0, 0.0, 0.5], "ahsap_acik": ["cephe", 27, 1.6, "#FFFFFF", 1.0, 0.0, 0.5],
	"demir": ["cephe", 11, 1.0, "#6E767C", 1.0, 0.3, 0.6], "beyaz": ["cephe", 10, 1.0, "#E6E4DD", 1.0, 0.0, 0.6], "asfalt": ["zemin", 0, 3.0, "#FFFFFF", 1.0, 0.0, 0.0], "vitray": ["cephe", 28, 1.0, "#1A222B", 0.2, 0.0, 0.0],
	"moloz": ["cephe", 20, 2.4, "#E9DCC4", 1.0, 0.0, 1.0], "kum": ["zemin", 7, 3.0, "#FFF6E4", 1.0, 0.0, 0.0],
}

## yapilar.gd'nin malzemeleri: [renk, pürüz, metal]
const YAPI := {
	"beyaz": ["#D9D6CC", 0.7, 0.0], "koyu": ["#1E2124", 0.6, 0.0], "demir": ["#3A4046", 0.5, 0.4], "ahsap": ["#5B3F29", 0.85, 0.0],
	"ahsap_acik": ["#97734D", 0.85, 0.0], "tente_kirmizi": ["#A23A2E", 0.85, 0.0], "tente_yesil": ["#3F6B4A", 0.85, 0.0],
	"tente_mavi": ["#355E86", 0.85, 0.0], "tente_sari": ["#C2973A", 0.85, 0.0], "toprak": ["#A5603F", 0.9, 0.0], "yesil": ["#4B7434", 0.85, 0.0],
	"panel": ["#16233A", 0.12, 0.5], "altin": ["#C89B3C", 0.3, 0.85], "su": ["#2E5B66", 0.06, 0.2], "hali_a": ["#35682F", 0.95, 0.0],
	"hali_b": ["#3F7637", 0.95, 0.0], "cizgi": ["#D8D8D0", 0.8, 0.0],
}

## Pazar kasalarındaki meyve ve sebzeler (golge/meyve.gdshader): [renk, ikinci renk, çap (m), pürüz]
const MEYVE := {
	"domates": ["#B3200F", "#C8461C", 0.078, 0.30], "limon": ["#D8B019", "#C9BE3A", 0.066, 0.42], "yesil": ["#3F6E1E", "#6B8E2C", 0.074, 0.38],
	"patlican": ["#2A1430", "#3C1D3C", 0.092, 0.22], "portakal": ["#CC5D0B", "#D9811F", 0.086, 0.45],
}


static func yapi(ad: String) -> Material:
	var key := ["yapi", ad]
	if _mats.has(key):
		return _mats[key]
	var m: Material
	if ad == "bayrak":
		m = _yeni("bayrak")
	elif ad == "kadran":
		var k := duz(Color("#EFE6D0"), 0.6).duplicate() as StandardMaterial3D
		k.emission_enabled = true
		k.emission = Color("#FFE2A8")
		k.emission_energy_multiplier = 0.25
		m = k
	elif ad == "tel":
		var t := duz(Color("#59626A"), 0.6).duplicate() as StandardMaterial3D
		t.albedo_texture = _tel_dokusu()
		t.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		t.alpha_scissor_threshold = 0.4
		t.uv1_scale = Vector3(2.5, 2.5, 1.0)
		m = t
	elif ad.begins_with("meyve_"):
		var r: Array = MEYVE[ad.trim_prefix("meyve_")]
		m = _yeni("meyve")
		for i in 4:
			m.set_shader_parameter(["renk", "renk2", "cap", "puruz"][i], Color(r[i]) if i < 2 else r[i])
	elif DOKULU.has(ad):
		var r: Array = DOKULU[ad]
		m = _yeni("uclu")
		m.set_shader_parameter("gurultu", doku("gurultu"))
		m.set_shader_parameter("renk_dizi", load("res://assets/sehir/%s_renk.webp" % r[0]))
		m.set_shader_parameter("normal_dizi", load("res://assets/sehir/%s_normal.webp" % r[0]))
		for i in 6:
			m.set_shader_parameter(["dilim", "olcek", "ton", "parlaklik", "metal", "kir_pay"][i], Color(r[3]) if i == 2 else r[i + 1])
		if ad == "kum":
			m.set_shader_parameter("acik", 1.7)
		if ad == "vitray":
			m.set_shader_parameter("gece_isik", Color("#E0A050"))
	else:
		var r: Array = YAPI.get(ad, YAPI.beyaz)
		m = duz(Color(r[0]), r[1], r[2])
	_mats[key] = m
	return m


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


# ---------- İç mekân ----------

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
