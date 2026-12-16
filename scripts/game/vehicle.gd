## Ekip aracı: oyuncu binip sürebilir ya da haritadan seçilen yere yol ağı üzerinden kendiliğinden gider.
## Model: KayKit City Builder Bits "car_police" (CC0).
extends CharacterBody3D

signal arrived

const MAX_SPEED := 17.0
const AUTO_SPEED := 15.0
const ACCEL := 14.0
const BRAKE := 22.0
const TURN_RATE := 2.6  # rad/sn
## Araç gövdesi y=0'da; tekerlekler yol asfaltına (city.ROAD_Y) bassın diye model yükseltilir.
const CAR_MODEL_Y := 0.155

var speed := 0.0
## Sürücü girişi (düğmeler ya da klavye): gaz/fren −1..1 (eksi: fren, durunca geri vites), direksiyon −1..1 (artı: sağa).
var throttle_input := 0.0
var steer_input := 0.0
var occupied := false
var auto_points := PackedVector3Array()
var _auto_i := 0
var _wheels: Array[Node3D] = []
var _lights: Array[MeshInstance3D] = []
var _blink := 0.0


func setup(city) -> void:
	collision_layer = 2
	collision_mask = 1 | 2  # binalar ve trafikteki arabalar (içlerinden geçmesin)
	var m: Node3D = city.model("sehir/car_police")
	m.position.y = CAR_MODEL_Y
	add_child(m)
	for n in m.find_children("*wheel*", "Node3D", true, false):
		_wheels.append(n)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.1, 1.6, 4.6)
	cs.shape = bs
	cs.position = Vector3(0, 0.9, 0)
	add_child(cs)
	# tepe lambaları (yanıp söner)
	for i in 2:
		var l := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.35, 0.16, 0.3)
		l.mesh = bm
		l.position = Vector3(-0.3 + i * 0.6, 2.18, 0.1)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.2, 0.4, 1.0) if i == 0 else Color(1.0, 0.2, 0.2)
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 0.0
		l.material_override = mat
		add_child(l)
		_lights.append(l)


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
	for w in _wheels:
		w.rotate_x(speed * delta / 0.36)
	_blink += delta
	var on := occupied or is_auto()
	for i in _lights.size():
		var mat: StandardMaterial3D = _lights[i].material_override
		mat.emission_energy_multiplier = (3.0 if (int(_blink * 3.0) % 2 == i) else 0.2) if on else 0.0


## Kapı yanında inme noktası.
func exit_point() -> Vector3:
	return global_position + global_transform.basis.x * -2.2
