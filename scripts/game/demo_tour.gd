## Deneme turu: oyunu kendiliğinden oynayıp ana akışı dolaşır (özellik seçimi, şehir, yüz yüze konuşma,
## arabayla gitme, büroda numara isteme, arama, harita). Bulut testinde emülatörde ekran görüntüsü almak için.
##
## Açmak için: masaüstünde `godot --path . -- --tur` (ekran görüntülerini kaydetmek için `--tur-kaydet=KLASÖR`),
## Android deneme sürümünde uygulama klasörüne "demo_tour" dosyası koymak (ci/emulator-dene.sh).
## Yayın sürümünde çalışmaz.
extends Node

const CaseSession := preload("res://scripts/core/case_session.gd")

var game
var _save_dir := ""
var _step_wait := 3.0


static func requested() -> bool:
	for a in OS.get_cmdline_user_args():
		if a == "--tur" or a.begins_with("--tur-kaydet="):
			return true
	return OS.is_debug_build() and FileAccess.file_exists("user://demo_tour")


func run(g) -> void:
	game = g
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tur-kaydet="):
			_save_dir = a.trim_prefix("--tur-kaydet=")
			DirAccess.make_dir_recursive_absolute(_save_dir)
			_step_wait = 0.3
	_tour.call_deferred()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _shot(name: String) -> void:
	await _wait(0.6)
	print("SON_IFADE_TUR " + name)
	if _save_dir != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_save_dir.path_join(name + ".png"))
	await _wait(_step_wait)


func _skip() -> void:
	var ui = game.ui
	while ui.has_dialogue():
		ui.skip_dialogue()
		await _wait(0.1)


func _def(id: String) -> Dictionary:
	return game._defs.get(id, {})


func _stand_at(p: Vector3) -> void:
	game.player.global_position = Vector3(p.x, 0.05, p.z)
	game._last_player_pos = game.player.global_position


## Ekranda parmak sürükleme benzetimi (fare olayları; Android'de dokunuş da fareye çevrilir).
func _drag(from: Vector2, to: Vector2) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = true
	b.position = from
	b.global_position = from
	Input.parse_input_event(b)
	await get_tree().process_frame
	for i in range(1, 9):
		var m := InputEventMouseMotion.new()
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		m.position = from.lerp(to, i / 8.0)
		m.global_position = m.position
		Input.parse_input_event(m)
		await get_tree().process_frame
	var u := InputEventMouseButton.new()
	u.button_index = MOUSE_BUTTON_LEFT
	u.pressed = false
	u.position = to
	u.global_position = to
	Input.parse_input_event(u)
	await get_tree().process_frame
	await get_tree().process_frame


func _door_of(place_id: String) -> Dictionary:
	for d in game.doors():
		if d.place == place_id:
			return d
	return {}


func _stand_near(character_id: String, dist := 1.6) -> void:
	var n: Node3D = game.character_node(character_id)
	if n == null:
		return
	var front: Vector3 = n.global_transform.basis.z
	# önünde eşya varsa yanına geçer: oyuncu duvarın ya da dolabın içinde durmasın
	var p: Vector3 = n.global_position
	for derece: float in [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]:
		var q: Vector3 = game.yurunur(n.global_position, n.global_position + front.rotated(Vector3.UP, deg_to_rad(derece)) * dist)
		if q.distance_to(n.global_position) > p.distance_to(n.global_position) + 0.1:
			p = q
	game.player.global_position = Vector3(p.x, 0.05, p.z)
	game._last_player_pos = game.player.global_position


func _tour() -> void:
	var ui = game.ui
	await _wait(2.0)
	await _shot("01-ozellik-secimi")
	ui.toggle_trait("konusturma")
	ui.toggle_trait("gozlem")
	ui.begin_case()
	await _wait(1.0)
	await _shot("02-brifing")
	await _skip()
	await _wait(1.5)
	await _shot("03-sehir-olay-yeri")

	# Fırının kapısından içeri: ortam değişir
	var s: CaseSession = game.session
	_stand_at(game.city.doors["firin"].pos + Vector3(0.6, 0, 0.0))
	await _wait(1.0)
	await _shot("04-firin-kapisi")
	ui.use_door(_door_of("firin"))
	await _wait(1.0)
	await _shot("05-firin-ici")

	# Fırının içinde Emre ile yüz yüze
	s.inspect(_def("anahtarlik"))
	game.refresh_visibility()
	_stand_near("emre")
	await _wait(0.8)
	ui.on_scene_object_tapped(_def("emre"))
	await _shot("06-emre-yuz-yuze")
	await _skip()
	ui.ask("anahtar", CaseSession.Approach.GENTLE)
	await _skip()
	ui.present("ifade_emre_anahtar", "kanit_anahtarlik")
	await _shot("07-emre-burak-adini-veriyor")
	await _skip()
	ui._set_mode(ui.Mode.EXPLORE)
	game.exit_room()
	await _wait(0.5)

	# Ekip aracıyla büroya
	ui.drive_to("buro")
	await _wait(3.0)
	await _shot("08-ekip-araci-yolda")
	await _wait(1.0)
	game.skip_drive()
	await _wait(1.0)
	await _skip()
	await _shot("09-buro-onu")

	# Büronun kapısında oda seçimi, ekip ofisinde Leyla'dan Burak'ın numarası
	_stand_at(game.city.doors["buro"].pos)
	await _wait(0.5)
	ui.use_door(_door_of("buro"))
	await _shot("10-buro-oda-secimi")
	ui.enter_room("ofis")
	await _wait(1.0)
	await _shot("11-ekip-ofisi")
	_stand_near("leyla")
	await _wait(0.5)
	ui.open_talk("leyla", false)
	await _skip()
	ui.request_number("leyla", "burak")
	await _shot("12-numara-alindi")
	await _skip()
	ui._set_mode(ui.Mode.PHONE)
	await _shot("13-telefon-rehber")
	# rehberi parmakla yukarı kaydır (düğmenin üstünden başlayan sürükleme)
	var sc: ScrollContainer = ui._scroll_at(ui._scrolls[-1].get_global_rect().get_center()) if not ui._scrolls.is_empty() else null
	if sc:
		var c: Vector2 = sc.get_global_rect().get_center() + Vector2(0, 120)
		await _drag(c, c - Vector2(0, 260))
		print("SON_IFADE_KAYDIRMA %d" % sc.scroll_vertical)
	await _shot("13b-telefon-kaydirildi")
	ui.call_person("burak")
	await _skip()
	# Burak'ı telefonla sorguya çağır; bir saat sonra sorgu odasında
	ui.summon("burak")
	await _shot("14-burak-sorguya-cagrildi")
	await _skip()
	s.rest()
	game.refresh_visibility()
	ui.enter_room("sorgu")
	await _wait(1.2)
	await _shot("15-sorgu-odasi")
	_stand_near("burak")
	await _wait(0.5)
	ui.on_scene_object_tapped(_def("burak"))
	await _skip()
	await _shot("16-burak-sorguda")
	ui.ask("anahtar", CaseSession.Approach.GENTLE)
	await _skip()
	ui._set_mode(ui.Mode.EXPLORE)

	# Savcı odası ve adli tıp
	ui.enter_room("savci")
	await _wait(1.0)
	_stand_near("savci", 2.2)
	await _wait(0.5)
	ui.open_talk("savci", false)
	await _skip()
	await _shot("17-savci-odasi")
	ui._set_mode(ui.Mode.EXPLORE)
	ui.enter_room("adli_tip")
	await _wait(1.2)
	await _shot("18-adli-tip")

	# Dosyada bütün konuşmaların dökümü
	ui._set_mode(ui.Mode.TRANSCRIPT)
	await _shot("19-dosya-konusmalar")
	ui._transcript_id = "emre"
	ui._refresh()
	await _shot("20-emre-ile-konusmalar")
	ui._set_mode(ui.Mode.EXPLORE)

	# Dışarı çık, arabaya bin, gaz ve direksiyon düğmeleriyle sür
	ui.leave_building()
	await _wait(0.8)
	ui.open_map()
	await _shot("21-harita")
	ui._set_mode(ui.Mode.EXPLORE)
	game.player.global_position = game.car.global_position + Vector3(2.5, 0, 0)
	game.enter_car()
	await _wait(0.5)
	# direksiyon simidi parmakla sağa çevrili, gaz pedalına basılı
	if ui.steer_mode != "direksiyon":
		ui.toggle_steer_mode()
	game.pad_throttle = 1.0
	game._wheel_idx = 99
	game.wheel_angle = deg_to_rad(55.0)
	ui.highlight_pads(["gaz"])
	await _wait(1.6)
	await _shot("22-araba-direksiyon-pedallar")
	# sol/sağ tuşlarına geçiş
	ui.toggle_steer_mode()
	game._wheel_idx = -100
	game.wheel_angle = 0.0
	game.pad_steer = -1.0
	ui.highlight_pads(["sol", "fren"])
	await _wait(0.6)
	await _shot("22c-araba-tuslar")
	ui.toggle_steer_mode()
	game.pad_throttle = 0.0
	game.pad_steer = 0.0
	await _wait(1.0)
	game.exit_car()

	# Selim'in evinin önündeki beyaz kamyonet
	var van: Node3D = game._objects.get("kamyonet")
	if van:
		_stand_at(van.global_position + Vector3(0, 0, 4.0))
		game.cam.yaw = 20.0
		await _wait(1.2)
		await _shot("22b-beyaz-kamyonet")

	# Akşam: sokak lambaları yanar
	s.hours += 13.0
	ui.on_time_passed()
	await _wait(1.0)
	await _shot("23-aksam")
	print("SON_IFADE_TUR_BITTI saat=%s kart=%d" % [s.clock_text(), s.card_ids().size()])
	if _save_dir != "":
		get_tree().quit()
