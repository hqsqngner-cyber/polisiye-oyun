## Araba görüntüsü: tools/araba_uret.py ile üretilen gövde, dört tekerlek, plakalar, gece ışıkları ve yere düşen gölge.
## Hareket etmez; ekip aracı (vehicle.gd), trafik (ambient.gd) ve park etmiş arabalar bunu kullanır.
## Arabalar gerçek modellerin biçimini andırır; marka adı ve logosu yoktur, plakalar uydurmadır.
extends Node3D

const Gorsel := preload("res://scripts/game/gorsel.gd")
const KLASOR := "res://assets/araba/"
## Kişilerle aynı ölçekte dursun diye hafifçe büyütülür.
const OLCEK := 1.06
const TEKER_YARICAPI := 0.30 * OLCEK

static var _bilgi := {}
static var _mats := {}

var tur := ""
var bilgi: Dictionary
var tekerler: Array[Node3D] = []
var _malzeme: ShaderMaterial
var _tur := 0.0
var _far_isiklari: Array[Node3D] = []


static func turler() -> Dictionary:
	if _bilgi.is_empty():
		_bilgi = JSON.parse_string(FileAccess.get_file_as_string(KLASOR + "arabalar.json"))
	return _bilgi


## kendi_malzemesi: fren lambası gibi durumu tek başına değişecek araçlar için ayrı malzeme.
func kur(ad: String, boya: Color, plaka := "", metalik := 0.5, kendi_malzemesi := false) -> void:
	tur = ad
	bilgi = turler()[ad]
	scale = Vector3.ONE * OLCEK
	var key := [ad, boya, metalik]
	if kendi_malzemesi or not _mats.has(key):
		var m := _yeni_malzeme(ad, "araba")
		m.set_shader_parameter("boya", boya)
		m.set_shader_parameter("metalik", metalik)
		_malzeme = m
		if not kendi_malzemesi:
			_mats[key] = m
	else:
		_malzeme = _mats[key]
	var sahne: Node3D = (load(KLASOR + ad + ".glb") as PackedScene).instantiate()
	for mi: MeshInstance3D in sahne.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _malzeme
		if String(mi.name).begins_with("teker"):
			tekerler.append(mi)
			mi.visibility_range_end = 90.0
	add_child(sahne)
	var golge := Gorsel.golge_lekesi(Vector2(bilgi.en * 1.45, bilgi.boy * 1.16), 0.75, true)
	golge.position.y = 0.025
	add_child(golge)
	if plaka != "":
		_plaka(plaka, bilgi.plaka_on, 1.0)
		_plaka(plaka, bilgi.plaka_arka, -1.0)


static func _yeni_malzeme(ad: String, golge: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/game/golge/%s.gdshader" % golge)
	m.set_shader_parameter("renk_dokusu", load(KLASOR + ad + "_renk.png"))
	m.set_shader_parameter("ozellik", load(KLASOR + ad + "_ozellik.png"))
	m.set_shader_parameter("normal_dokusu", load(KLASOR + ad + "_normal.png"))
	m.set_shader_parameter("gurultu", Gorsel.doku("gurultu"))
	return m


## Toplu çizim malzemesi: türün bütün renkleri tek malzemeyle çizilir (boya örnek verisinde).
static func toplu_malzeme(ad: String) -> ShaderMaterial:
	var key := [ad, "toplu"]
	if not _mats.has(key):
		_mats[key] = _yeni_malzeme(ad, "araba_toplu")
	return _mats[key]


## Türkiye düzeninde plaka: beyaz zemin, solda mavi şerit. Yazı uydurmadır.
func _plaka(yazi: String, yer: Array, yon: float) -> void:
	var kok := Node3D.new()
	kok.position = Vector3(0, yer[0], yer[1] + 0.012 * yon)
	kok.rotation.y = 0.0 if yon > 0 else PI
	kok.rotation.x = -0.04
	add_child(kok)
	var zemin := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.52, 0.112, 0.012)
	zemin.mesh = bm
	zemin.material_override = Gorsel.duz(Color("#EDEFF0"), 0.45)
	zemin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	zemin.visibility_range_end = 45.0
	kok.add_child(zemin)
	var mavi := MeshInstance3D.new()
	var bm2 := BoxMesh.new()
	bm2.size = Vector3(0.045, 0.106, 0.014)
	mavi.mesh = bm2
	mavi.position.x = -0.234
	mavi.material_override = Gorsel.duz(Color("#1C4FA0"), 0.45)
	mavi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mavi.visibility_range_end = 45.0
	kok.add_child(mavi)
	var l := Label3D.new()
	l.text = yazi
	l.font_size = 48
	l.pixel_size = 0.0019
	l.outline_size = 0
	l.modulate = Color("#111214")
	l.position = Vector3(0.022, 0, 0.0075)
	l.shaded = true
	l.double_sided = false
	l.visibility_range_end = 30.0
	kok.add_child(l)


## Gece farlarının önündeki ışık huzmesi, farların halesi ve yola düşen ışık (gece değişkeniyle kendiliğinden belirir).
func gece_isiklari() -> void:
	var f: Array = bilgi.far
	for yan in [-1.0, 1.0]:
		var hale := Gorsel.hale(0.85, Color(1.0, 0.90, 0.70), 0.7)
		hale.position = Vector3(f[2] * yan, f[0], f[1] + 0.06)
		hale.visibility_range_end = 120.0
		add_child(hale)
		_far_isiklari.append(hale)
	var yol := Gorsel.isik_lekesi(Vector2(4.6, 9.5), Color(1.0, 0.88, 0.66), 0.34, false, true)
	yol.position = Vector3(0, 0.05, f[1] + 4.9)
	yol.visibility_range_end = 110.0
	add_child(yol)
	_far_isiklari.append(yol)


## Tekerlekleri döndürür. aci: bu karede dönülen açı; direksiyon: ön tekerleklerin sapması (rad, artı sola).
func don(aci: float, direksiyon := 0.0) -> void:
	_tur = fmod(_tur + aci, TAU)
	for t in tekerler:
		var ad := String(t.name)
		var b := Basis(Vector3.UP, direksiyon if ad.begins_with("teker_on") else 0.0) * Basis(Vector3.RIGHT, _tur)
		# sağ tekerlekler ters çevrilmiş aynı ağdır
		t.basis = b if ad.ends_with("sol") else b * Basis(Vector3.UP, PI)


## Taksinin tavanındaki ışıklı tabela ve yandaki damalı şerit.
func taksi_tabelasi() -> void:
	var y: float = bilgi.lamba[0]
	var kutu := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.62, 0.17, 0.17)
	kutu.mesh = bm
	kutu.position = Vector3(0, y + 0.085, bilgi.lamba[1])
	kutu.material_override = Gorsel.isikli(Color("#F2B91E"), 0.35)
	kutu.visibility_range_end = 70.0
	add_child(kutu)
	for yon in [0.0, PI]:
		var l := Label3D.new()
		l.text = "TAKSİ"
		l.font_size = 40
		l.pixel_size = 0.0036
		l.outline_size = 0
		l.modulate = Color("#17181A")
		l.position = kutu.position + Vector3(0, 0, 0.09).rotated(Vector3.UP, yon)
		l.rotation.y = yon
		l.double_sided = false
		l.visibility_range_end = 40.0
		add_child(l)


func fren(acik: bool) -> void:
	_malzeme.set_shader_parameter("fren", 1.0 if acik else 0.0)
