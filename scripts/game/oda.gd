## Bir odanın görüntüsü: Blender'da kurulan model (assets/oda/<ad>.glb), pişmiş ışık haritaları ve yansımalar.
## Modeli ve ışığı tools/blender/oda_uret.py üretir. Görüntü odaya ilk girişte (ya da arka planda) yüklenir;
## çarpışma kutuları baştan bellidir. Oda düğümünde +z arka duvar, -z kapı duvarıdır.
extends Node3D

const DIR := "res://assets/oda/"
const PBR := "res://assets/pbr/"
const OPAK := preload("res://scripts/game/golge/oda.gdshader")
const KES := preload("res://scripts/game/golge/oda_kes.gdshader")
const IZ := preload("res://scripts/game/golge/oda_iz.gdshader")
const CAM := preload("res://scripts/game/golge/oda_cam.gdshader")
const MANZARA := preload("res://scripts/game/golge/oda_manzara.gdshader")
## Oda yüzeyleri bu katmandadır: kişileri aydınlatan lambalar onlara dokunmaz.
const KATMAN := 1 << 4
const DUVARLAR := {"on": Vector3(0, 0, -1), "arka": Vector3(0, 0, 1), "sol": Vector3(1, 0, 0), "sag": Vector3(-1, 0, 0)}

var ad := ""
var bilgi := {}
var yari := Vector2(4, 4)
var yukseklik := 3.0
## Kameranın önüne gelince gizlenecek duvar grupları: {"node", "normal"} (yükleme bitince dolar).
var duvarlar: Array[Dictionary] = []
## Tavan ve ona asılı lambalar; kamera tavanın üstündeyken gizlenir.
var tavan: Array[Node3D] = []
var yuklendi := false
var _bekleyen: PackedStringArray = []
var _tavan: SpotLight3D
var _dolgu: OmniLight3D


static func var_mi(oda: String) -> bool:
	return ResourceLoader.exists(DIR + oda + ".glb")


func kur(oda: String, genislik: float, derinlik: float, yuk: float) -> void:
	ad = oda
	name = "Gorunum"
	yari = Vector2(genislik, derinlik) * 0.5
	yukseklik = yuk
	bilgi = JSON.parse_string(FileAccess.get_file_as_string(DIR + oda + ".json"))


## Eşyaların çarpışma kutuları: [{"pos", "size", "yaw"}] oda düzleminde.
func carpismalar() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Array in bilgi.carpisma:
		out.append({"pos": Vector3(-c[0], c[4] * 0.5, c[1]), "size": Vector3(c[2], c[4], c[3]), "yaw": c[5]})
	return out


## Dosyaları arka planda okumaya başlar; kapıdan girildiğinde beklenmesin.
func onden_yukle() -> void:
	if yuklendi or not _bekleyen.is_empty():
		return
	for y in _dosyalar():
		if ResourceLoader.load_threaded_request(y) == OK:
			_bekleyen.append(y)


func _dosyalar() -> PackedStringArray:
	var d := PackedStringArray([DIR + ad + ".glb"])
	for t in ["gunduz", "lamba"]:
		d.append(DIR + ad + "_" + t + ".webp")
		d.append(DIR + ad + "_" + t + "_pan.webp")
	for m: String in bilgi.malzeme:
		var dk = bilgi.malzeme[m].doku
		if dk != null:
			d.append(PBR + dk + "_renk.webp")
			if ResourceLoader.exists(PBR + dk + "_normal.webp"):
				d.append(PBR + dk + "_normal.webp")
	return d


func _al(yol: String) -> Resource:
	if yol in _bekleyen:
		return ResourceLoader.load_threaded_get(yol)
	return load(yol)


func yukle() -> void:
	if yuklendi:
		return
	yuklendi = true
	var kaynak := {}
	for y in _dosyalar():
		if not kaynak.has(y):
			kaynak[y] = _al(y)
	_bekleyen.clear()
	var model: Node3D = (kaynak[DIR + ad + ".glb"] as PackedScene).instantiate()
	model.rotation.y = PI
	add_child(model)
	var h: Dictionary = bilgi.harita
	var ortak := {
		"gunduz_h": kaynak[DIR + ad + "_gunduz.webp"], "lamba_h": kaynak[DIR + ad + "_lamba.webp"],
		"gunduz_p": kaynak[DIR + ad + "_gunduz_pan.webp"], "lamba_p": kaynak[DIR + ad + "_lamba_pan.webp"],
		"h_olcek": Vector2(h.gunduz.olcek, h.lamba.olcek), "p_olcek": Vector2(h.gunduz.pan_olcek, h.lamba.pan_olcek),
		"kutu_min": Vector3(-yari.x, 0, -yari.y), "kutu_max": Vector3(yari.x, yukseklik, yari.y),
		"merkez": Vector3(bilgi.merkez[0], bilgi.merkez[2], -bilgi.merkez[1]),
	}
	var malz := {}
	for m: String in bilgi.malzeme:
		malz[m] = _malzeme(bilgi.malzeme[m], ortak, kaynak)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.layers = KATMAN
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var n: String = mi.mesh.surface_get_material(i).resource_name
			mi.set_surface_override_material(i, malz[n])
		var grup := String(mi.name).get_slice("_", 0)
		if grup == "tavan":
			tavan.append(mi)
		elif DUVARLAR.has(grup):
			duvarlar.append({"node": mi, "normal": global_basis * (DUVARLAR[grup] as Vector3)})


## Görüntüyü bellekten atar (telefonda aynı anda iki odadan fazlası tutulmaz).
func bosalt() -> void:
	if not yuklendi:
		return
	yuklendi = false
	duvarlar.clear()
	tavan.clear()
	_tavan = null
	_dolgu = null
	for c in get_children():
		c.queue_free()


func _malzeme(t: Dictionary, ortak: Dictionary, kaynak: Dictionary) -> Material:
	var m := ShaderMaterial.new()
	var doku: Texture2D = kaynak.get(PBR + str(t.doku) + "_renk.webp")
	match t.tur:
		"cam":
			m.shader = CAM
			m.render_priority = 1
		"gokyuzu":
			m.shader = MANZARA
			m.set_shader_parameter("renk", doku)
			return m
		"kesit":
			var k := StandardMaterial3D.new()
			k.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			k.albedo_color = Color("#101318")
			return k
		_:
			m.shader = (IZ if t.tur == "resim" else KES) if t.kes else OPAK
	for k: String in ortak:
		m.set_shader_parameter(k, ortak[k])
	var ton := Color(t.ton).srgb_to_linear() * float(t.get("guc", 1.0))
	m.set_shader_parameter("ton", Vector3(ton.r, ton.g, ton.b))
	m.set_shader_parameter("puruz", float(t.puruz))
	m.set_shader_parameter("metal", float(t.metal))
	if doku:
		m.set_shader_parameter("renk", doku)
	var nd: Texture2D = kaynak.get(PBR + str(t.doku) + "_normal.webp")
	m.set_shader_parameter("normal_var", nd != null)
	if nd:
		m.set_shader_parameter("normal_d", nd)
	if t.tur == "isik":
		var c := Color(t.ton).srgb_to_linear()
		m.set_shader_parameter("isir", Vector3(c.r, c.g, c.b) * minf(float(t.isik), 6.0))
	elif t.tur == "ekran":
		m.set_shader_parameter("ekran", 0.9)
	return m


## Kişileri aydınlatan lambalar: tavandaki gölgeli ışık odanın yüzeylerine de gölge düşürür (bkz. oda.gdshaderinc),
## pencere tarafından gelen dolgu yalnızca kişilere değer.
func _isiklar() -> void:
	_tavan = SpotLight3D.new()
	_tavan.position = Vector3(0, yukseklik - 0.12, 0)
	_tavan.rotation.x = -PI / 2.0
	_tavan.spot_angle = 82.0
	_tavan.spot_angle_attenuation = 14.0
	_tavan.spot_attenuation = 0.0
	_tavan.spot_range = 40.0
	_tavan.shadow_enabled = true
	_tavan.shadow_blur = 2.4
	_tavan.shadow_opacity = 0.9
	add_child(_tavan)
	_dolgu = OmniLight3D.new()
	_dolgu.position = Vector3(yari.x * 0.8, 1.9, -yari.y * 0.6)
	_dolgu.omni_range = 16.0
	_dolgu.omni_attenuation = 0.6
	_dolgu.light_cull_mask = 0xFFFFFFFF & ~KATMAN
	add_child(_dolgu)


## Saate göre: gunduz ve lamba, oda_gunduz ve oda_lamba değerleridir. Kişilerin ışığı odanın ortalamasından gelir.
## Döndürdüğü renk ortam ışığıdır.
func isik_ayarla(gunduz: Color, lamba: Color) -> Color:
	var g: Array = bilgi.harita.gunduz.ort
	var l: Array = bilgi.harita.lamba.ort
	var cg := Color(g[0], g[1], g[2]) * gunduz
	var cl := Color(l[0], l[1], l[2]) * lamba
	if _tavan == null:
		_isiklar()
	var t := cg * 0.4 + cl
	var gt := maxf(0.02, maxf(t.r, maxf(t.g, t.b)))
	_tavan.light_color = Color(t.r / gt, t.g / gt, t.b / gt).linear_to_srgb()
	_tavan.light_energy = gt * 2.6
	var gd := maxf(0.02, maxf(cg.r, maxf(cg.g, cg.b)))
	_dolgu.light_color = Color(cg.r / gd, cg.g / gd, cg.b / gd).linear_to_srgb()
	_dolgu.light_energy = gd * 2.0
	return (cg + cl) * 0.95
