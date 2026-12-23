## Kişilerin yüz resimleri: oyundaki 3D modelin kendisi küçük bir sahnede, stüdyo ışığıyla bir kez çizilir.
## Böylece konuşma kutusundaki, telefondaki ve listelerdeki yüz, sokakta görülen kişiyle aynı olur.
extends Node

const Person := preload("res://scripts/game/person.gd")
const Deliller := preload("res://scripts/game/deliller.gd")
const BOYUT := Vector2i(256, 288)

var _hazir := {}  # anahtar -> ViewportTexture


## anahtar: kişi kimliği. kur: Person düğümünü giydiren işlev (Person) -> void.
func al(anahtar: String, kur: Callable) -> Texture2D:
	if _hazir.has(anahtar):
		return _hazir[anahtar]
	var p := Person.new()
	kur.call(p)
	var b: float = p.bas_boyu()
	var vp := _studyo(p, 19.0, Vector3(0.0, b + 0.05, 1.75), Vector3(0.0, b - 0.055, 0.0))
	p.rotation.y = deg_to_rad(-16.0)
	_hazir[anahtar] = vp.get_texture()
	_ciz(vp, p)
	return _hazir[anahtar]


## Delilin fotoğrafı (bkz. deliller.gd): nesne çerçeveye sığacak uzaklıktan, çapraz yukarıdan çekilir.
func delil(ad: String) -> Texture2D:
	var anahtar := "delil/" + ad
	if _hazir.has(anahtar):
		return _hazir[anahtar]
	var n: Node3D = Deliller.yap(ad)
	var kutu := AABB()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var xf := mi.transform
		var ust := mi.get_parent()
		while ust != n:
			xf = (ust as Node3D).transform * xf
			ust = ust.get_parent()
		var a := xf * mi.get_aabb()
		kutu = a if kutu.size == Vector3.ZERO else kutu.merge(a)
	var o := kutu.get_center()
	var r := kutu.size.length() * 0.5
	var bak := Vector3(-0.35, 1.0, -0.75).normalized() if kutu.size.y < 0.2 else Vector3(-0.5, 0.45, -1.0).normalized()
	var vp := _studyo(n, 24.0, o + bak * r * 3.6, o)
	_hazir[anahtar] = vp.get_texture()
	_ciz(vp, n)
	return _hazir[anahtar]


## Kendi dünyası olan küçük sahne: kehribar ana ışık soldan, soğuk kenar ışığı arkadan.
func _studyo(konu: Node3D, aci: float, goz: Vector3, bakis: Vector3) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = BOYUT
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.positional_shadow_atlas_size = 0
	add_child(vp)
	vp.add_child(konu)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#A9BAD0")
	env.ambient_light_energy = 0.75
	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = aci
	cam.near = 0.02
	vp.add_child(cam)
	cam.look_at_from_position(goz, bakis)
	cam.make_current()
	var arka := (goz - bakis).normalized()
	var yon := rad_to_deg(atan2(arka.x, arka.z))
	for l in [[Vector3(-38, yon - 48.0, 0), Color("#FFE8C8"), 1.25], [Vector3(-15, yon + 150.0, 0), Color("#7FB2FF"), 0.9]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_color = l[1]
		d.light_energy = l[2]
		vp.add_child(d)
	return vp


## Duruş animasyonu otursun diye birkaç kare bekler, son kareyi saklar, modeli bırakır.
func _ciz(vp: SubViewport, p: Node3D) -> void:
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 4:
		await RenderingServer.frame_post_draw
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	p.queue_free()
