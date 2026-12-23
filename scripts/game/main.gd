## Oyunu başlatır: vakayı JSON'dan yükler, Kıyıkent şehrini kurar, kişileri ve delilleri yerlerine koyar,
## oyuncuyu, ekip aracını, kamerayı ve arayüzü ekler. Dokunmatik giriş (joystick, sürükleme, dokunma) burada işlenir.
extends Node3D

const CaseSession := preload("res://scripts/core/case_session.gd")
const City := preload("res://scripts/game/city.gd")
const Person := preload("res://scripts/game/person.gd")
const Vehicle := preload("res://scripts/game/vehicle.gd")
const Araba := preload("res://scripts/game/araba.gd")
const Deliller := preload("res://scripts/game/deliller.gd")
const SteeringWheel := preload("res://scripts/game/steering_wheel.gd")
const FollowCamera := preload("res://scripts/game/follow_camera.gd")
const Ambient := preload("res://scripts/game/ambient.gd")
const GameUI := preload("res://scripts/game/game_ui.gd")
const DemoTour := preload("res://scripts/game/demo_tour.gd")
const Gorsel := preload("res://scripts/game/gorsel.gd")
const Oda := preload("res://scripts/game/oda.gd")
const NightLights := preload("res://scripts/game/night_lights.gd")
const Kalite := preload("res://scripts/game/kalite.gd")

const DEFAULT_CASE := "res://vakalar/bolum1_kapanis_saati.json"
const TAP_SLOP := 16.0  # piksel; bundan az kayan dokunuş "dokunma" sayılır
const WALK_SPEED := 5.2
const RUN_SPEED := 8.0
const INTERACT_RANGE := 2.8
const LABEL_RANGE := 26.0
const PLAYER_MODEL := "baskomiser"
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
var rain: MultiMeshInstance3D
## Olay yerinin önündeki şerit
var _tape: Node3D
var night_lights: NightLights
var kalite: Kalite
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
var _title_view: Node3D
## Konuşmada karşıdakinin yüzünü aydınlatan yumuşak ışık (kameranın yanında durur, duvarlara değmez)
var _face_light: OmniLight3D
var _walk_to := Vector3.INF
var _walk_then: Callable
var _walk_stuck := 0.0
var _walk_accum := 0.0
var _drive_accum := 0.0
var _last_player_pos := Vector3.ZERO
var _last_car_pos := Vector3.ZERO
var _hidden_occluders: Array = []
## Kişilerin asıl yerleri: karakter -> {pos, yaw, room}
var _homes := {}
## Kişilerin dolaşma durumu: karakter -> {target, wait}
var _wander := {}
## Sorgu odasına geldiği bildirilenler
var _summon_notified := {}
## Oyuncunun ayağının altındaki halka; kamera yakındayken gereksiz, yalnızca uzaktan bakışta görünür
var _halka: Node3D
## Oyuncunun içinde bulunduğu oda ("" = dışarıda)
var current_room := ""
## Konuşulan kişi (dolaşmayı durdurmak için)
var talking_with := ""
## Araba düğmeleri: gaz/fren (−1..1) ve direksiyon (−1..1)
var pad_throttle := 0.0
var pad_steer := 0.0
var _pad_touches := {}  # dokunma -> düğme adı
## Direksiyon simidi: tutan dokunuş (-100: tutulmuyor), simidin açısı ve parmağın tutma açısı.
var _wheel_idx := -100
var wheel_angle := 0.0
var _wheel_grab := 0.0
const SORGU_SEATS := [Vector3(0.0, 0, -1.4), Vector3(-1.8, 0, -1.2), Vector3(1.8, 0, -1.2), Vector3(-1.8, 0, 0.6)]
const ODA_POZ := {"sorgu": 2.0, "savci": 1.15}
var _rng := RandomNumberGenerator.new()
var _last_hour := -1.0
var _loaded_rooms: Array[String] = []
var _kapi_bak := 0.0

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
	Engine.max_fps = 60 if GameUI.klavye_var() else 30  # telefonda pil için 30
	DisplayServer.screen_set_keep_on(true)

	data = CaseSession.load_case(case_path)
	if data.is_empty():
		push_error("Vaka dosyası bulunamadı: " + case_path)
		return
	for e in CaseSession.validate(data):
		push_error("Vaka verisi: " + e)

	_setup_environment()
	kalite = Kalite.new()
	add_child(kalite)
	city = City.new()
	city.name = "Kiyikent"
	add_child(city)
	city.build()
	kalite.setup(self)
	night_lights = NightLights.new()
	add_child(night_lights)
	night_lights.setup(city.lamp_points)
	_update_daylight(6.5)

	cam = FollowCamera.new()
	cam.name = "Kamera"
	cam.near = 0.2
	cam.far = 1100.0
	cam.fov = 55.0
	add_child(cam)
	cam.make_current()
	_face_light = OmniLight3D.new()
	_face_light.position = Vector3(-0.7, 0.35, -0.3)
	_face_light.omni_range = 4.5
	_face_light.omni_attenuation = 0.7
	_face_light.light_energy = 0.7
	_face_light.light_color = Color("#FFF0DE")
	_face_light.light_cull_mask = 0xFFFFFFFF & ~Oda.KATMAN
	_face_light.visible = false
	cam.add_child(_face_light)
	# özellik seçimi ekranının arkasında şehir manzarası
	_title_view = Node3D.new()
	_title_view.position = city.place_point("saat_kulesi", Vector3.ZERO) + Vector3(-1.4, 4.8, 2.6)
	add_child(_title_view)
	_show_title_view()

	ui = GameUI.new()
	add_child(ui)
	ui.init(self)
	# Bulut testinde (emülatör) oyunun açıldığını günlükten anlamak için işaret.
	print("SON_IFADE_HAZIR ekran=%s pencere=%s kullanici=%s" % [get_viewport().get_visible_rect().size, DisplayServer.window_get_size(), OS.get_user_data_dir()])
	if DemoTour.requested():
		var tour := DemoTour.new()
		add_child(tour)
		tour.run(self)


## Açılış ekranının arkasındaki manzara: gün batımında saat kulesi meydanı.
func _show_title_view() -> void:
	cam.follow = _title_view
	cam.anchored = false
	cam.collide = false
	# meydanın kuzeybatısındaki kavşaktan denize doğru bakış; kule başlıkla panelin arasında kalır
	cam.distance = 25.5
	cam.pitch = -8.0
	cam.yaw = -125.0
	cam.snap()
	_update_daylight(18.9)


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
	if _tape:
		_tape.queue_free()
		_tape = null
	in_car = false
	target = {}
	_objects.clear()
	_defs.clear()
	_pick_boxes.clear()
	current_room = ""
	city.set_outdoor_visible(true)
	_apply_indoor_environment(false)
	_show_title_view()
	ui.init(self)


## Seçilen başkomiser özellikleriyle vakayı başlatır; kişileri, delilleri, oyuncuyu ve aracı yerleştirir.
func start_case(player_traits: Array) -> void:
	session = CaseSession.new(data, player_traits)
	_world = Node3D.new()
	_world.name = "Vaka"
	add_child(_world)
	_build_case_objects()
	var scene_place := CaseSession.s(data, "crimeScene")
	if scene_place != "":
		_tape = city.decor.crime_scene(scene_place)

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
	player_person.setup(PLAYER_MODEL)
	_halka = _make_player_ring()
	player.add_child(_halka)
	add_child(player)
	player.global_position = city.place_point("firin", Vector3(0.3, 0, 5.6))
	player_person.rotation.y = city.place_yaw("firin")  # fırına dönük

	car = Vehicle.new()
	car.name = "EkipAraci"
	add_child(car)
	car.setup(city)
	car.global_position = city.place_point("firin", Vector3(-3.5, 0, 7.6))
	car.rotation.y = city.place_yaw("firin") - PI / 2.0
	car.olay_yerinde = true
	car.arrived.connect(_on_car_arrived)

	ambient = Ambient.new()
	add_child(ambient)
	ambient.setup(self)

	_target_marker = _make_target_marker()
	add_child(_target_marker)

	cam.follow = player
	cam.disari_cik()
	cam.yaw = rad_to_deg(city.place_yaw("firin")) + 180.0  # sokak tarafından fırına bakar
	_last_player_pos = player.global_position
	_last_car_pos = car.global_position
	_last_hour = -1.0  # ışıklar yeni arabaya da işlesin
	refresh_visibility()
	print("SON_IFADE_VAKA_BASLADI ozellikler=%s" % [player_traits])


func _setup_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_curve = 0.14
	sky_mat.ground_curve = 0.05
	sky_mat.sun_angle_max = 14.0
	sky_mat.sun_curve = 0.10
	sky_mat.sky_cover = _cloud_texture()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# Renk: AgX ton eşleme gölgeleri siyaha, parlakları beyaza boğmaz; renkler doğal kalır
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_agx_white = 8.0
	env.tonemap_agx_contrast = 1.22
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 1.10
	# Parlama: yalnızca parlak ışıklar (lambalar, pencereler, tepe lambaları) hafifçe yayılır
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	# Derinlik sisi: yakın plan net kalır, şehrin uzak kenarı göğe karışır
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_end = 720.0
	env.fog_depth_curve = 0.85
	env.fog_density = 0.82  # uzak tepeler sisin içinde de seçilir
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.25
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.name = "Gunes"
	sun.shadow_enabled = true
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.light_specular = 0.35  # ıslak yolda göz alan beyaz leke olmasın
	sun.directional_shadow_max_distance = 80.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.28
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 2.4
	sun.shadow_blur = 1.6
	add_child(sun)
	rain = Gorsel.yagmur_dugumu()
	add_child(rain)
	_update_daylight(6.5)


## Gökyüzündeki bulutlar için tekrarlanan gürültü dokusu (dosya gerekmez).
func _cloud_texture() -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.006
	noise.fractal_octaves = 4
	noise.seed = 7
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0, 0, 0, 0))
	ramp.set_offset(0, 0.52)
	ramp.set_color(1, Color(1, 1, 1, 1))
	ramp.set_offset(1, 0.85)
	tex.color_ramp = ramp
	return tex


## Günün renkleri: [saat, güneş rengi, güneş gücü, göğün tepesi, ufuk, dolgu ışığı, dolgu gücü, bulut, pozlama]
const DAY_KEYS := [
	[0.0, "#A3B1D2", 0.75, "#0F1A3E", "#2E3E68", "#7E8DB4", 1.20, 0.10, 1.36],
	[4.8, "#A3B1D2", 0.65, "#131F46", "#3F4B72", "#828FB2", 1.18, 0.12, 1.36],
	[6.0, "#FFB27A", 1.10, "#48639A", "#EBA582", "#C2BAC4", 1.34, 0.55, 1.62],
	[7.5, "#FFD0A0", 1.55, "#4F81B9", "#EFD0AE", "#C4C1C0", 1.24, 0.75, 1.42],
	[10.0, "#FFEBD0", 1.75, "#3F7DBE", "#C6DCE8", "#C3C6C8", 1.10, 0.80, 1.18],
	[15.0, "#FFE6C4", 1.70, "#3F7DBE", "#CCDDE4", "#C3C4C4", 1.08, 0.80, 1.18],
	[17.5, "#FFC78F", 1.55, "#4C76AE", "#F0CBA0", "#C2B8B2", 1.08, 0.75, 1.22],
	[19.0, "#FFA468", 1.10, "#40558E", "#EC9F70", "#A9A0B2", 1.10, 0.60, 1.32],
	[20.2, "#A897C8", 0.62, "#1E2A58", "#7D6484", "#8486B0", 1.14, 0.25, 1.34],
	[21.5, "#A3B1D2", 0.75, "#0F1A3E", "#32406A", "#7E8DB4", 1.20, 0.10, 1.36],
	[24.0, "#A3B1D2", 0.75, "#0F1A3E", "#2E3E68", "#7E8DB4", 1.20, 0.10, 1.36],
]


## O saatin [yağmur, ıslaklık] değerleri (0..1). Yağmur yalnızca görseldir: sabah yollar geceden ıslaktır,
## öğlene kurur; günlere göre akşam ya da ikindi yağmuru gelir.
static func weather(hour: float) -> Vector2:
	var day := int(hour / 24.0)
	var h := fmod(hour, 24.0)
	var span: Vector2 = [Vector2(20.5, 24.5), Vector2(15.0, 18.0), Vector2(22.0, 25.5)][day % 3]
	var prev: Vector2 = [Vector2(20.5, 24.5), Vector2(15.0, 18.0), Vector2(22.0, 25.5)][(day + 2) % 3]
	var rainy := func(t: float, s: Vector2) -> float:
		return smoothstep(s.x, s.x + 0.5, t) * (1.0 - smoothstep(s.y - 0.5, s.y, t))
	var r: float = maxf(rainy.call(h, span), rainy.call(h + 24.0, prev))
	var wet := smoothstep(span.x, span.x + 0.6, h) * (1.0 - smoothstep(span.y + 2.0, span.y + 6.0, h))
	var morning := 0.85 * (1.0 - smoothstep(6.5, 10.5, h))
	return Vector2(r, maxf(maxf(r, wet), morning))


## Günün saatine göre güneşin açısı ve rengi, gökyüzü, sis, hava, pencereler ve sokak lambaları.
func _update_daylight(hour: float) -> void:
	var h := fmod(hour, 24.0)
	var i := 0
	while i < DAY_KEYS.size() - 2 and h >= DAY_KEYS[i + 1][0]:
		i += 1
	var a: Array = DAY_KEYS[i]
	var b: Array = DAY_KEYS[i + 1]
	var t := smoothstep(0.0, 1.0, (h - a[0]) / (b[0] - a[0]))
	var col := func(k: int) -> Color: return Color(a[k]).lerp(Color(b[k]), t)
	var num := func(k: int) -> float: return lerpf(a[k], b[k], t)
	var wx := weather(hour)
	var gray := wx.x * 0.65

	var up := h > 5.2 and h < 20.2
	if up:
		var s := sin((h - 5.2) / 15.0 * PI)
		sun.rotation_degrees = Vector3(-lerpf(16.0, 56.0, s), 35.0 + (h - 12.0) * 8.0, 0.0)
	else:
		sun.rotation_degrees = Vector3(-46.0, -30.0, 0.0)  # ay
	sun.light_color = col.call(1)
	sun.light_energy = num.call(2) * (1.0 - gray * 0.75)
	sun.shadow_opacity = 1.0 - gray * 0.4
	var top: Color = (col.call(3) as Color).lerp(Color("#5C6672") * (0.35 + 0.65 * minf(num.call(2), 1.0)), gray)
	var horizon: Color = (col.call(4) as Color).lerp(Color("#8A939C") * (0.30 + 0.70 * minf(num.call(2), 1.0)), gray)
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = horizon
	sky_mat.ground_horizon_color = horizon
	sky_mat.ground_bottom_color = horizon.lerp(Color("#3A3A3C"), 0.6)
	sky_mat.sky_cover_modulate = Color(horizon.lerp(Color.WHITE, 0.6), num.call(7))
	env.fog_light_color = horizon.lerp(top, 0.25)
	# sabah pusu ve yağmurda sis yaklaşır
	var haze := maxf(1.0 - smoothstep(6.0, 9.5, h) if h > 4.0 else 0.0, wx.x)
	env.fog_depth_begin = lerpf(70.0, 22.0, haze)
	env.fog_depth_end = lerpf(720.0, 330.0, haze)
	env.ambient_light_color = col.call(5)
	env.ambient_light_energy = num.call(6)
	env.ambient_light_sky_contribution = 0.35
	env.tonemap_exposure = num.call(8)

	var night := clampf(1.0 - smoothstep(5.4, 6.6, h), 0.0, 1.0) if h < 12.0 else smoothstep(18.6, 20.4, h)
	RenderingServer.global_shader_parameter_set("gece", night)
	RenderingServer.global_shader_parameter_set("islak", wx.y)
	RenderingServer.global_shader_parameter_set("yagmur", wx.x)
	rain.visible = wx.x > 0.02 and current_room == ""
	if city:
		city.set_night(night)
		city.yapilar.saati_goster(h)
	if night_lights:
		night_lights.night = night
	if car:
		car.set_night(night)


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
		var room := CaseSession.s(def, "room")
		var local := _vec(def.get("position"), Vector3.ZERO)
		var pos: Vector3
		var yaw: float
		if room != "" and city.rooms.has(room):
			pos = city.room_point(room, local)
			yaw = city.room_yaw(room) - deg_to_rad(float(def.get("rotationY", 0.0)))
		elif CaseSession.s(def, "anchor") == "door" and city.doors.has(place):
			# kapıya bağlı nesne (kapı kolu): kapının önünden göreli konum
			var door: Dictionary = city.doors[place]
			var dxf := Transform3D(Basis(Vector3.UP, door.yaw), door.kapi)
			pos = dxf * Vector3(local.x, local.y, -local.z)
			yaw = door.yaw
		else:
			pos = city.place_point(place, local)
			yaw = city.place_yaw(place) - deg_to_rad(float(def.get("rotationY", 0.0)))
			# dışarıda: yol asfaltı kaldırımdan alçaktadır; kişi ve nesne zemine otursun (gömülmesin)
			pos.y += city.ground_height(pos)
		var node: Node3D
		var box: AABB
		var cid := CaseSession.s(def, "characterId")
		if cid != "":
			var ch := session.get_character(cid)
			var p := Person.new()
			_dress_person(p, ch)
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
			var araba_mi := CaseSession.s(def, "model").begins_with("araba/")
			if araba_mi:
				# park etmiş araba: "model": "araba/kamyonet", rengi "color", plakası "plate"
				var a := Araba.new()
				a.kur(CaseSession.s(def, "model").get_slice("/", 1), Color.from_string(CaseSession.s(def, "color"), Color("#E8E8E4")),
						CaseSession.s(def, "plate"), 0.1)
				node = a
			elif CaseSession.s(def, "model").begins_with("delil/"):
				node = Deliller.yap(CaseSession.s(def, "model").get_slice("/", 1))
			else:
				push_error("Model yok: " + CaseSession.s(def, "model"))
				node = Node3D.new()
			node.rotation.y = yaw
			box = _local_aabb(node)
			if araba_mi:
				# park etmiş araç: ekip aracı ve oyuncu içinden geçmesin
				var sb := StaticBody3D.new()
				sb.collision_layer = 1
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = box.size
				cs.shape = bs
				cs.position = box.get_center()
				sb.add_child(cs)
				node.add_child(sb)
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
		if cid != "":
			_homes[cid] = {"pos": pos, "yaw": node.rotation.y, "room": room}
		_objects[def.id] = node
		_defs[def.id] = def
		_pick_boxes[def.id] = box
		if not def.get("decor", false) and cid == "":
			_add_evidence_glint(node, def)


## Vaka dosyasındaki kişinin modelini kurar (bkz. person.gd ANA ve HALK).
static func _dress_person(p: Person, ch: Dictionary) -> void:
	p.setup(CaseSession.s(ch, "model"))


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


## Oyuncunun ayağının altındaki mavi halka: kalabalıkta kendini kolayca bulsun.
func _make_player_ring() -> Node3D:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.50
	tm.outer_radius = 0.58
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
	var seat := 0
	for id in _objects:
		var vis := session.is_visible(_defs[id])
		var cid := CaseSession.s(_defs[id], "characterId")
		if cid != "":
			vis = _place_character(cid, _objects[id], vis, seat)
			if session.summon_arrived(cid):
				seat += 1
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


## Kişinin o anki yeri: sorguya çağrıldıysa yolda (görünmez) ya da sorgu odasında; görevdeki komiser
## dışarıdadır (görünmez); değilse kendi yerinde.
func _place_character(cid: String, node: Node3D, vis: bool, seat: int) -> bool:
	var home: Dictionary = _homes.get(cid, {})
	if session.is_summoned(cid):
		if not session.summon_arrived(cid):
			return false
		if city.rooms.has("sorgu"):
			var spot: Vector3 = SORGU_SEATS[seat % SORGU_SEATS.size()]
			var p: Vector3 = city.room_point("sorgu", spot)
			if node.global_position.distance_to(p) > 2.5:
				node.global_position = p
				node.rotation.y = city.room_yaw("sorgu") + PI
				_wander.erase(cid)
			if not _summon_notified.has(cid):
				_summon_notified[cid] = true
				ui.toast(session.get_character(cid).name + " büroya geldi; sorgu odasında bekliyor.", 4.0)
				# kişi artık büroda: onun eski yerini gösteren hedef işareti kalkar
				if target.get("label", "") == session.get_character(cid).name:
					set_target("", "")
		return true
	if not home.is_empty() and node.global_position.distance_to(home.pos) > 6.0:
		# serbest bırakılınca kendi yerine döner
		node.global_position = home.pos
		node.rotation.y = home.yaw
		_wander.erase(cid)
	_summon_notified.erase(cid)
	if session.get_character(cid).get("isTeam", false) and session.is_busy(cid):
		return false  # görevde: şehirde bir yerlerde
	return vis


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
	for door in doors():
		var d: float = Vector2(door.pos.x - player.global_position.x, door.pos.z - player.global_position.z).length()
		if d < DOOR_RANGE and d < best_d:
			best_d = d
			best = {"id": "kapi:" + door.key, "door": door}
	return best


const DOOR_RANGE := 2.2


## Kullanılabilir kapılar: dışarıdaysak girilebilen yerlerin kapıları, içerideysek odanın kapısı.
## Her biri {key, kind ("gir"/"cik"), place, room, pos, label}
func doors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if current_room == "":
		for pid in city.doors:
			out.append({"key": pid, "kind": "gir", "place": pid, "room": "", "pos": city.doors[pid].pos,
					"label": city.place_name(pid).split(" (")[0]})
	else:
		var r: Dictionary = city.rooms[current_room]
		out.append({"key": current_room, "kind": "cik", "place": r.def.place, "room": current_room, "pos": r.door_pos,
				"label": city.place_name(r.def.place).split(" (")[0]})
	return out


# ---------- İç mekânlar ----------

## Bir odaya girer: oyuncu kapının iç tarafına geçer, şehir gizlenir, ışık iç mekâna göre değişir.
func enter_room(room_id: String) -> void:
	if not city.rooms.has(room_id) or in_car:
		return
	cancel_walk()
	_flush_travel()
	var r: Dictionary = city.rooms[room_id]
	current_room = room_id
	if r.has("oda"):
		r.oda.yukle()
		_loaded_rooms.erase(room_id)
		_loaded_rooms.append(room_id)
		while _loaded_rooms.size() > 2:
			city.rooms[_loaded_rooms.pop_front()].oda.bosalt()
	player.global_position = r.giris
	player_person.position.y = 0.0
	player_person.rotation.y = city.room_yaw(room_id)  # içeri dönük
	_last_player_pos = player.global_position
	city.set_outdoor_visible(false)
	ambient.visible = false
	ambient.process_mode = Node.PROCESS_MODE_DISABLED
	car.visible = false
	_target_marker.visible = false
	_apply_indoor_environment(true)
	cam.yaw = rad_to_deg(city.room_yaw(room_id)) + 180.0 + 24.0
	var size: Array = r.def.size
	cam.odaya_gir(r.xf, Vector3(float(size[0]) * 0.5, City.WALL_HEIGHT, float(size[1]) * 0.5),
			clampf(maxf(float(size[0]) * 0.80, float(size[1]) * 1.16), 6.4, 9.6))
	session.travel(6.0, false)  # kapıdan girmek birkaç adım
	ui.on_room_changed()


## Odadan çıkar. to_room boşsa sokağa, kapının önüne çıkılır; değilse aynı binadaki başka odaya geçilir.
func exit_room(to_room := "") -> void:
	if current_room == "":
		return
	var place: String = city.rooms[current_room].def.place
	if to_room != "":
		enter_room(to_room)
		return
	current_room = ""
	var door: Dictionary = city.doors[place]
	player.global_position = door.pos
	player_person.rotation.y = door.yaw + PI  # sokağa dönük
	_last_player_pos = player.global_position
	city.set_outdoor_visible(true)
	ambient.visible = true
	ambient.process_mode = Node.PROCESS_MODE_INHERIT
	car.visible = true
	_target_marker.visible = not target.is_empty()
	_apply_indoor_environment(false)
	cam.yaw = rad_to_deg(door.yaw) + 180.0  # kamera sokak tarafında
	cam.disari_cik()
	ui.on_room_changed()


func _apply_indoor_environment(indoor: bool) -> void:
	if indoor:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("#0B0E13")
		# ışık pişmiş ve gerçekçi: renk ve karşıtlık dışarıdaki kadar abartılmaz
		env.tonemap_agx_contrast = 1.02
		env.adjustment_contrast = 1.0
		env.adjustment_saturation = 0.94
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		env.fog_enabled = false
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_sky_contribution = 0.0
		rain.visible = false
		sun.visible = false
		_indoor_light(float(data.get("startHour", 0.0)) + (session.hours if session else 0.0))
	else:
		env.background_mode = Environment.BG_SKY
		env.tonemap_agx_contrast = 1.22
		env.adjustment_contrast = 1.04
		env.adjustment_saturation = 1.10
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.fog_enabled = true
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		sun.visible = true
		_last_hour = -1.0  # gökyüzü ve ışık saate göre yeniden kurulsun
		_update_daylight(float(data.get("startHour", 0.0)) + (session.hours if session else 0.0))


## Odanın saate göre ışığı: pencereden gelen gün ışığı ve lambalar ayrı ayrı kısılır.
func _indoor_light(hour: float) -> void:
	var h := fmod(hour, 24.0)
	var gun := smoothstep(5.6, 8.4, h) * (1.0 - smoothstep(17.2, 20.0, h))
	var kapali := weather(hour).x
	var renk := Color(1.0, 0.86, 0.68).lerp(Color.WHITE, smoothstep(6.5, 9.5, h) * (1.0 - smoothstep(16.0, 19.0, h)))
	var g := renk * (gun * (1.0 - kapali * 0.55)) + Color(0.012, 0.020, 0.040)
	var l := Color.WHITE * lerpf(1.0, 0.55, gun)
	RenderingServer.global_shader_parameter_set("oda_gunduz", Vector3(g.r, g.g, g.b))
	RenderingServer.global_shader_parameter_set("oda_lamba", Vector3(l.r, l.g, l.b))
	env.ambient_light_color = city.rooms[current_room].oda.isik_ayarla(g, l).linear_to_srgb()
	env.ambient_light_energy = 1.0
	# göz karanlığa alışır; az lambalı odada biraz daha
	env.tonemap_exposure = lerpf(1.75, 1.3, gun) * float(ODA_POZ.get(city.rooms[current_room].def.kind, 1.0))


func _flush_travel() -> void:
	if _walk_accum + _drive_accum > 0.0:
		session.travel(_walk_accum, false)
		session.travel(_drive_accum, true)
		_walk_accum = 0.0
		_drive_accum = 0.0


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
		var kt := 0.0
		var ks := 0.0
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): kt += 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): kt -= 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): ks += 1.0
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): ks -= 1.0
		car.throttle_input = clampf(pad_throttle + kt, -1, 1) if allowed else 0.0
		if _wheel_idx == -100:
			wheel_angle = move_toward(wheel_angle, 0.0, delta * 5.0)  # bırakılan direksiyon ortalanır
		ui.set_wheel(wheel_angle, _wheel_idx != -100)
		var ws := wheel_angle / SteeringWheel.MAX_ANGLE
		car.steer_input = clampf(pad_steer + ks + ws, -1, 1) if allowed else 0.0
		player.global_position = car.global_position
		if absf(car.speed) > 1.5 or car.is_auto():
			cam.align_behind(car.forward() * signf(car.speed if absf(car.speed) > 0.1 else 1.0), delta)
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
		# yolda asfalt, kaldırımda kaldırım yüksekliğinde dur (ayaklar zemine bassın)
		var gh: float = 0.0 if current_room != "" else city.ground_height(player.global_position)
		player_person.position.y = lerpf(player_person.position.y, gh, clampf(delta * 14.0, 0, 1))
		var moved := player.get_real_velocity()
		moved.y = 0
		if v.length() > 0.1:
			player_person.rotation.y = lerp_angle(player_person.rotation.y, atan2(v.x, v.z), clampf(delta * 12.0, 0, 1))
			# yürürken kamera yavaşça arkaya geçer; parmakla bakılıyorsa ya da kameraya doğru yürünüyorsa karışmaz
			var ileri := v.normalized().dot(cam.ground_forward())
			if _touches.is_empty() and not _mouse_down and ileri > -0.3 and not cam.tepeden:
				cam.align_behind(v, delta, 1.1 * (1.0 - maxf(0.0, ileri) * 0.4))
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
	if current_room != "" and city.rooms[current_room].has("oda") and absf(hour - _last_hour) > 0.05:
		_last_hour = hour
		_indoor_light(hour)
	elif absf(hour - _last_hour) > 0.05 and current_room == "":
		_last_hour = hour
		_update_daylight(hour)
	_update_people(_delta)
	_update_occlusion()
	_odayi_hazirla(_delta)
	if _target_marker.visible:
		_target_marker.rotate_y(_delta * 0.8)
		if player.global_position.distance_to(target.get("position", Vector3.INF)) < 6.0:
			set_target("", "")
			ui.on_target_reached()


## Kapısına yaklaşılan yerin ilk odası arka planda okunur; içeri girince beklenmez. Tarayıcı sürümü tek iş
## parçacıklı olduğu için orada yürüyüş takılmasın diye yapılmaz.
func _odayi_hazirla(delta: float) -> void:
	_kapi_bak -= delta
	if _kapi_bak > 0.0 or current_room != "" or OS.has_feature("web"):
		return
	_kapi_bak = 0.7
	for id: String in city.rooms:
		var kapi: Dictionary = city.doors.get(city.rooms[id].def.place, {})
		if not kapi.is_empty() and (kapi.pos as Vector3).distance_to(player.global_position) < 11.0:
			city.rooms[id].oda.onden_yukle()
			return


## from noktasından to noktasına düz yürüyen birinin duvara ve eşyaya girmeden varabileceği yer.
func yurunur(from: Vector3, to: Vector3) -> Vector3:
	var kure := SphereShape3D.new()
	kure.radius = 0.28
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = kure
	q.transform.origin = from + Vector3.UP * 0.6
	q.motion = to - from
	q.collision_mask = 1 | 2
	return from.lerp(to, player.get_world_3d().direct_space_state.cast_motion(q)[0])


## Kişiler yerlerinde durmaz: yakınlarında dolaşır, bir yere bakıp bekler, oyuncu yanına gelince ona döner.
## Komiserler daha geniş bir alanda iş yapar gibi gezinir. Konuşulan kişi durur.
func _update_people(delta: float) -> void:
	if session == null or player == null:
		return
	var pp := player.global_position
	for cid in _homes:
		var node: Node3D = character_node(cid)
		if node == null or not node.visible:
			continue
		if node.global_position.distance_to(pp) > 70.0:
			continue
		var w: Dictionary = _wander.get(cid, {})
		if w.is_empty():
			var base: Vector3 = node.global_position if session.is_summoned(cid) else _homes[cid].pos
			w = {"target": Vector3.INF, "wait": _rng.randf_range(1.0, 5.0), "base": base}
			_wander[cid] = w
		if cid == talking_with:
			node.call("set_speed", 0.0)
			continue
		var to_player := pp - node.global_position
		to_player.y = 0
		if to_player.length() < 2.6 and not in_car:
			# yanına gelen başkomisere döner ve bekler
			node.rotation.y = lerp_angle(node.rotation.y, atan2(to_player.x, to_player.z), clampf(delta * 5.0, 0, 1))
			node.call("set_speed", 0.0)
			w.target = Vector3.INF
			w.wait = maxf(w.wait, 1.5)
			continue
		if w.target == Vector3.INF:
			w.wait -= delta
			if w.wait <= 0.0:
				var team: bool = session.get_character(cid).get("isTeam", false)
				var radius := 3.2 if team else 1.6
				var a := _rng.randf() * TAU
				var r := _rng.randf_range(0.6, radius)
				var t: Vector3 = w.base + Vector3(cos(a) * r, 0, sin(a) * r)
				var room := current_room_of(node.global_position)
				if room != "":
					var box: AABB = (city.rooms[room].aabb as AABB).grow(-1.0)
					t.x = clampf(t.x, box.position.x, box.end.x)
					t.z = clampf(t.z, box.position.z, box.end.z)
				t = yurunur(node.global_position, Vector3(t.x, node.global_position.y, t.z))
				if t.distance_to(node.global_position) > 0.4:
					w.target = t
				else:
					w.wait = 1.0  # önü kapalı: az sonra başka yöne bakar
			else:
				node.call("set_speed", 0.0)
			continue
		var d: Vector3 = w.target - node.global_position
		d.y = 0
		if d.length() < 0.15:
			w.target = Vector3.INF
			w.wait = _rng.randf_range(2.5, 7.0)
			# beklerken bir yöne bakar (çevreyi inceliyormuş gibi)
			node.rotation.y = _rng.randf() * TAU
			node.call("set_speed", 0.0)
			continue
		var step := d.normalized() * minf(1.1 * delta, d.length())
		node.global_position += step
		if current_room_of(node.global_position) == "":
			node.global_position.y = city.ground_height(node.global_position)
		node.rotation.y = lerp_angle(node.rotation.y, atan2(d.x, d.z), clampf(delta * 6.0, 0, 1))
		node.call("set_speed", 1.1)


func current_room_of(p: Vector3) -> String:
	return city.room_at(p)


## Kamerayla oyuncu arasında kalan iç mekân duvarlarını gizler.
func _update_occlusion() -> void:
	(rain.material_override as ShaderMaterial).set_shader_parameter("merkez", cam.global_position - cam.global_transform.basis.z * 9.0)
	var cp := cam.global_position
	var pp := player.global_position + Vector3.UP * 1.0
	for o in _hidden_occluders:
		if is_instance_valid(o):
			o.visible = true
	_hidden_occluders.clear()
	var seg := pp - cp
	for it in (city.interiors if cam.tepeden else []):  # kamera odanın içindeyken duvarlar yerinde durur
		var aabb: AABB = it.aabb
		var near := aabb.grow(4.0).has_point(player.global_position)
		if not near:
			continue
		var cam_dir := Vector3(cp.x - pp.x, 0, cp.z - pp.z).normalized()
		for w in it.walls:
			if (w.normal as Vector3).dot(cam_dir) > 0.25:
				w.node.visible = false
				_hidden_occluders.append(w.node)
	if current_room != "":
		for n: Node3D in city.rooms[current_room].oda.tavan:
			n.visible = cp.y < player.global_position.y + City.WALL_HEIGHT - 0.1
	# Dışarıda binalar gizlenmez (kullanıcı: "duvara yaklaşınca duvar kayboluyor"); kamera binaya çarpınca oyuncuya yaklaşır.
	cam.collide = current_room == "" and not cam.get("_talk")
	player_person.visible = not cam.goz
	_halka.visible = cam.tepeden or (current_room == "" and cam.distance > 11.0)


# ---------- Araç ----------

func can_enter_car() -> bool:
	return car != null and not in_car and current_room == "" and player.global_position.distance_to(car.global_position) < 5.5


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
	if current_room != "":
		exit_room()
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
		cam.yaw = rad_to_deg(city.place_yaw(dest)) + 180.0  # sokak tarafından yere bakar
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
	if _handle_pads(event):
		get_viewport().set_input_as_handled()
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


## Araba düğmeleri (gaz, fren, sol, sağ): çok parmakla basılı tutulur. Olay bir düğmeyle ilgiliyse true.
func _handle_pads(event: InputEvent) -> bool:
	if not ui.drive_pads_visible():
		if not _pad_touches.is_empty():
			_pad_touches.clear()
			_update_pads()
		_wheel_idx = -100
		return false
	var idx := -100
	var pos := Vector2.ZERO
	var pressed := false
	var moved := false
	if event is InputEventScreenTouch:
		_touch_seen = true
		idx = event.index
		pos = event.position
		pressed = event.pressed
	elif event is InputEventScreenDrag:
		idx = event.index
		pos = event.position
		moved = true
	elif event is InputEventMouseButton and not _touch_seen and event.button_index == MOUSE_BUTTON_LEFT:
		idx = -1
		pos = event.position
		pressed = event.pressed
	elif event is InputEventMouseMotion and not _touch_seen and (_pad_touches.has(-1) or _wheel_idx == -1):
		idx = -1
		pos = event.position
		moved = true
	else:
		return false
	# direksiyon: tutan parmak simidin dışına kaysa da çevirmeye devam eder
	if idx == _wheel_idx:
		if moved:
			var a := _finger_angle(pos) - _wheel_grab
			wheel_angle = clampf(wrapf(a, -PI, PI), -SteeringWheel.MAX_ANGLE, SteeringWheel.MAX_ANGLE)
			return true
		if not pressed:
			_wheel_idx = -100
			return true
	var pad: String = ui.pad_at(pos)
	if pressed and pad == "direksiyon":
		_wheel_idx = idx
		_wheel_grab = _finger_angle(pos) - wheel_angle
		return true
	if pad == "direksiyon":
		pad = ""
	if moved:
		if not _pad_touches.has(idx):
			return false
		if pad == "":
			_pad_touches.erase(idx)
		else:
			_pad_touches[idx] = pad
		_update_pads()
		return true
	if pressed:
		if pad == "":
			return false
		_pad_touches[idx] = pad
		_update_pads()
		return true
	if _pad_touches.has(idx):
		_pad_touches.erase(idx)
		_update_pads()
		return true
	return false


func _finger_angle(p: Vector2) -> float:
	var d := p - ui.wheel_center()
	return atan2(d.y, d.x)


func _update_pads() -> void:
	var on: Array = _pad_touches.values()
	pad_throttle = (1.0 if on.has("gaz") else 0.0) - (1.0 if on.has("fren") else 0.0)
	pad_steer = (1.0 if on.has("sag") else 0.0) - (1.0 if on.has("sol") else 0.0)
	ui.highlight_pads(on)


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
	n.set_speed(0.0)
	n.konus(true)
	talking_with = character_id
	_wander.erase(character_id)
	cam.set_talk(a, b, n.bas_boyu())
	_face_light.visible = true


func end_face_to_face() -> void:
	if talking_with != "":
		var n := character_node(talking_with)
		if n:
			n.konus(false)
	talking_with = ""
	_face_light.visible = false
	cam.clear_talk()
