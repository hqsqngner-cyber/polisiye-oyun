## Geliştirme aracı: şehirden ve odalardan sabit görüntüler çeker (grafik ayarlarını karşılaştırmak için).
## godot --rendering-driver opengl3 --path . --script res://tools/grafik_cek.gd -- --cikti=/tmp/grafik
## İsteğe bağlı: --yalniz=ad,ad (yalnızca bu görüntüler), --arayuzsuz (arayüz gizli)
extends SceneTree

## Dışarısı: ad, yer, yere göre konum, dönüş, kamera uzaklığı, kamera eğimi, saat
const VIEWS := [
	["oyun-firin", "firin", Vector3(-1.0, 0, 5.4), 180.0, 7.0, 11.0, 6.6], ["oyun-buro", "buro", Vector3(-4.0, 0, 6.0), 250.0, 7.0, 11.0, 8.0],
	["oyun-carsi", "eczane", Vector3(8.0, 0, 5.2), 95.0, 7.0, 11.0, 11.0], ["oyun-pazar", "pazar", Vector3(-6.0, 0, 6.0), 215.0, 7.0, 11.0, 14.0],
	["oyun-sahil", "liman_kahvesi", Vector3(6.0, 0, 6.0), 250.0, 7.0, 11.0, 18.3], ["oyun-gece", "firin", Vector3(6.0, 0, 5.4), 115.0, 7.0, 11.0, 22.5],
	["pazar-yakin", "pazar", Vector3(-3.0, 0, 4.4), 200.0, 3.6, 14.0, 11.0],
	["eczane-kapi", "eczane", Vector3(1.6, 0, 6.4), 180.0, 4.5, 4.0, 9.0],
	["firin-sokak", "firin", Vector3(-2.0, 0, 12.0), 200.0, 14.0, 30.0, 7.2],
	["firin-yakin", "firin", Vector3(1.0, 0, 6.5), 180.0, 9.0, 40.0, 10.0],
	["kavsak-oglen", "eczane", Vector3(0, 0, 12.0), 30.0, 22.0, 28.0, 12.5],
	["park-ikindi", "buro", Vector3(0, 0, 9.0), 150.0, 18.0, 30.0, 16.5],
	["sahil-aksam", "liman_kahvesi", Vector3(8.0, 0, 6.0), 200.0, 22.0, 18.0, 18.8],
	["gece", "firin", Vector3(-2.0, 0, 8.0), 200.0, 14.0, 14.0, 23.9],
	["gece-yagmur", "buro", Vector3(-3.0, 0, 9.0), 165.0, 17.0, 26.0, 22.0],
	["sokak-boyu", "eczane", Vector3(8.0, 0, 9.0), 95.0, 12.0, 20.0, 9.0],
	["cami", "cami", Vector3(-2.0, 0, 19.0), 172.0, 16.0, 2.0, 17.2],
	["saat-kulesi", "saat_kulesi", Vector3(3.0, 0, 14.0), 194.0, 14.0, 2.0, 18.4],
	["pazar", "pazar", Vector3(9.0, 0, 6.5), 230.0, 15.0, 24.0, 11.0],
	["hali-saha", "hali_saha", Vector3(0, 0, 13.0), 170.0, 26.0, 30.0, 21.5],
	["otopark", "otopark", Vector3(0, 0, 7.0), 190.0, 18.0, 32.0, 14.0],
	["iskele", "balikci", Vector3(2.0, 0, 5.0), 200.0, 22.0, 24.0, 8.0],
	["cay-bahcesi", "cay_bahcesi", Vector3(0, 0, 7.0), 205.0, 15.0, 28.0, 16.0],
	["eski-mahalle", "cinaralti", Vector3(-3.0, 0, 9.0), 200.0, 15.0, 16.0, 10.0],
	["eski-sokak", "cinaralti", Vector3(-24.0, 0, 20.0), 90.0, 12.0, 14.0, 9.5],
	["kent-parki", "kent_parki", Vector3(2.0, 0, 13.0), 170.0, 20.0, 14.0, 15.0],
	["konutlar", "kutuphane", Vector3(6.0, 0, 9.5), 120.0, 14.0, 6.0, 11.0],
	["plaj", "plaj", Vector3(20.0, 0, -1.0), 60.0, 16.0, 12.0, 17.0],
	["villalar", "plaj", Vector3(-20.0, 0, 26.0), 180.0, 14.0, 14.0, 10.5],
	["sanayi", "oto_tamir", Vector3(3.0, 0, 9.0), 150.0, 14.0, 12.0, 13.0],
	["tersane", "tersane", Vector3(-6.0, 0, 6.0), 200.0, 16.0, 14.0, 16.0],
	["tepeler", "kutuphane", Vector3(-10.0, 0, 9.5), 0.0, 16.0, -4.0, 9.0],
	["vitrin", "kirtasiye", Vector3(0.5, 0, 6.2), 168.0, 6.5, 6.0, 12.0],
	["vitrin-gece", "kirtasiye", Vector3(0.5, 0, 6.2), 168.0, 6.5, 6.0, 21.5],
	["yeni-mahalle", "okul", Vector3(14.0, 0, 9.0), 100.0, 15.0, 16.0, 10.0],
]
## Odalar: ad, oda, kamera uzaklığı, eğim
## Odalar: ad, oda, (isteğe bağlı) oda düzleminde yer, bakış açısı (0: kapıdan içeri), eğim. Yer yoksa giriş görünümü.
const ROOMS := [
	["oda-firin", "firin"], ["oda-ofis", "ofis"], ["oda-sorgu", "sorgu"], ["oda-savci", "savci"], ["oda-lab", "adli_tip"],
	["ic-firin", "firin", Vector3(-1.2, 0, 0.6), -40.0, 9.0], ["ic-firin-tezgah", "firin", Vector3(-3.0, 0, -2.6), 50.0, 8.0],
	["ic-ofis", "ofis", Vector3(-1.5, 0, 0.0), 35.0, 9.0], ["ic-ofis-kapi", "ofis", Vector3(0, 0, 2.8), 160.0, 9.0], ["ic-ofis-dolap", "ofis", Vector3(1.6, 0, 0.9), -75.0, 9.0], ["ic-ofis-makine", "ofis", Vector3(2.6, 0, 0.6), -150.0, 9.0],
	["ic-sorgu", "sorgu", Vector3(1.6, 0, -1.0), 30.0, 9.0], ["ic-sorgu-kapi", "sorgu", Vector3(-1.5, 0, 0.9), 150.0, 12.0], ["ic-savci", "savci", Vector3(0.0, 0, -1.6), -30.0, 9.0],
	["ic-lab", "adli_tip", Vector3(-1.4, 0, -1.4), 30.0, 9.0], ["ic-lab-dolap", "adli_tip", Vector3(1.0, 0, 1.4), -10.0, 8.0],
]

var out_dir := "/tmp/grafik"
var only := PackedStringArray()
var hide_ui := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cikti="):
			out_dir = a.trim_prefix("--cikti=")
		elif a.begins_with("--yalniz="):
			only = a.trim_prefix("--yalniz=").split(",")
		elif a == "--arayuzsuz":
			hide_ui = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wanted(name: String) -> bool:
	return only.is_empty() or name in only


func _save(name: String) -> void:
	await _frames(14)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("GRAFIK %s cizim=%d ucgen=%d" % [name, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(3)
	main.ui.toggle_trait("konusturma")
	main.ui.toggle_trait("gozlem")
	main.ui.begin_case()
	while main.ui.has_dialogue():
		main.ui.skip_dialogue()
		await _frames(1)
	main.ui.visible = not hide_ui
	main.kalite.secim = 3
	main.kalite.uygula(4)
	var city = main.city
	for v in VIEWS:
		if not _wanted(v[0]):
			continue
		main.player.global_position = city.place_point(v[1], v[2])
		main.cam.yaw = rad_to_deg(city.place_yaw(v[1])) + float(v[3])
		main.cam.distance = v[4]
		main.cam.pitch = v[5]
		main.cam.snap()
		main.session.hours = float(v[6]) - float(main.data.get("startHour", 6.5))
		main.call("_update_daylight", float(v[6]))
		main._last_hour = float(v[6])
		await _save(v[0])
	for r in ROOMS:
		if not _wanted(r[0]):
			continue
		main.session.hours = 3.0
		main.enter_room(r[1])
		if r.size() > 2:
			main.player.global_position = city.rooms[r[1]].xf * (r[2] as Vector3)
			main.cam.yaw = rad_to_deg(city.room_yaw(r[1])) + 180.0 + float(r[3])
			main.cam.pitch = r[4]
			main.cam.snap()
		await _frames(30)
		await _save(r[0])
	quit()
