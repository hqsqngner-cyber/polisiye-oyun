## Bir insan: tools/kisi_uret.py ile üretilen gerçekçi modeller (assets/kisi). Yüzey iki parçadır (opak ve saç),
## iskelet hepsinde aynıdır; hareketler hareketler.glb içinden bir kez yüklenir ve paylaşılır.
## Göz kırpma, bakış ve konuşurken ağız hareketi burada, kemiklere doğrudan verilir.
extends Node3D

const Gorsel := preload("res://scripts/game/gorsel.gd")
const DIR := "res://assets/kisi/"
const KISI := preload("res://scripts/game/golge/kisi.gdshader")
const SAC := preload("res://scripts/game/golge/kisi_sac.gdshader")

## Vakada adı geçen ayrıntılı kişiler.
const ANA := ["baskomiser", "murat", "leyla", "baris", "selin", "emre", "selim", "hulya", "riza", "burak", "sevgi", "cengiz", "kemal", "savci", "polis"]
## Şehir halkı: sade beden.
const HALK := ["h_e1", "h_k1", "h_e2", "h_k2", "h_e4", "h_k4", "h_e3", "h_k3", "h_e5", "h_k5", "h_e6", "h_k6", "h_e7", "h_e8", "h_e9"]
const VARSAYILAN := "h_e1"

## Bekleme duruşu kişiye göre: kimi elini önde birleştirir, kimi kollarını kavuşturur.
const DURUS := {
	"baskomiser": "Idle", "murat": "Idle5", "leyla": "Idle", "baris": "Idle2", "selin": "Idle2", "emre": "Idle2", "selim": "Idle5",
	"hulya": "Idle4", "riza": "Idle2", "burak": "Idle4", "sevgi": "Idle2", "cengiz": "Idle3", "kemal": "Idle", "savci": "Idle", "polis": "Idle3",
}
## Kliplerin doğal hızları (kalça yüksekliği 1 m iken, m/sn).
const YURU_HIZ := 1.39
const KOS_HIZ := 4.95

static var _sahne := {}
static var _malzeme := {}
static var _hareket: AnimationLibrary

var model_id := VARSAYILAN
var konusuyor := false
## Uzaktaki kişiler seyrek oynatılır (bkz. ambient.gd): kaç karede bir ilerlesin.
var seyrek := 1

var _anim: AnimationPlayer
var _isk: Skeleton3D
var _current := ""
var _kalca := 0.9
var _birikim := 0.0
var _sayac := 0
var _kirp := 2.0
var _bak := Vector2.ZERO
var _bak_hedef := Vector2.ZERO
var _bak_sure := 0.0
var _agiz := 0.0
var _zaman := 0.0
var _cene := -1
var _goz: PackedInt32Array
var _kapak: PackedInt32Array


static func var_mi(id: String) -> bool:
	return id in ANA or id in HALK


static func _yukle(id: String) -> PackedScene:
	if not _sahne.has(id):
		_sahne[id] = load(DIR + id + ".glb")
	return _sahne[id]


static func _malzemeler(id: String) -> Array:
	if not _malzeme.has(id):
		var o := ShaderMaterial.new()
		o.shader = KISI
		o.set_shader_parameter("renk", load(DIR + id + "_renk.webp"))
		o.set_shader_parameter("normal", load(DIR + id + "_normal.webp"))
		var s := ShaderMaterial.new()
		s.shader = SAC
		s.set_shader_parameter("renk", load(DIR + id + "_sac.webp"))
		_malzeme[id] = [o, s]
	return _malzeme[id]


static func hareketler() -> AnimationLibrary:
	if _hareket == null:
		var n: Node = (load(DIR + "hareketler.glb") as PackedScene).instantiate()
		var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
		_hareket = ap.get_animation_library("").duplicate(true)
		for a in _hareket.get_animation_list():
			_hareket.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		n.free()
	return _hareket


## Modeli kurar. id: ANA ya da HALK içinden bir ad. ton: şehir halkında kıyafeti değiştiren renk
## (ten ve saç değişmez), aynı model sokakta iki kez görülünce ayırt edilsin diye.
func setup(id: String, ton := Color.WHITE) -> void:
	model_id = id if var_mi(id) else VARSAYILAN
	var inst: Node3D = _yukle(model_id).instantiate()
	add_child(inst)
	var mi: MeshInstance3D = inst.find_children("*", "MeshInstance3D", true, false)[0]
	var mal := _malzemeler(model_id)
	for i in mini(2, mi.mesh.get_surface_count()):
		mi.set_surface_override_material(i, mal[i])
	if ton != Color.WHITE:
		var m: ShaderMaterial = mal[0].duplicate()
		m.set_shader_parameter("ton", ton)
		mi.set_surface_override_material(0, m)
	mi.extra_cull_margin = 0.5
	_isk = inst.find_children("*", "Skeleton3D", true, false)[0]
	_kalca = _isk.get_bone_rest(_isk.find_bone("Kalca")).origin.y
	_isk.motion_scale = _kalca
	_cene = _isk.find_bone("Cene")
	_goz = [_isk.find_bone("GozL"), _isk.find_bone("GozR")]
	_kapak = [_isk.find_bone("KapakL"), _isk.find_bone("KapakR")]
	var contact := Gorsel.golge_lekesi(Vector2(0.95, 0.95), 0.55)
	contact.position.y = 0.02
	add_child(contact)
	_anim = AnimationPlayer.new()
	inst.add_child(_anim)
	_anim.root_node = _anim.get_path_to(inst)
	_anim.add_animation_library("", hareketler())
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var tohum := absi(hash(name)) + get_index()
	_kirp = 1.0 + float(tohum % 40) * 0.1
	play("Idle")
	_anim.seek(float(tohum % 80) * 0.1, true)
	_anim.advance(0.0)


## Göz hizasının yerden yüksekliği (m); kamera ve yüz resimleri buna göre bakar.
func bas_boyu() -> float:
	return _isk.get_bone_global_rest(_goz[0]).origin.y


## "Idle", "Walk", "Run", "Sitting", "SitTable", "SitTalk", "Talk", "Talk2", "Phone".
## "Idle" kişinin kendi duruşuna çevrilir.
func play(ad: String, blend := 0.25) -> void:
	if _anim == null:
		return
	if ad == "Idle":
		ad = DURUS.get(model_id, ["Idle", "Idle2", "Idle", "Idle5", "Idle3"][absi(hash(model_id)) % 5])
	if _current == ad or not _anim.has_animation(ad):
		return
	_anim.play(ad, blend)
	_anim.speed_scale = 1.0
	_current = ad


## Hıza göre durma, yürüme, koşma; adımlar yerde kaymasın diye oynatma hızı ayarlanır.
func set_speed(speed: float) -> void:
	if speed > 2.6:
		play("Run", 0.18)
		_anim.speed_scale = clampf(speed / (KOS_HIZ * _kalca), 0.7, 1.6)
	elif speed > 0.25:
		play("Walk")
		_anim.speed_scale = clampf(speed / (YURU_HIZ * _kalca), 0.5, 1.9)
	elif not konusuyor:
		play("Idle")


## Konuşma: el kol hareketi ve ağız. oturuyorsa otururken konuşur.
func konus(acik: bool) -> void:
	if konusuyor == acik:
		return
	konusuyor = acik
	if acik:
		play("SitTalk" if _current.begins_with("Sit") else ("Talk" if absi(hash(model_id)) % 2 == 0 else "Talk2"), 0.4)
	else:
		play("SitTable" if _current == "SitTalk" else "Idle", 0.5)


func _process(delta: float) -> void:
	if _anim == null or not is_visible_in_tree():
		return
	_birikim += delta
	_sayac += 1
	if _sayac < seyrek:
		return
	var dt := _birikim
	_sayac = 0
	_birikim = 0.0
	_anim.advance(dt)
	if seyrek > 1 or not (model_id in ANA):
		return
	_yuz(dt)


## Göz kırpma, bakış kayması, konuşurken çene.
func _yuz(dt: float) -> void:
	_zaman += dt
	_kirp -= dt
	var k := 0.0
	if _kirp < 0.16:
		k = 1.0 - absf(_kirp - 0.08) / 0.08
		if _kirp <= 0.0:
			_kirp = 1.6 + randf() * 3.6
	_bak_sure -= dt
	if _bak_sure <= 0.0:
		_bak_sure = 0.5 + randf() * 2.2
		_bak_hedef = Vector2(randf_range(-7.0, 7.0), randf_range(-3.0, 3.0)) if randf() < 0.6 else Vector2.ZERO
	_bak = _bak.lerp(_bak_hedef, clampf(dt * 18.0, 0.0, 1.0))
	for i in 2:
		_isk.set_bone_pose_rotation(_goz[i], Quaternion.from_euler(Vector3(deg_to_rad(_bak.y), deg_to_rad(_bak.x), 0.0)))
		_isk.set_bone_pose_rotation(_kapak[i], Quaternion(Vector3.RIGHT, deg_to_rad(clampf(k, 0.0, 1.0) * 30.0 + _bak.y * 0.5)))
	var h := 0.0
	if konusuyor:
		# hece ritmi: iki hızlı dalga, arada nefes boşluğu
		var bosluk := smoothstep(-0.5, 0.1, sin(_zaman * 1.35) + 0.45 * sin(_zaman * 0.53))
		h = (0.35 + 0.65 * absf(sin(_zaman * 8.3) * cos(_zaman * 3.1 + 0.7))) * bosluk
	_agiz = lerpf(_agiz, h, clampf(dt * 16.0, 0.0, 1.0))
	_isk.set_bone_pose_rotation(_cene, Quaternion(Vector3.RIGHT, deg_to_rad(_agiz * 9.0)))
