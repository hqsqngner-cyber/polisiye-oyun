## Bir insan modeli: Quaternius "Animated Men/Women Characters" (CC0) modelleri, kıyafet rengi
## karakterin rengine boyanır. Durma, yürüme, koşma ve oturma animasyonlarını oynatır.
extends Node3D

const Gorsel := preload("res://scripts/game/gorsel.gd")

const MODELS := {
	"erkek_gundelik": "Male_Casual",
	"erkek_uzunkol": "Male_LongSleeve",
	"erkek_gomlek": "Male_Shirt",
	"erkek_takim": "Male_Suit",
	"kadin_ceket": "Female_Alternative",
	"kadin_gundelik": "Female_Casual",
	"kadin_elbise": "Female_Dress",
	"kadin_atlet": "Female_TankTop",
}
const MODEL_DIR := "res://assets/quaternius/insanlar/"
## Modeller yaklaşık 4,8 birim boyunda; 1,78 m'ye indirilir.
const MODEL_SCALE := 0.37
## Ana kıyafet yüzeyleri (boyanacak olan), öncelik sırasıyla.
const PRIMARY_SURFACES := ["Jacket", "Dress", "Shirt"]

## Doğal saç ve ten renkleri (şehir halkı için rastgele, vakadaki kişiler için vaka dosyasından).
const HAIRS := ["#1E1714", "#2B1D15", "#3A271B", "#4A3222", "#6B4A2E", "#14110F", "#7C7670"]
const SKINS := ["#D9A98A", "#CF9B78", "#C08A66", "#E2B79A", "#B07C5A"]

static var _cache := {}
static var _smoothed := {}

var model_id := "erkek_gundelik"
var _anim: AnimationPlayer
var _prefix := ""
var _current := ""


static func _scene(id: String) -> PackedScene:
	var file: String = MODELS.get(id, "Male_Casual")
	if not _cache.has(file):
		_cache[file] = load(MODEL_DIR + file + ".fbx")
	return _cache[file]


## Modeli kurar. color: ana kıyafet rengi; hair, skin: isteğe bağlı saç ve ten rengi (boşsa kişiden kişiye değişir).
func setup(id: String, color: Color, hair := Color(0, 0, 0, 0), skin := Color(0, 0, 0, 0)) -> void:
	model_id = id if MODELS.has(id) else "erkek_gundelik"
	var pick := absi(hash([id, color.to_html()]))
	if hair.a == 0.0:
		hair = Color(HAIRS[pick % HAIRS.size()])
	if skin.a == 0.0:
		skin = Color(SKINS[(pick / 7) % SKINS.size()])
	var inst: Node3D = _scene(model_id).instantiate()
	inst.scale = Vector3.ONE * MODEL_SCALE
	add_child(inst)
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		mi.mesh = _smooth(mi.mesh)
		_recolor(mi, color, hair, skin)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var contact := Gorsel.golge_lekesi(Vector2(1.15, 1.15), 0.6)
	contact.position.y = 0.02
	add_child(contact)
	var players := inst.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		_anim = players[0]
		for a in _anim.get_animation_list():
			if a.ends_with("_Idle"):
				_prefix = a.trim_suffix("Idle")
			var lower := String(a).to_lower()
			if lower.ends_with("idle") or lower.ends_with("walk") or lower.ends_with("run") or lower.ends_with("sitting"):
				_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	play("Idle")


func _recolor(mi: MeshInstance3D, color: Color, hair: Color, skin: Color) -> void:
	var mesh := mi.mesh
	var primary := ""
	for want in PRIMARY_SURFACES:
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i)
			if primary == "" and m and String(m.resource_name) == want:
				primary = want
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i) as StandardMaterial3D
		if m == null:
			continue
		var n := String(m.resource_name)
		var c := m.albedo_color
		var rough := 0.88
		match n:
			"Skin":
				c = skin
				rough = 0.62
			"Hair":
				c = hair
				rough = 0.7
			"Hair2":
				c = hair.lightened(0.10)
				rough = 0.7
			"Eyes":
				c = Color("#17120F")
				rough = 0.2
			"LightJacket":
				c = color.lightened(0.15) if primary != "" else c
			_:
				if n == primary:
					c = color
		mi.set_surface_override_material(i, _cloth(c, rough))


static var _mats := {}


## Kişi malzemesi: hafif kenar ışığı kişiyi arka plandan ayırır.
static func _cloth(c: Color, rough: float) -> StandardMaterial3D:
	var key := [c, rough]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic_specular = 0.35
		m.rim_enabled = true
		m.rim = 0.30
		m.rim_tint = 0.6
		_mats[key] = m
	return _mats[key]


## Köşeli yüzeyleri yumuşatır: aynı noktadaki üçgenlerin normallerini, aralarındaki açı küçükse ortalar.
## Model başına bir kez yapılır; iskelet ağırlıkları olduğu gibi kalır.
static func _smooth(mesh: Mesh) -> Mesh:
	if _smoothed.has(mesh):
		return _smoothed[mesh]
	var surfaces := []
	var at := {}  # konum -> o noktadaki normaller
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		surfaces.append(a)
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i in pos.size():
			var k := Vector3i((pos[i] * 500.0).round())
			if not at.has(k):
				at[k] = PackedVector3Array()
			at[k].append(nor[i])
	var out := ArrayMesh.new()
	for s in surfaces.size():
		var a: Array = surfaces[s]
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i in pos.size():
			var sum := Vector3.ZERO
			for n: Vector3 in at[Vector3i((pos[i] * 500.0).round())]:
				if n.dot(nor[i]) > 0.35:
					sum += n
			nor[i] = sum.normalized() if sum.length() > 0.001 else nor[i]
		a[Mesh.ARRAY_NORMAL] = nor
		var flags: int = (mesh as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
		out.surface_set_material(s, mesh.surface_get_material(s))
	_smoothed[mesh] = out
	return out


## "Idle", "Walk", "Run", "Sitting" ...
func play(name: String, blend := 0.2) -> void:
	if _anim == null or _current == name:
		return
	var full := _prefix + name
	if _anim.has_animation(full):
		_anim.play(full, blend)
		_current = name


func set_speed(speed: float) -> void:
	if speed > 4.5:
		play("Run")
	elif speed > 0.3:
		play("Walk")
	else:
		play("Idle")
