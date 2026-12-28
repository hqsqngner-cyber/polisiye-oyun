## Ekip aracı: oyuncu binip sürebilir ya da haritadan seçilen yere yol ağı üzerinden kendiliğinden gider.
## Görüntü: araba.gd'deki "polis" (gri, dört kapılı sivil ekip aracı); tavanda mıknatıslı tepe lambası.
extends CharacterBody3D

signal arrived

const MAX_SPEED := 17.0
const AUTO_SPEED := 15.0
const ACCEL := 14.0
const BRAKE := 22.0
const TURN_RATE := 2.6  # rad/sn
const Araba := preload("res://scripts/game/araba.gd")
const Gorsel := preload("res://scripts/game/gorsel.gd")
const BOYA := Color("#777D83")
const PLAKA := "82 KE 155"

var speed := 0.0
## Sürücü girişi (düğmeler ya da klavye): gaz/fren −1..1 (eksi: fren, durunca geri vites), direksiyon −1..1 (artı: sağa).
var throttle_input := 0.0
var steer_input := 0.0
var occupied := false
var auto_points := PackedVector3Array()
var _auto_i := 0
var araba: Araba
var _lamba: MeshInstance3D
var _lamba_hale: MeshInstance3D
var _lamba_isik: OmniLight3D
var _far: SpotLight3D
var _direksiyon := 0.0
var _onceki_yaw := 0.0
var _onceki_hiz := 0.0
var _yatis := Vector2.ZERO
var _fren := false
var _blink := 0.0
## Olay yerinde park hâlindeyken de tepe lambası yanar (ilk kez sürülene kadar).
var olay_yerinde := false


func setup(city) -> void:
	collision_layer = 2
	collision_mask = 1 | 2  # binalar ve trafikteki arabalar (içlerinden geçmesin)
	araba = Araba.new()
	araba.kur("polis", BOYA, PLAKA, 0.8, true)
	araba.position.y = city.ROAD_Y
	araba.gece_isiklari()
	add_child(araba)
	var b: Dictionary = araba.bilgi
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(float(b.en) + 0.1, 1.6, float(b.boy) + 0.1)
	cs.shape = bs
	cs.position = Vector3(0, 0.9, 0)
	add_child(cs)
	# mıknatıslı tepe lambası: sürücü tarafında, mavi
	var kok := Node3D.new()
	kok.position = Vector3(0.30, float(b.lamba[0]) - 0.012, float(b.lamba[1]) + 0.02)
	araba.add_child(kok)
	var taban := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.085
	tm.bottom_radius = 0.10
	tm.height = 0.05
	taban.mesh = tm
	taban.position.y = 0.02
	taban.material_override = Gorsel.duz(Color("#16181B"), 0.5)
	kok.add_child(taban)
	_lamba = MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.072
	cm.height = 0.21
	_lamba.mesh = cm
	_lamba.position.y = 0.085
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#1B4FD0")
	mat.roughness = 0.12
	mat.emission_enabled = true
	mat.emission = Color("#2E6BFF")
	mat.emission_energy_multiplier = 0.0
	_lamba.material_override = mat
	kok.add_child(_lamba)
	_lamba_hale = Gorsel.hale(1.5, Color("#3C78FF"), 0.9, true)
	_lamba_hale.position.y = 0.14
	_lamba_hale.visible = false
	kok.add_child(_lamba_hale)
	_lamba_isik = OmniLight3D.new()
	_lamba_isik.light_color = Color("#3C78FF")
	_lamba_isik.omni_range = 9.0
	_lamba_isik.light_energy = 0.0
	_lamba_isik.position = Vector3(0, 0.55, 0)
	_lamba_isik.visible = false
	kok.add_child(_lamba_isik)
	_far = SpotLight3D.new()
	_far.light_color = Color(1.0, 0.90, 0.72)
	_far.spot_range = 20.0
	_far.spot_angle = 34.0
	_far.spot_attenuation = 0.8
	_far.light_energy = 0.0
	_far.visible = false
	_far.position = Vector3(0, float(b.far[0]) + 0.1, float(b.far[1]))
	_far.rotation = Vector3(-0.10, PI, 0)
	araba.add_child(_far)
	_onceki_yaw = rotation.y


## Gece farlar yanar (0 gündüz, 1 gece).
func set_night(f: float) -> void:
	_far.visible = f > 0.08
	_far.light_energy = 5.0 * f


func forward() -> Vector3:
	return global_transform.basis.z  # model önü +z


func is_auto() -> bool:
	return _auto_i < auto_points.size()


func start_auto(points: PackedVector3Array) -> void:
	auto_points = points
	_auto_i = 0


func stop_auto() -> void:
	auto_points = PackedVector3Array()
	_auto_i = 0
	speed = 0.0


func _physics_process(delta: float) -> void:
	var want_dir := Vector2.ZERO
	var throttle := 0.0
	if is_auto():
		var target := auto_points[_auto_i]
		var to := Vector2(target.x - global_position.x, target.z - global_position.z)
		var reach := 3.5 if _auto_i < auto_points.size() - 1 else 1.5
		if to.length() < reach:
			_auto_i += 1
			if not is_auto():
				speed = 0.0
				velocity = Vector3.ZERO
				arrived.emit()
				return
		want_dir = to.normalized()
		var last := _auto_i >= auto_points.size() - 1
		throttle = clampf(to.length() / 12.0, 0.25, 1.0) if last else 1.0
		throttle *= AUTO_SPEED / MAX_SPEED
	elif occupied:
		_manual(delta)
		return

	var fwd := forward()
	var fwd2 := Vector2(fwd.x, fwd.z)
	if want_dir != Vector2.ZERO:
		var ang := fwd2.angle_to(want_dir)
		# geri vites: istenen yön tam arkadaysa ve araç yavaşsa
		if absf(ang) > 2.6 and speed < 2.0 and not is_auto():
			speed = move_toward(speed, -5.0, ACCEL * delta)
		else:
			var turn := clampf(ang, -TURN_RATE * delta, TURN_RATE * delta) * clampf(absf(speed) / 4.0, 0.2, 1.0)
			rotation.y -= turn
			var target_speed := MAX_SPEED * throttle * clampf(1.0 - absf(ang) / PI, 0.35, 1.0)
			speed = move_toward(speed, target_speed, ACCEL * delta)
	else:
		speed = move_toward(speed, 0.0, BRAKE * delta)
	velocity = forward() * speed
	velocity.y = 0.0
	move_and_slide()
	if get_slide_collision_count() > 0 and absf(speed) > 3.0:
		speed *= 0.6
	_animate(delta)


## Elle sürüş: gaz, fren/geri ve direksiyon. Direksiyon hızla birlikte etkili olur (durağanken dönmez).
func _manual(delta: float) -> void:
	var t := clampf(throttle_input, -1.0, 1.0)
	if t > 0.05:
		speed = move_toward(speed, MAX_SPEED * t, ACCEL * delta) if speed >= -0.5 else move_toward(speed, 0.0, BRAKE * delta)
	elif t < -0.05:
		if speed > 0.5:
			speed = move_toward(speed, 0.0, BRAKE * delta)  # fren
		else:
			speed = move_toward(speed, -6.0, ACCEL * 0.6 * delta)  # geri vites
	else:
		speed = move_toward(speed, 0.0, 5.0 * delta)  # gazdan ayak çekilince yavaşlar
	var steer := clampf(steer_input, -1.0, 1.0)
	rotation.y -= steer * TURN_RATE * delta * clampf(speed / 6.0, -1.0, 1.0)
	velocity = forward() * speed
	velocity.y = 0.0
	move_and_slide()
	if get_slide_collision_count() > 0 and absf(speed) > 3.0:
		speed *= 0.6
	_animate(delta)


func _animate(delta: float) -> void:
	if delta <= 0.0:
		return
	# ön tekerlekler gerçek dönüşe göre sapar; gövde ivmeyle hafifçe yatar
	var donus := wrapf(rotation.y - _onceki_yaw, -PI, PI) / delta
	_onceki_yaw = rotation.y
	var hedef := clampf(donus * 2.6 / maxf(absf(speed), 2.0), -0.6, 0.6)
	if occupied and not is_auto() and absf(speed) < 1.5:
		hedef = -steer_input * 0.5
	_direksiyon = lerpf(_direksiyon, hedef, clampf(delta * 8.0, 0.0, 1.0))
	araba.don(speed * delta / Araba.TEKER_YARICAPI, _direksiyon)
	var ivme := (speed - _onceki_hiz) / delta
	_onceki_hiz = speed
	var yatis := Vector2(clampf(-ivme * 0.0018, -0.03, 0.03), clampf(donus * speed * 0.0022, -0.035, 0.035))
	_yatis = _yatis.lerp(yatis, clampf(delta * 6.0, 0.0, 1.0))
	araba.rotation = Vector3(_yatis.x, 0.0, _yatis.y)
	var fren := (occupied and throttle_input < -0.05) or ivme < -6.0
	if fren != _fren:
		_fren = fren
		araba.fren(fren)
	# tepe lambası: saniyede iki kez çift çakar
	if occupied or is_auto():
		olay_yerinde = false
	var on := occupied or is_auto() or olay_yerinde
	_blink = fmod(_blink + delta, 0.5)
	var cak := 1.0 if on and (_blink < 0.08 or (_blink > 0.15 and _blink < 0.23)) else 0.0
	(_lamba.material_override as StandardMaterial3D).emission_energy_multiplier = cak * 5.0 + (0.4 if on else 0.0)
	_lamba_hale.visible = cak > 0.0
	_lamba_isik.visible = on
	_lamba_isik.light_energy = cak * 3.5


## Kapı yanında inme noktası.
func exit_point() -> Vector3:
	return global_position + global_transform.basis.x * -2.2
