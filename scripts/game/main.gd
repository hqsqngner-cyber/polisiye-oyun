## Oyunu başlatır: vakayı JSON'dan yükler, low-poly 3D olay yeri sahnesini kurar, kamerayı ve arayüzü ekler.
extends Node3D

const CaseSession := preload("res://scripts/core/case_session.gd")
const OrbitCamera := preload("res://scripts/game/orbit_camera.gd")
const GameUI := preload("res://scripts/game/game_ui.gd")

const DEFAULT_CASE := "res://vakalar/bolum1_kapanis_saati.json"
const TAP_SLOP := 14.0  # piksel; bundan az kayan dokunuş "dokunma" sayılır

@export_file("*.json") var case_path := DEFAULT_CASE

var data: Dictionary
var session: CaseSession
var cam: Camera3D
var ui: GameUI

var _scene_root: Node3D
## nesne kimliği -> MeshInstance3D
var _objects := {}
var _defs := {}
var _materials := {}

# dokunma takibi
var _pointer_down := false
var _dragged := false
var _pointer_start := Vector2.ZERO
var _touches := {}
var _pinch_distance := 0.0


func _ready() -> void:
	Engine.max_fps = 30
	DisplayServer.screen_set_keep_on(true)

	data = CaseSession.load_case(case_path)
	if data.is_empty():
		push_error("Vaka dosyası bulunamadı: " + case_path)
		return
	for e in CaseSession.validate(data):
		push_error("Vaka verisi: " + e)

	_setup_environment()
	ui = GameUI.new()
	add_child(ui)
	ui.init(self)
	# Bulut testinde (emülatör) oyunun açıldığını günlükten anlamak için işaret.
	print("SON_IFADE_HAZIR ekran=%s pencere=%s" % [get_viewport().get_visible_rect().size, DisplayServer.window_get_size()])


## Vakayı baştan başlatır: önce başkomiser özellik seçimi, sonra brifing.
func restart() -> void:
	session = null
	if _scene_root:
		_scene_root.queue_free()
		_scene_root = null
	_objects.clear()
	_defs.clear()
	ui.init(self)


## Seçilen başkomiser özellikleriyle vakayı başlatır ve sahneyi kurar.
func start_case(player_traits: Array) -> void:
	session = CaseSession.new(data, player_traits)
	_build_scene()
	refresh_visibility()
	print("SON_IFADE_VAKA_BASLADI ozellikler=%s" % [player_traits])


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.09, 0.16)  # gece laciverti
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.43, 0.52)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.07, 0.09, 0.16)
	env.fog_density = 0.012
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var moon := DirectionalLight3D.new()
	moon.name = "AyIsigi"
	moon.light_color = Color(0.75, 0.8, 1.0)
	moon.light_energy = 0.7
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-50.0, 150.0, 0.0)
	add_child(moon)

	# İç mekânın sarı ışığı
	var lamp := OmniLight3D.new()
	lamp.name = "FirinLambasi"
	lamp.light_color = Color(1.0, 0.82, 0.55)
	lamp.omni_range = 12.0
	lamp.light_energy = 1.6
	lamp.position = Vector3(0.0, 2.8, -0.5)
	add_child(lamp)

	cam = OrbitCamera.new()
	cam.name = "Kamera"
	cam.near = 0.1
	cam.far = 100.0
	cam.fov = 50.0
	add_child(cam)
	cam.make_current()


## Vaka verisindeki konumlar soldan-elli (Unity) düzende yazıldı; Godot'ta z ekseni ters çevrilir.
static func _vec(a, fallback: Vector3) -> Vector3:
	if a is Array and a.size() >= 3:
		return Vector3(a[0], a[1], -float(a[2]))
	return fallback


func _mesh_for(shape: String) -> Mesh:
	match shape:
		"silindir":
			var m := CylinderMesh.new()
			m.top_radius = 0.5
			m.bottom_radius = 0.5
			m.height = 2.0
			m.radial_segments = 8
			m.rings = 1
			return m
		"kure":
			var m := SphereMesh.new()
			m.radius = 0.5
			m.height = 1.0
			m.radial_segments = 8
			m.rings = 4
			return m
		"kapsul":
			var m := CapsuleMesh.new()
			m.radius = 0.5
			m.height = 2.0
			m.radial_segments = 8
			m.rings = 2
			return m
	return BoxMesh.new()


func _material(color_hex: String) -> StandardMaterial3D:
	var key := color_hex if color_hex != "" else "#FFFFFF"
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color.from_string(key, Color.WHITE)
		mat.roughness = 0.9
		mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED  # mat, stilize görünüm
		_materials[key] = mat
	return _materials[key]


func _build_scene() -> void:
	_scene_root = Node3D.new()
	_scene_root.name = "OlayYeri"
	add_child(_scene_root)
	for def in CaseSession.arr(data, "sceneObjects"):
		var mi := MeshInstance3D.new()
		mi.name = def.id
		mi.mesh = _mesh_for(CaseSession.s(def, "shape"))
		mi.material_override = _material(CaseSession.s(def, "color"))
		mi.position = _vec(def.get("position"), Vector3.ZERO)
		mi.scale = _vec(def.get("scale"), Vector3(1, 1, -1)).abs()
		mi.rotation_degrees.y = -float(def.get("rotationY", 0.0))
		_scene_root.add_child(mi)
		if CaseSession.s(def, "characterId") != "":
			_add_character_details(mi)
		_objects[def.id] = mi
		_defs[def.id] = def


## Kapsül karakterlere low-poly baş ve burun ekler; kimin nereye baktığı görünsün.
func _add_character_details(body: MeshInstance3D) -> void:
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.36
	sm.height = 0.72
	sm.radial_segments = 8
	sm.rings = 4
	head.mesh = sm
	head.material_override = _material("#E3B896")
	head.position = Vector3(0, 1.0, 0)
	head.scale = Vector3(1.0 / body.scale.x, 1.0 / body.scale.y, 1.0 / body.scale.z) * 0.6
	body.add_child(head)


## Sonradan bulunan tanık gibi koşullu nesneleri gösterir/gizler.
func refresh_visibility() -> void:
	if session == null:
		return
	for id in _objects:
		_objects[id].visible = session.is_visible(_defs[id])


## Görünen, dokunulabilir nesneler: [[tanım, MeshInstance3D], ...]
func interactables() -> Array:
	var out := []
	for id in _objects:
		var def: Dictionary = _defs[id]
		if not def.get("decor", false) and _objects[id].visible:
			out.append([def, _objects[id]])
	return out


## Ekran noktasından dokunulan etkileşimli nesneyi bulur (fizik motoru olmadan, ışın-kutu testiyle).
func pick(screen_point: Vector2) -> Dictionary:
	var origin := cam.project_ray_origin(screen_point)
	var dir := cam.project_ray_normal(screen_point)
	var best := {}
	var best_dist := INF
	for pair in interactables():
		var mi: MeshInstance3D = pair[1]
		var inv := mi.global_transform.affine_inverse()
		var lo: Vector3 = inv * origin
		var ld: Vector3 = inv.basis * dir
		var aabb := mi.mesh.get_aabb().grow(0.15)
		var hit = aabb.intersects_ray(lo, ld)
		if hit != null:
			var d := origin.distance_to(mi.global_transform * hit)
			if d < best_dist:
				best_dist = d
				best = pair[0]
	return best


func world_label_position(mi: MeshInstance3D) -> Vector3:
	return mi.global_position + Vector3.UP * (mi.scale.y + 0.4)


# ---------- Dokunma ve fare ----------

func _input(event: InputEvent) -> void:
	# Deneme (debug) sürümünde dokunuşları günlüğe yaz: bulut testinde dokunma noktalarını doğrulamak için.
	if OS.is_debug_build() and event is InputEventScreenTouch:
		print("SON_IFADE_DOKUNMA %s %s" % [event.position, "bas" if event.pressed else "birak"])

func _unhandled_input(event: InputEvent) -> void:
	if session == null or not ui.scene_input_allowed():
		_pointer_down = false
		return

	# İki parmakla yakınlaştırma
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		if _touches.size() == 2:
			_pinch_distance = _pinch_span()
			_dragged = true  # kıstırma sırasında dokunma sayılmaz
		return
	if event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() == 2:
			var now := _pinch_span()
			cam.zoom_by((_pinch_distance - now) * 0.02)
			_pinch_distance = now
		return
	if event is InputEventMagnifyGesture:
		cam.zoom_by((1.0 - event.factor) * 8.0)
		return

	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed: cam.zoom_by(-0.8)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed: cam.zoom_by(0.8)
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					_pointer_down = true
					_dragged = _touches.size() >= 2
					_pointer_start = event.position
				elif _pointer_down:
					_pointer_down = false
					if not _dragged and _touches.size() < 2:
						var def := pick(event.position)
						if not def.is_empty():
							ui.on_scene_object_tapped(def)
	elif event is InputEventMouseMotion and _pointer_down:
		if _touches.size() >= 2:
			return
		if event.position.distance_to(_pointer_start) > TAP_SLOP:
			_dragged = true
		if _dragged:
			cam.rotate_by(event.relative)


func _pinch_span() -> float:
	var pts := _touches.values()
	return (pts[0] as Vector2).distance_to(pts[1])
