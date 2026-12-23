## Şehir yapıları (tools/blender/yapi_uret.py): apartmanlar, dükkânlar, özel yerler. Her yapı 10 m'lik karoya oturur;
## yakın ve uzak kopyası toplu çizime (batcher.gd) eklenir. Renk, tabela ve pencere ışıkları yapının tohumundan seçilir.
extends RefCounted

const KLASOR := "res://assets/yapi/"
const SEHIR := "res://assets/sehir/"
const GOLGE := "res://scripts/game/golge/"

## Cephe boyaları: Türkiye'deki sahil ve Anadolu şehirlerinde en çok görülen soluk tonlar
const ANA := ["#E8E5DB", "#DFD4BD", "#D5C0A3", "#D0AF9A", "#BE937F", "#E4DECE", "#D0CCC2", "#BDC0BF", "#B0B9BD", "#C1C7B6", "#CEBE8F", "#ECEBE6",
	"#BEAC96", "#D3BDB1", "#A5B0AA", "#DBCFB0", "#EDE9DF", "#B4A798", "#D5D7D6", "#BA8871", "#97A5AE", "#DFCCB6", "#DCD9D3", "#A28A76"]
const IKINCI := ["#9B7E6C", "#846E61", "#838A8C", "#AB9A82", "#747B75", "#8B5B4F", "#C8C4BB", "#666D76", "#A49E93", "#7E6857", "#B19D75", "#726B64"]
const TENTE := ["#8E2F28", "#2F5D43", "#2C4F78", "#B5892F", "#7A3B1E", "#4A4F55", "#A34A2C", "#1F6F78"]
const KAPI := ["#5A3A26", "#3E4A3C", "#6B2A22", "#2E4358", "#4A3A32", "#59605F", "#7A5230", "#35524A"]
const SABIT := ["#EDEDEA", "#DAD5C8", "#8D9194", "#34373A", "#18191B", "#3F5F45", "#3D6E9C", "#A3352B", "#C9B694", "#5C4030", "#C99A3A", "#C8652C", "#6A777E", "#24324A", "#EDEDEA", "#EDEDEA"]

## Yakın kopyanın bitip uzak kopyanın başladığı mesafe (m)
const YAKIN := 80.0
## Uzak kopyada korkuluklar bu mesafeden sonra çizilmez
const KES_UZAK := 190.0

static var bilgi := {}
static var _mesh := {}
static var _ortak := {}
static var _sokak := {}


static func var_mi(ad: String) -> bool:
	return _bilgi().has(ad)


static func _bilgi() -> Dictionary:
	if bilgi.is_empty():
		bilgi = JSON.parse_string(FileAccess.get_file_as_string(KLASOR + "yapilar.json"))
	return bilgi


static func _renkler(liste: Array) -> PackedColorArray:
	var out := PackedColorArray()
	for r in liste:
		out.append(Color(r))
	return out


static func _temel(ad: String) -> ShaderMaterial:
	if not _ortak.has(ad):
		var m := ShaderMaterial.new()
		m.shader = load(GOLGE + ad + ".gdshader")
		m.set_shader_parameter("gurultu", load("res://assets/doku/gurultu.png"))
		match ad.trim_suffix("_uzak"):
			"yapi":
				m.set_shader_parameter("renk_dizi", load(SEHIR + "cephe_renk.webp"))
				m.set_shader_parameter("normal_dizi", load(SEHIR + "cephe_normal.webp"))
				m.set_shader_parameter("tabela_doku", load(SEHIR + "tabela.webp"))
				m.set_shader_parameter("ana_renk", _renkler(ANA))
				m.set_shader_parameter("ikinci_renk", _renkler(IKINCI))
				m.set_shader_parameter("tente_renk", _renkler(TENTE))
			"yapi_cam":
				m.set_shader_parameter("ic_dizi", load(SEHIR + "vitrin.webp"))
			"yol":
				m.set_shader_parameter("renk_dizi", load(SEHIR + "zemin_renk.webp"))
				m.set_shader_parameter("normal_dizi", load(SEHIR + "zemin_normal.webp"))
				m.set_shader_parameter("isaret", load(SEHIR + "yol_isaret.webp"))
			"yapi_kes":
				m.set_shader_parameter("kes_doku", load(SEHIR + "kes.webp"))
		m.set_shader_parameter("kapi_renk", _renkler(KAPI))
		m.set_shader_parameter("sabit_renk", _renkler(SABIT))
		_ortak[ad] = m
	return _ortak[ad]


## Yapının [yakın, uzak] ağları, malzemeleri takılı.
static func aglar(ad: String) -> Array:
	if not _mesh.has(ad):
		var n: Node = (load(KLASOR + ad + ".glb") as PackedScene).instantiate()
		var duvar: ShaderMaterial = _temel("yapi").duplicate()
		duvar.set_shader_parameter("ao_doku", load(KLASOR + ad + "_ao.webp"))
		var out := []
		for alt in ["yakin", "uzak"]:
			var m: Mesh = (n.get_node(alt) as MeshInstance3D).mesh
			for i in m.get_surface_count():
				var mad := String(m.surface_get_material(i).resource_name)
				m.surface_set_material(i, duvar if mad == "duvar" else _temel("yapi_" + mad))
			out.append(m)
		n.free()
		_mesh[ad] = out
	return _mesh[ad]


## Yol karoları ve sokak eşyaları (tools/blender/sokak_uret.py): ad -> ağ
static func sokak(ad: String) -> Mesh:
	if _sokak.is_empty():
		var n: Node = (load(KLASOR + "sokak.glb") as PackedScene).instantiate()
		var duvar: ShaderMaterial = _temel("yapi").duplicate()
		var beyaz := Image.create(4, 4, false, Image.FORMAT_L8)
		beyaz.fill(Color(0.92, 0.92, 0.92))
		duvar.set_shader_parameter("ao_doku", ImageTexture.create_from_image(beyaz))
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = mi.mesh
			for i in m.get_surface_count():
				var mad := String(m.surface_get_material(i).resource_name)
				m.surface_set_material(i, duvar if mad == "duvar" else _temel("yol" if mad == "cam" else "yapi_kes"))
			_sokak[String(mi.name)] = m
		n.free()
	return _sokak.get(ad)


## Yapıyı ekler: yakın kopya toplu çizime (b), uzak kopya bölgesinin listesine (uzaklar) gider.
## ana/ikinci: renk numarası (-1: tohumdan), tabela: özel tabela numarası (-1: yok)
static func ekle(b: RefCounted, uzaklar: Dictionary, ad: String, xf: Transform3D, tohum: float, ana := -1, ikinci := -1, tabela := -1) -> void:
	var h := absi(hash([int(tohum * 99991.0), ad]))
	var ozel := Color(ana if ana >= 0 else h % ANA.size(), ikinci if ikinci >= 0 else (h / 31) % IKINCI.size(), clampf(tohum, 0.0, 0.999), tabela + 1)
	b.add_mesh(aglar(ad)[0], xf, true, YAKIN, ozel)
	uzak_ekle(uzaklar, b.chunk, ad, xf, ozel)


static func uzak_ekle(uzaklar: Dictionary, bolge: float, ad: String, xf: Transform3D, ozel: Color) -> void:
	var c := Vector2i(floori(xf.origin.x / bolge), floori(xf.origin.z / bolge))
	if not uzaklar.has(c):
		uzaklar[c] = []
	uzaklar[c].append([ad, xf, ozel])


## Uzak kopyaları bölge bölge tek ağda birleştirir: yüzlerce yapı birkaç çizimle görünür.
static func uzaklari_kur(uzaklar: Dictionary, bolge: float, parent: Node3D, basla := YAKIN, bitis := 0.0) -> void:
	for c in uzaklar:
		var orta := Vector3((c.x + 0.5) * bolge, 0.0, (c.y + 0.5) * bolge)
		var yuz := {}  # malzeme adı -> yüzey dizileri
		for y in uzaklar[c]:
			var m: Mesh = aglar(y[0])[1]
			var xf: Transform3D = y[1]
			xf.origin -= orta
			var don := Transform3D(xf.basis.orthonormalized(), Vector3.ZERO)
			var uv2 := Vector2(y[2].r + y[2].g * 32.0, y[2].a + y[2].b)
			for i in m.get_surface_count():
				var mz := m.surface_get_material(i)
				var mad := "yapi_cam_uzak" if mz == _temel("yapi_cam") else ("yapi_kes_uzak" if mz == _temel("yapi_kes") else "yapi_uzak")
				var d: Array = _dizi(y[0], m, i)
				if not yuz.has(mad):
					yuz[mad] = [PackedVector3Array(), PackedVector3Array(), PackedFloat32Array(), PackedColorArray(), PackedVector2Array(), PackedVector2Array(), PackedInt32Array()]
				var t: Array = yuz[mad]
				var ilk: int = t[0].size()
				t[0].append_array(xf * (d[0] as PackedVector3Array))
				t[1].append_array(don * (d[1] as PackedVector3Array))
				t[2].append_array(_teget(y[0], i, d[2], don))
				t[3].append_array(d[3])
				t[4].append_array(d[4])
				var u := PackedVector2Array()
				u.resize(d[0].size())
				u.fill(uv2)
				t[5].append_array(u)
				var ix: PackedInt32Array = d[5].duplicate()
				for q in ix.size():
					ix[q] += ilk
				t[6].append_array(ix)
		var ag := ArrayMesh.new()
		var kes := ArrayMesh.new()
		for mad in yuz:
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			for q in [[Mesh.ARRAY_VERTEX, 0], [Mesh.ARRAY_NORMAL, 1], [Mesh.ARRAY_TANGENT, 2], [Mesh.ARRAY_COLOR, 3], [Mesh.ARRAY_TEX_UV, 4], [Mesh.ARRAY_TEX_UV2, 5], [Mesh.ARRAY_INDEX, 6]]:
				a[q[0]] = yuz[mad][q[1]]
			var hedef := kes if mad == "yapi_kes_uzak" else ag
			hedef.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			hedef.surface_set_material(hedef.get_surface_count() - 1, _temel(mad))
		for m: ArrayMesh in [ag, kes]:
			if m.get_surface_count() == 0:
				continue
			var n := MeshInstance3D.new()
			n.mesh = m
			n.position = orta
			n.name = "UzakYapilar"
			if m == kes:
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if basla > 0.0:
				n.visibility_range_begin = basla + bolge * 0.5
			var son := minf(KES_UZAK, bitis if bitis > 0.0 else KES_UZAK) if m == kes else bitis
			if son > 0.0:
				n.visibility_range_end = son + bolge * 0.5
			parent.add_child(n, true)
	uzaklar.clear()


static var _diziler := {}
static var _tegetler := {}


static func _dizi(ad: String, m: Mesh, i: int) -> Array:
	var k := [ad, i]
	if not _diziler.has(k):
		var a := m.surface_get_arrays(i)
		_diziler[k] = [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_TANGENT], a[Mesh.ARRAY_COLOR], a[Mesh.ARRAY_TEX_UV], a[Mesh.ARRAY_INDEX]]
	return _diziler[k]


## Teğetler yapının dönüşüne göre bir kez çevrilir (yapılar dört yöne bakar).
static func _teget(ad: String, i: int, t: PackedFloat32Array, don: Transform3D) -> PackedFloat32Array:
	var k := [ad, i, don.basis.x.snapped(Vector3.ONE * 0.01)]
	if not _tegetler.has(k):
		var o := t.duplicate()
		for q in range(0, o.size(), 4):
			var v := don.basis * Vector3(t[q], t[q + 1], t[q + 2])
			o[q] = v.x
			o[q + 1] = v.y
			o[q + 2] = v.z
		_tegetler[k] = o
	return _tegetler[k]
