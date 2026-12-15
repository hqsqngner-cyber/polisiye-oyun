## Geliştirme aracı: şehirden birkaç sabit görüntü çeker (grafik ayarlarını karşılaştırmak için).
## godot --rendering-driver opengl3 --path . --script res://tools/grafik_cek.gd -- --cikti=/tmp/grafik
extends SceneTree

var out_dir := "/tmp/grafik"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cikti="):
			out_dir = a.trim_prefix("--cikti=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(5)
	main.ui.toggle_trait("konusturma")
	main.ui.toggle_trait("gozlem")
	main.ui.begin_case()
	while main.ui.has_dialogue():
		main.ui.skip_dialogue()
		await _frames(1)
	var city = main.city
	var views := [
		["firin-sokak", "firin", Vector3(-2.0, 0, 12.0), 200.0, 14.0, 30.0, 7.2],
		["firin-yakin", "firin", Vector3(1.0, 0, 6.5), 180.0, 9.0, 40.0, 10.0],
		["kavsak-oglen", "eczane", Vector3(0, 0, 12.0), 30.0, 22.0, 28.0, 12.5],
		["park-ikindi", "buro", Vector3(0, 0, 9.0), 150.0, 18.0, 30.0, 16.5],
		["sahil-aksam", "liman_kahvesi", Vector3(0, 0, -8.0), 180.0, 22.0, 24.0, 18.6],
		["gece", "firin", Vector3(-2.0, 0, 12.0), 200.0, 16.0, 34.0, 21.5],
	]
	for v in views:
		var p: Vector3 = city.place_point(v[1], v[2])
		main.player.global_position = p
		main.cam.yaw = rad_to_deg(city.place_yaw(v[1])) + float(v[3])
		main.cam.distance = v[4]
		main.cam.pitch = v[5]
		main.session.hours = float(v[6]) - float(main.data.get("startHour", 6.5))
		main.call("_update_daylight", float(v[6]))
		main._last_hour = float(v[6])
		await _frames(25)
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(v[0] + ".png"))
		print("GRAFIK ", v[0])
	quit()
