## Oyunu başlatır: vakayı JSON'dan yükler, Kıyıkent şehrini kurar, kişileri ve delilleri yerlerine koyar,
## oyuncuyu, ekip aracını, kamerayı ve arayüzü ekler. Dokunmatik giriş (joystick, sürükleme, dokunma) burada işlenir.
extends Node3D

const CaseSession := preload("res://scripts/core/case_session.gd")
const City := preload("res://scripts/game/city.gd")
const Person := preload("res://scripts/game/person.gd")
const Vehicle := preload("res://scripts/game/vehicle.gd")
const FollowCamera := preload("res://scripts/game/follow_camera.gd")
const Ambient := preload("res://scripts/game/ambient.gd")
const GameUI := preload("res://scripts/game/game_ui.gd")
const DemoTour := preload("res://scripts/game/demo_tour.gd")

const DEFAULT_CASE := "res://vakalar/bolum1_kapanis_saati.json"
const TAP_SLOP := 16.0  # piksel; bundan az kayan dokunuş "dokunma" sayılır
const WALK_SPEED := 5.2
const RUN_SPEED := 8.0
const INTERACT_RANGE := 2.8
const LABEL_RANGE := 26.0
const PLAYER_MODEL := "erkek_takim"
const PLAYER_COLOR := "#8A5A2B"  # kahverengi pardösü
const TRAVEL_FLUSH_METERS := 4.0

@export_file("*.json") var case_path := DEFAULT_CASE

var data: Dictionary
var session: CaseSession
var cam: FollowCamera
var ui: GameUI
var city: City
var player: CharacterBody3D
var player_person: Person
var car: Vehicle
var ambient: Ambient
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var in_car := false
## Haritadan seçilen hedef: {place, label, position}
var target := {}

var _world: Node3D
## nesne kimliği -> Node3D
var _objects := {}
var _defs := {}
## nesne kimliği -> yerel AABB (dokunma ve etiket için)
var _pick_boxes := {}
var _materials := {}
var _target_marker: Node3D
var _walk_to := Vector3.INF
var _walk_then: Callable
var _walk_stuck := 0.0
var _walk_accum := 0.0
var _drive_accum := 0.0
var _last_player_pos := Vector3.ZERO
var _last_car_pos := Vector3.ZERO
var _hidden_occluders: Array = []
var _last_hour := -1.0

# giriş takibi
var joy_vector := Vector2.ZERO
var _joy_index := -2  # -2: yok, -1: fare
var _joy_center := Vector2.ZERO
var _touch_seen := false
var _touches := {}
var _touch_start := {}
var _touch_time := {}
var _touch_dragged := {}
var _pinch_distance := 0.0
var _mouse_down := false
var _mouse_start := Vector2.ZERO
var _mouse_dragged := false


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
	city = City.new()
	city.name = "Kiyikent"
	add_child(city)
	city.build()

	cam = FollowCamera.new()
	cam.name = "Kamera"
	cam.near = 0.2
	cam.far = 260.0
	cam.fov = 55.0
	add_child(cam)
	cam.make_current()
	# özellik seçimi ekranının arkasında şehir manzarası
	var view := Node3D.new()
	view.position = city.place_entrance("firin")
	add_child(view)
	cam.follow = view
	cam.distance = 30.0
	cam.pitch = 35.0

	ui = GameUI.new()
	add_child(ui)
	ui.init(self)
	# Bulut testinde (emülatör) oyunun açıldığını günlükten anlamak için işaret.
	print("SON_IFADE_HAZIR ekran=%s pencere=%s kullanici=%s" % [get_viewport().get_visible_rect().size, DisplayServer.window_get_size(), OS.get_user_data_dir()])
	if DemoTour.requested():
		var tour := DemoTour.new()
		add_child(tour)
		tour.run(self)


## Vakayı baştan başlatır: önce başkomiser özellik seçimi, sonra brifing.
func restart() -> void:
	session = null
	if _world:
		_world.queue_free()
		_world = null
	if player:
		player.queue_free()
		player = null
	if car:
		car.queue_free()
		car = null
	if ambient:
		ambient.queue_free()
		ambient = null
	in_car = false
	target = {}
	_objects.clear()
	_defs.clear()
	_pick_boxes.clear()
	ui.init(self)


## Seçilen başkomiser özellikleriyle vakayı başlatır; kişileri, delilleri, oyuncuyu ve aracı yerleştirir.
func start_case(player_traits: Array) -> void:
	session = CaseSession.new(data, player_traits)
	_world = Node3D.new()
	_world.name = "Vaka"
	add_child(_world)
	_build_case_objects()

	player = CharacterBody3D.new()
	player.name = "Baskomiser"
	player.collision_layer = 4
	player.collision_mask = 1 | 2 | 8
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	player.add_child(cs)
	player_person = Person.new()
	player.add_child(player_person)
	player_person.setup(PLAYER_MODEL, Color(PLAYER_COLOR))
	player.add_child(_make_player_ring())
	add_child(player)
	player.global_position = city.place_point("firin", Vector3(0.3, 0, 5.6))
	player_person.rotation.y = city.place_yaw("firin")  # fırına dönük

	car = Vehicle.new()
	car.name = "EkipAraci"
	add_child(car)
	car.setup(city)
	car.global_position = city.place_point("firin", Vector3(-3.5, 0, 7.6))
	car.rotation.y = city.place_yaw("firin") - PI / 2.0
	car.arrived.connect(_on_car_arrived)

	ambient = Ambient.new()
	add_child(ambient)
	ambient.setup(self)

	_target_marker = _make_target_marker()
	add_child(_target_marker)

	cam.follow = player
	cam.distance = 12.5
	cam.pitch = 48.0
	cam.yaw = rad_to_deg(city.place_yaw("firin"))
	_last_player_pos = player.global_position
	_last_car_pos = car.global_position
	refresh_visibility()
	print("SON_IFADE_VAKA_BASLADI ozellikler=%s" % [player_traits])


func _setup_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#5D8FC9")
	sky_mat.sky_horizon_color = Color("#F2C58C")
	sky_mat.ground_horizon_color = Color("#C9B79C")
	sky_mat.ground_bottom_color = Color("#6E6A60")
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = Color("#C9D3DE")
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.name = "Gunes"
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	_update_daylight(6.5)


## Günün saatine göre güneşin açısı ve gökyüzü rengi (sabah 06.30'da alçak, öğlen tepede, akşam turuncu).
func _update_daylight(hour: float) -> void:
	var h := fmod(hour, 24.0)
	var day := clampf(sin((h - 6.0) / 12.0 * PI), -0.3, 1.0)  # 6'da 0, 12'de 1, 18'de 0
	var elev := lerpf(8.0, 62.0, maxf(day, 0.0))
	sun.rotation_degrees = Vector3(-elev, 35.0 + (h - 12.0) * 8.0, 0.0)
	var warm := 1.0 - clampf(day * 1.6, 0.0, 1.0)
	sun.light_color = Color(1.0, 0.93, 0.82).lerp(Color(1.0, 0.68, 0.42), warm)
	sun.light_energy = lerpf(0.35, 1.15, clampf(day + 0.2, 0.0, 1.0))
	if day < 0.0:
		sun.light_energy = 0.15
	sky_mat.sky_top_color = Color("#2A4E86").lerp(Color("#5D8FC9"), clampf(day * 1.4, 0.0, 1.0))
	sky_mat.sky_horizon_color = Color("#F0A46A").lerp(Color("#CFE0EE"), clampf(day * 1.3, 0.0, 1.0))
	env.ambient_light_energy = lerpf(0.45, 0.95, clampf(day + 0.1, 0.0, 1.0))


# ---------- Vaka nesneleri ----------

static func _vec(a, fallback: Vector3) -> Vector3:
	if a is Array and a.size() >= 3:
		return Vector3(a[0], a[1], a[2])
	return fallback


func _material(color_hex: String) -> StandardMaterial3D:
	var key := color_hex if color_hex != "" else "#FFFFFF"
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color.from_string(key, Color.WHITE)
		mat.roughness = 0.8
		_materials[key] = mat
	return _materials[key]


func _mesh_for(shape: String) -> Mesh:
	match shape:
		"kure":
			var m := SphereMesh.new()
			m.radius = 0.5
			m.height = 1.0
			return m
		"silindir":
			var m := CylinderMesh.new()
			m.top_radius = 0.5
			m.bottom_radius = 0.5
			m.height = 1.0
			return m
	var b := BoxMesh.new()
	return b


func _build_case_objects() -> void:
	for def in CaseSession.arr(data, "sceneObjects"):
		var place := CaseSession.s(def, "place")
		if place == "":
			place = "firin"
		var pos := city.place_point(place, _vec(def.get("position"), Vector3.ZERO))
		var yaw := city.place_yaw(place) - deg_to_rad(float(def.get("rotationY", 0.0)))
		var node: Node3D
		var box: AABB
		var cid := CaseSession.s(def, "characterId")
		if cid != "":
			var ch := session.get_character(cid)
			var p := Person.new()
			p.setup(CaseSession.s(ch, "model"), Color.from_string(CaseSession.s(ch, "color"), Color.GRAY))
			var body := StaticBody3D.new()
			body.collision_layer = 8
			var cs := CollisionShape3D.new()
			var cap := CapsuleShape3D.new()
			cap.radius = 0.35
			cap.height = 1.8
			cs.shape = cap
			cs.position = Vector3(0, 0.9, 0)
			body.add_child(cs)
			p.add_child(body)
			node = p
			# kişi modelinin önü +z; veri açısı 0 = yerin önüne (sokağa) bakar
			node.rotation.y = yaw + PI
			box = AABB(Vector3(-0.45, 0, -0.45), Vector3(0.9, 1.9, 0.9))
		elif CaseSession.s(def, "model") != "":
			var sc = def.get("scale")
			node = city.model(CaseSession.s(def, "model"), float(sc) if (sc is float or sc is int) else 1.0)
			node.rotation.y = yaw
			box = _local_aabb(node)
			if not def.get("decor", false):
				box = box.grow(0.2)
		else:
			var mi := MeshInstance3D.new()
			mi.mesh = _mesh_for(CaseSession.s(def, "shape"))
			mi.material_override = _material(CaseSession.s(def, "color"))
			var sc := _vec(def.get("scale"), Vector3.ONE)
			mi.scale = sc
			mi.rotation.y = yaw
			node = mi
			var g := Vector3(0.25, 0.25, 0.25) / sc.max(Vector3(0.02, 0.02, 0.02))
			box = AABB(Vector3(-0.5, -0.5, -0.5) - g, Vector3.ONE + g * 2.0)
		node.name = def.id
		node.position = pos
		_world.add_child(node)
		_objects[def.id] = node
		_defs[def.id] = def
		_pick_boxes[def.id] = box
		if not def.get("decor", false) and cid == "":
			_add_evidence_glint(node, def)


## Nesnenin kendi düzlemindeki sınır kutusu.
func _local_aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var c: Node = mi
		while c != n:
			xf = (c as Node3D).transform * xf
			c = c.get_parent()
		var a: AABB = xf * (mi as MeshInstance3D).get_aabb()
		if first:
			out = a
			first = false
		else:
			out = out.merge(a)
	return out


## İncelenmemiş delilin üstünde hafifçe parlayan bir halka (göz yormasın diye küçük).
func _add_evidence_glint(node: Node3D, def: Dictionary) -> void:
	var g := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.22
	tm.outer_radius = 0.28
	g.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.85, 0.35, 0.8)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.8, 0.3)
	mat.emission_energy_multiplier = 1.5
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	g.material_override = mat
	g.name = "Parilti"
	g.top_level = true
	node.add_child(g)
	var b := pick_box(def.id)
	g.global_position = node.global_transform * Vector3(b.get_center().x, b.position.y, b.get_center().z) + Vector3.UP * 0.06
	if g.global_position.y > 0.4:
		g.global_position.y += 0.0


## Oyuncunun ayağının altındaki mavi halka: kalabalıkta kendini kolayca bulsun.
func _make_player_ring() -> Node3D:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.68
	tm.rings = 24
	ring.mesh = tm
	ring.scale = Vector3(1, 0.05, 1)
	ring.position = Vector3(0, 0.04, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.6, 1.0, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(0.25, 0.6, 1.0)
	mat.emission_energy_multiplier = 0.8
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.name = "OyuncuHalkasi"
	return ring


func _make_target_marker() -> Node3D:
	var root := Node3D.new()
	root.name = "HedefIsareti"
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.5
	cm.height = 24.0
	cm.radial_segments = 12
	beam.mesh = cm
	beam.position = Vector3(0, 12, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.75, 0.2, 0.28)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam)
	var lbl := Label3D.new()
	lbl.name = "Yazi"
	lbl.font_size = 80
	lbl.pixel_size = 0.014
	lbl.outline_size = 16
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.position = Vector3(0, 6, 0)
	lbl.modulate = Color(1.0, 0.85, 0.4)
	root.add_child(lbl)
	root.visible = false
	return root


## Haritadan bir hedef seçer (yer ya da kişinin bulunduğu yer). Boş sözlük hedefi kaldırır.
func set_target(place_id: String, label: String) -> void:
	if place_id == "":
		target = {}
		_target_marker.visible = false
		return
	target = {"place": place_id, "label": label, "position": city.place_entrance(place_id)}
	_target_marker.visible = true
	_target_marker.global_position = target.position
	(_target_marker.get_node("Yazi") as Label3D).text = label


## Sonradan bulunan tanık gibi koşullu nesneleri gösterir/gizler.
func refresh_visibility() -> void:
	if session == null:
		return
	for id in _objects:
		var vis := session.is_visible(_defs[id])
		_objects[id].visible = vis
		for c in _objects[id].get_children():
			if c is CollisionObject3D:
				(c as CollisionObject3D).process_mode = Node.PROCESS_MODE_INHERIT if vis else Node.PROCESS_MODE_DISABLED
				for s in c.get_children():
					if s is CollisionShape3D:
						(s as CollisionShape3D).disabled = not vis
		var glint = _objects[id].get_node_or_null("Parilti")
		if glint:
			glint.visible = vis and not session.is_inspected(id)


## Görünen, dokunulabilir nesneler: [[tanım, düğüm], ...]
func interactables() -> Array:
	var out := []
	for id in _objects:
		var def: Dictionary = _defs[id]
		if not def.get("decor", false) and _objects[id].visible:
			out.append([def, _objects[id]])
	return out


func pick_box(id: String) -> AABB:
	return _pick_boxes.get(id, AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE))


## Ekran noktasından dokunulan etkileşimli nesneyi bulur (ışın-kutu testiyle). Yoldan geçen
## şehir halkı da dokunulabilir: {"ambient": düğüm} döner.
func pick(screen_point: Vector2) -> Dictionary:
	var origin := cam.project_ray_origin(screen_point)
	var dir := cam.project_ray_normal(screen_point)
	var best := {}
	var best_dist := INF
	for pair in interactables():
		var n: Node3D = pair[1]
		var hit_d := _ray_box(origin, dir, n.global_transform, pick_box(pair[0].id))
		if hit_d < best_dist:
			best_dist = hit_d
			best = pair[0]
	if ambient:
		for p in ambient.pedestrians():
			var hit_d := _ray_box(origin, dir, p.global_transform, AABB(Vector3(-0.45, 0, -0.45), Vector3(0.9, 1.9, 0.9)))
			if hit_d < best_dist:
				best_dist = hit_d
				best = {"ambient": p}
	return best


static func _ray_box(origin: Vector3, dir: Vector3, xf: Transform3D, box: AABB) -> float:
	var inv := xf.affine_inverse()
	var hit = box.intersects_ray(inv * origin, inv.basis * dir)
	if hit == null:
		return INF
	return origin.distance_to(xf * hit)


func world_label_position(id: String) -> Vector3:
	var n: Node3D = _objects[id]
	var b := pick_box(id)
	return n.global_transform * Vector3(b.get_center().x, b.end.y, b.get_center().z) + Vector3.UP * 0.35


## Oyuncunun en yakınındaki etkileşimli nesne (menzil içindeyse).
func nearest_interactable() -> Dictionary:
	if player == null or in_car:
		return {}
	var best := {}
	var best_d := INF
	for pair in interactables():
		var d := _horizontal_distance_to_box(player.global_position, pair[1], pick_box(pair[0].id))
		if d < INTERACT_RANGE and d < best_d:
			best_d = d
			best = pair[0]
	return best


static func _horizontal_distance_to_box(p: Vector3, n: Node3D, box: AABB) -> float:
	var lp := n.global_transform.affine_inverse() * p
	var cx := clampf(lp.x, box.position.x, box.end.x)
	var cz := clampf(lp.z, box.position.z, box.end.z)
	var wp := n.global_transform * Vector3(cx, lp.y, cz)
	return Vector2(wp.x - p.x, wp.z - p.z).length()


func distance_to_object(id: String) -> float:
	if player == null or not _objects.has(id):
		return INF
	return _horizontal_distance_to_box(player.global_position, _objects[id], pick_box(id))


func object_node(id: String) -> Node3D:
	return _objects.get(id)


## Bir kişinin sahnedeki düğümü (karakter kimliğiyle).
func character_node(character_id: String) -> Node3D:
	for id in _defs:
		if CaseSession.s(_defs[id], "characterId") == character_id:
			return _objects[id]
	return null


# ---------- Hareket ----------

## Oyuncuyu bir noktaya yürütür; varınca on_arrive çağrılır.
func walk_to(p: Vector3, on_arrive := Callable()) -> void:
	_walk_to = p
	_walk_then = on_arrive
	_walk_stuck = 0.0


func cancel_walk() -> void:
	_walk_to = Vector3.INF
	_walk_then = Callable()


func _physics_process(delta: float) -> void:
	if session == null or player == null:
		return
	var input := _move_input()
	var allowed: bool = ui.movement_allowed()
	if in_car:
		car.drive_input = input if allowed else Vector2.ZERO
		player.global_position = car.global_position
		if car.speed > 2.0 and input.length() > 0.1 and not car.is_auto():
			cam.align_behind(car.forward(), delta)
		elif car.is_auto():
			cam.align_behind(car.forward(), delta)
	else:
		var v := Vector3.ZERO
		if not allowed:
			cancel_walk()
		elif input.length() > 0.1:
			cancel_walk()
			var spd := RUN_SPEED if input.length() > 0.85 else WALK_SPEED
			v = Vector3(input.x, 0, input.y) * spd
		elif _walk_to != Vector3.INF:
			var to := _walk_to - player.global_position
			to.y = 0
			if to.length() < 0.6:
				var cb := _walk_then
				cancel_walk()
				if cb.is_valid():
					cb.call()
			else:
				v = to.normalized() * WALK_SPEED
		player.velocity = v
		player.move_and_slide()
		var moved := player.get_real_velocity()
		moved.y = 0
		if v.length() > 0.1:
			player_person.rotation.y = lerp_angle(player_person.rotation.y, atan2(v.x, v.z), clampf(delta * 12.0, 0, 1))
			if _walk_to != Vector3.INF and moved.length() < 0.5:
				_walk_stuck += delta
				if _walk_stuck > 0.8:
					cancel_walk()
		player_person.set_speed(moved.length())
	_account_travel()


## Joystick ya da klavye girişini kameraya göre dünya düzlemine çevirir (x, z).
func _move_input() -> Vector2:
	var raw := joy_vector
	var k := Vector2(
		Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
		Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up"))
	for pair in [[KEY_D, Vector2.RIGHT], [KEY_A, Vector2.LEFT], [KEY_S, Vector2.DOWN], [KEY_W, Vector2.UP]]:
		if Input.is_physical_key_pressed(pair[0]):
			k += pair[1]
	if k.length() > 0.1:
		raw = k.limit_length(1.0)
	if raw.length() < 0.08:
		return Vector2.ZERO
	var f: Vector3 = cam.ground_forward()
	var r := Vector3(-f.z, 0, f.x)
	var w := r * raw.x + f * -raw.y
	return Vector2(w.x, w.z).limit_length(1.0) * minf(1.0, raw.length())


func _account_travel() -> void:
	var pp := player.global_position
	if in_car:
		var cp := car.global_position
		_drive_accum += Vector2(cp.x - _last_car_pos.x, cp.z - _last_car_pos.z).length()
		_last_car_pos = cp
		_last_player_pos = pp
	else:
		_walk_accum += Vector2(pp.x - _last_player_pos.x, pp.z - _last_player_pos.z).length()
		_last_player_pos = pp
		_last_car_pos = car.global_position
	if _walk_accum + _drive_accum >= TRAVEL_FLUSH_METERS:
		session.travel(_walk_accum, false)
		session.travel(_drive_accum, true)
		_walk_accum = 0.0
		_drive_accum = 0.0
		ui.on_time_passed()


func _process(_delta: float) -> void:
	if session == null or player == null:
		return
	var hour: float = float(data.get("startHour", 0.0)) + session.hours
	if absf(hour - _last_hour) > 0.05:
		_last_hour = hour
		_update_daylight(hour)
	_update_occlusion()
	if _target_marker.visible:
		_target_marker.rotate_y(_delta * 0.8)
		if player.global_position.distance_to(target.get("position", Vector3.INF)) < 6.0:
			set_target("", "")
			ui.on_target_reached()


## Kamerayla oyuncu arasında kalan iç mekân duvarlarını ve binaları gizler.
func _update_occlusion() -> void:
	var cp := cam.global_position
	var pp := player.global_position + Vector3.UP * 1.0
	for o in _hidden_occluders:
		if is_instance_valid(o):
			o.visible = true
	_hidden_occluders.clear()
	var seg := pp - cp
	for it in city.interiors:
		var aabb: AABB = it.aabb
		var near := aabb.grow(4.0).has_point(player.global_position)
		if not near:
			continue
		var cam_dir := Vector3(cp.x - pp.x, 0, cp.z - pp.z).normalized()
		for w in it.walls:
			if (w.normal as Vector3).dot(cam_dir) > 0.25:
				w.node.visible = false
				_hidden_occluders.append(w.node)
	for o in city.occluders:
		var a: AABB = o.aabb
		if a.position.distance_to(pp) > 60.0:
			continue
		if a.intersects_segment(cp, pp):
			o.node.visible = false
			_hidden_occluders.append(o.node)


# ---------- Araç ----------

func can_enter_car() -> bool:
	return car != null and not in_car and player.global_position.distance_to(car.global_position) < 5.5


func enter_car() -> void:
	if in_car:
		return
	cancel_walk()
	in_car = true
	car.occupied = true
	player.visible = false
	player.collision_layer = 0
	player.collision_mask = 0
	_last_car_pos = car.global_position
	ui.refresh_hud()


func exit_car() -> void:
	if not in_car:
		return
	car.stop_auto()
	in_car = false
	car.occupied = false
	var out: Vector3 = car.exit_point()
	player.global_position = Vector3(out.x, 0.05, out.z)
	player.visible = true
	player.collision_layer = 4
	player.collision_mask = 1 | 2 | 8
	_last_player_pos = player.global_position
	ui.refresh_hud()


## Haritadan "Arabayla git": oyuncu araca biner, araç yol ağından hedefe kendiliğinden gider.
func drive_to(place_id: String) -> void:
	if not in_car:
		# araç uzaktaysa ekip aracı oyuncunun yanına gelir (kısa bir bekleme)
		if player.global_position.distance_to(car.global_position) > 12.0:
			var road: Vector2i = city.nearest_road_tile(player.global_position)
			var one: Array[Vector2i] = [road]
			var pts: PackedVector3Array = city.lane_points(one)
			car.global_position = pts[0]
			session.travel(150.0, true)  # aracın gelmesi
		enter_car()
	var from: Vector2i = city.nearest_road_tile(car.global_position)
	var to: Vector2i = city.nearest_road_tile(city.place_entrance(place_id))
	var path: Array[Vector2i] = city.road_path(from, to)
	if path.is_empty():
		return
	var pts: PackedVector3Array = city.lane_points(path)
	# son nokta: yerin önündeki yol kenarı
	var ent: Vector3 = city.place_entrance(place_id)
	var last := pts[pts.size() - 1]
	var curb := last + (Vector3(ent.x, 0, ent.z) - last).limit_length(2.0)
	pts.append(curb)
	car.start_auto(pts)
	set_target(place_id, city.place_name(place_id))
	_drive_dest = place_id


var _drive_dest := ""


func _on_car_arrived() -> void:
	if _drive_dest != "":
		var dest := _drive_dest
		_drive_dest = ""
		exit_car()
		var ent: Vector3 = city.place_entrance(dest)
		player.global_position = Vector3(ent.x, 0.05, ent.z)
		_last_player_pos = player.global_position
		set_target("", "")
		ui.on_arrived(dest)


## Sürüşü atlar: araç hemen hedefe varır (yol süresi yine hesaplanır).
func skip_drive() -> void:
	if not car.is_auto():
		return
	var pts: PackedVector3Array = car.auto_points
	var meters := 0.0
	var prev := car.global_position
	for i in range(car._auto_i, pts.size()):
		meters += prev.distance_to(pts[i])
		prev = pts[i]
	var last := pts[pts.size() - 1]
	var before := pts[pts.size() - 2] if pts.size() > 1 else car.global_position
	car.stop_auto()
	car.global_position = last
	var d := last - before
	car.rotation.y = atan2(d.x, d.z)
	session.travel(meters, true)
	_last_car_pos = car.global_position
	_on_car_arrived()


# ---------- Dokunma ve fare ----------

func _joy_zone_contains(p: Vector2) -> bool:
	return ui.joystick_zone().has_point(p)


func _input(event: InputEvent) -> void:
	# Deneme (debug) sürümünde dokunuşları günlüğe yaz: bulut testinde dokunma noktalarını doğrulamak için.
	if OS.is_debug_build() and event is InputEventScreenTouch:
		print("SON_IFADE_DOKUNMA %s %s" % [event.position, "bas" if event.pressed else "birak"])
	if session == null or player == null:
		return
	if event is InputEventScreenTouch:
		_touch_seen = true
		if event.pressed and _joy_index == -2 and ui.joystick_visible() and _joy_zone_contains(event.position):
			_joy_index = event.index
			_joy_center = ui.joystick_center()
			_update_joy(event.position)
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _joy_index:
			_joy_index = -2
			joy_vector = Vector2.ZERO
			ui.set_joystick_knob(Vector2.ZERO)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _joy_index:
		_update_joy(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and not _touch_seen and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _joy_index == -2 and ui.joystick_visible() and _joy_zone_contains(event.position):
			_joy_index = -1
			_joy_center = ui.joystick_center()
			_update_joy(event.position)
			get_viewport().set_input_as_handled()
		elif not event.pressed and _joy_index == -1:
			_joy_index = -2
			joy_vector = Vector2.ZERO
			ui.set_joystick_knob(Vector2.ZERO)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _joy_index == -1:
		_update_joy(event.position)
		get_viewport().set_input_as_handled()
	# Joystick'i tutan parmağın taklit fare olayları sahneye gitmesin.
	if _joy_index == 0 and (event is InputEventMouseButton or event is InputEventMouseMotion):
		get_viewport().set_input_as_handled()


func _update_joy(p: Vector2) -> void:
	var r: float = ui.joystick_radius()
	var v := (p - _joy_center) / r
	joy_vector = v.limit_length(1.0)
	ui.set_joystick_knob(joy_vector)


func _unhandled_input(event: InputEvent) -> void:
	if session == null or not ui.scene_input_allowed():
		_mouse_down = false
		_touches.clear()
		return

	if event is InputEventMagnifyGesture:
		cam.zoom_by((1.0 - event.factor) * 12.0)
		return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed: cam.zoom_by(-1.2)
				return
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed: cam.zoom_by(1.2)
				return

	if _touch_seen:
		_handle_touch(event)
	else:
		_handle_mouse(event)


func _handle_touch(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.index == _joy_index:
			return
		if event.pressed:
			if ui.point_over_ui(event.position):
				return
			_touches[event.index] = event.position
			_touch_start[event.index] = event.position
			_touch_time[event.index] = Time.get_ticks_msec()
			_touch_dragged[event.index] = false
			if _touches.size() == 2:
				_pinch_distance = _pinch_span()
				for k in _touch_dragged:
					_touch_dragged[k] = true
		elif _touches.has(event.index):
			var was_tap: bool = not _touch_dragged.get(event.index, true) and _touches.size() == 1 \
					and Time.get_ticks_msec() - int(_touch_time.get(event.index, 0)) < 600
			_touches.erase(event.index)
			_touch_start.erase(event.index)
			_touch_dragged.erase(event.index)
			if was_tap:
				_on_tap(event.position)
	elif event is InputEventScreenDrag and _touches.has(event.index):
		var prev: Vector2 = _touches[event.index]
		_touches[event.index] = event.position
		if _touches.size() >= 2:
			var now := _pinch_span()
			cam.zoom_by((_pinch_distance - now) * 0.03)
			_pinch_distance = now
			return
		if event.position.distance_to(_touch_start[event.index]) > TAP_SLOP:
			_touch_dragged[event.index] = true
		if _touch_dragged[event.index]:
			cam.rotate_by(event.position - prev)


func _handle_mouse(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if ui.point_over_ui(event.position):
				return
			_mouse_down = true
			_mouse_dragged = false
			_mouse_start = event.position
		elif _mouse_down:
			_mouse_down = false
			if not _mouse_dragged:
				_on_tap(event.position)
	elif event is InputEventMouseMotion and _mouse_down:
		if event.position.distance_to(_mouse_start) > TAP_SLOP:
			_mouse_dragged = true
		if _mouse_dragged:
			cam.rotate_by(event.relative)


func _pinch_span() -> float:
	var pts := _touches.values()
	return (pts[0] as Vector2).distance_to(pts[1])


## Dokunma: nesneye/kişiye dokunulduysa yakınsa etkileşir, uzaksa yanına yürür; yere dokunulduysa oraya yürür.
func _on_tap(screen_point: Vector2) -> void:
	if in_car:
		return
	var def := pick(screen_point)
	if def.has("ambient"):
		var p: Node3D = def.ambient
		if player.global_position.distance_to(p.global_position) < INTERACT_RANGE + 1.0:
			ui.talk_to_pedestrian(p)
		else:
			walk_to(p.global_position, func(): ui.talk_to_pedestrian(p))
		return
	if not def.is_empty():
		approach(def)
		return
	# yere dokunma: y=0 düzlemiyle kesişim
	var origin := cam.project_ray_origin(screen_point)
	var dir := cam.project_ray_normal(screen_point)
	if dir.y < -0.01:
		var t := -origin.y / dir.y
		var p := origin + dir * t
		if p.distance_to(player.global_position) < 60.0:
			walk_to(p)


## Bir nesneye/kişiye yaklaşır ve etkileşir.
func approach(def: Dictionary) -> void:
	var id: String = def.id
	if distance_to_object(id) < INTERACT_RANGE:
		ui.on_scene_object_tapped(def)
		return
	var n: Node3D = _objects[id]
	var b := pick_box(id)
	var center: Vector3 = n.global_transform * b.get_center()
	var from_dir := player.global_position - center
	from_dir.y = 0
	var stand := center + from_dir.normalized() * (maxf(b.size.x, b.size.z) * 0.5 + 0.9)
	walk_to(Vector3(stand.x, 0, stand.z), func():
		if distance_to_object(id) < INTERACT_RANGE + 0.6:
			ui.on_scene_object_tapped(def))


## Konuşmada oyuncu ve karşıdaki birbirine döner, kamera yaklaşır.
func begin_face_to_face(character_id: String) -> void:
	var n := character_node(character_id)
	if n == null or player == null or in_car:
		return
	var a := player.global_position
	var b := n.global_position
	if a.distance_to(b) > 6.0:
		return
	var d := b - a
	player_person.rotation.y = atan2(d.x, d.z)
	n.rotation.y = atan2(-d.x, -d.z)
	(n as Node3D).call("play", "Idle")
	cam.set_talk(a, b)


func end_face_to_face() -> void:
	cam.clear_talk()
