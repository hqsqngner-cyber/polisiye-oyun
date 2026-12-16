## Bir insan modeli: Quaternius "Animated Men/Women Characters" (CC0) modelleri, kıyafet rengi
## karakterin rengine boyanır. Durma, yürüme, koşma ve oturma animasyonlarını oynatır.
extends Node3D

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

static var _cache := {}

var model_id := "erkek_gundelik"
var _anim: AnimationPlayer
var _prefix := ""
var _current := ""


static func _scene(id: String) -> PackedScene:
	var file: String = MODELS.get(id, "Male_Casual")
	if not _cache.has(file):
		_cache[file] = load(MODEL_DIR + file + ".fbx")
	return _cache[file]


## Modeli kurar. color: ana kıyafet rengi; hair: isteğe bağlı saç rengi.
func setup(id: String, color: Color, hair := Color(0, 0, 0, 0)) -> void:
	model_id = id if MODELS.has(id) else "erkek_gundelik"
	var inst: Node3D = _scene(model_id).instantiate()
	inst.scale = Vector3.ONE * MODEL_SCALE
	add_child(inst)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		_recolor(mi as MeshInstance3D, color, hair)
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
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


func _recolor(mi: MeshInstance3D, color: Color, hair: Color) -> void:
	var mesh := mi.mesh
	var done_primary := false
	for want in PRIMARY_SURFACES:
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i)
			if m == null or done_primary:
				continue
			if String(m.resource_name) == want:
				var nm: StandardMaterial3D = (m as StandardMaterial3D).duplicate()
				nm.albedo_color = color
				mi.set_surface_override_material(i, nm)
				done_primary = true
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i)
		if m == null:
			continue
		var n := String(m.resource_name)
		if hair.a > 0.0 and n == "Hair":
			var hm: StandardMaterial3D = (m as StandardMaterial3D).duplicate()
			hm.albedo_color = hair
			mi.set_surface_override_material(i, hm)
		elif n == "LightJacket" and done_primary:
			var lm: StandardMaterial3D = (m as StandardMaterial3D).duplicate()
			lm.albedo_color = color.lightened(0.15)
			mi.set_surface_override_material(i, lm)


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
