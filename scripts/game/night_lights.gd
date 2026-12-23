## Gece ışıkları: telefonda aynı anda az sayıda gerçek ışık çizilebildiği için sokak lambalarının yalnızca
## bakılan yere en yakın birkaçında gerçek ışık yanar; uzaktakilerde ışık lekesi ve hale görünür (city.gd).
extends Node3D

const COUNT := 4
const NEAR := 24.0
const FAR := 34.0

var night := 0.0
var _points := PackedVector3Array()
var _lights: Array[OmniLight3D] = []
var _slot := PackedInt32Array()
var _tick := 0.0


func setup(points: PackedVector3Array) -> void:
	_points = points
	for i in COUNT:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.70, 0.38)
		l.omni_range = 13.0
		l.omni_attenuation = 1.1
		l.light_energy = 0.0
		l.visible = false
		add_child(l)
		_lights.append(l)
		_slot.append(-1)


func _process(delta: float) -> void:
	if night <= 0.01 or not is_visible_in_tree():
		for l in _lights:
			l.visible = false
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# kameranın baktığı yer (yaklaşık): önündeki zemin
	var f := -cam.global_transform.basis.z
	var look := cam.global_position + f * minf(cam.global_position.y / maxf(-f.y, 0.2), 25.0)
	look.y = 0.0
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.25
		_assign(look)
	for i in COUNT:
		var l := _lights[i]
		l.visible = _slot[i] >= 0
		if l.visible:
			var d := Vector2(l.position.x - look.x, l.position.z - look.z).length()
			l.light_energy = 2.4 * night * (1.0 - smoothstep(NEAR, FAR, d))


func _assign(look: Vector3) -> void:
	var order := []
	for i in _points.size():
		var d := Vector2(_points[i].x - look.x, _points[i].z - look.z).length()
		if d < FAR:
			order.append([d, i])
	order.sort()
	var want := PackedInt32Array()
	for o in order.slice(0, COUNT):
		want.append(o[1])
	# yerini koruyan ışıklar titremesin: yalnızca değişenler yeni lambaya geçer
	for i in COUNT:
		if not want.has(_slot[i]):
			_slot[i] = -1
	for w in want:
		if not _slot.has(w):
			var free := _slot.find(-1)
			_slot[free] = w
			_lights[free].position = _points[w] + Vector3.DOWN * 0.25
