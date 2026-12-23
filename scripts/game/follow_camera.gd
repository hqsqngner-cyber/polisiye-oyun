## Üçüncü şahıs kamera: oyuncuyu (ya da aracı) arkasından izler. Parmakla sürükleyince döner, kıstırınca yakınlaşır.
## Odalarda kamera odanın içindedir ve duvarlara, eşyalara çarpar; uzaklaştırınca oda yukarıdan görünür.
## Konuşmada iki kişiye yaklaşır ("yüz yüze" görünüm).
extends Camera3D

var follow: Node3D
var yaw := 0.0          # derece; 0 = kamera güneyde, kuzeye bakar
var pitch := 11.0
var distance := 7.0
var min_distance := 3.5
var max_distance := 34.0
var degrees_per_pixel := 0.25

var _focus := Vector3.ZERO
var _talk := false
var _talk_center := Vector3.ZERO
var _talk_pos := Vector3.ZERO
var _cur_pos := Vector3.ZERO
var _initialized := false
const TALK_FOV := 42.0
var _base_fov := 55.0
## Dışarıda kamera binalara çarpar: arada bina kalırsa kamera oyuncuya doğru yaklaşır (bina gizlenmez).
var collide := false
var collision_mask := 1
## Oda görünümü (anchored): oda_xf odanın yeri, oda_yari yarı genişlik, yükseklik ve yarı derinlik.
## Yukarıdan bakışta (tepeden) kamera odanın ortasına da bakar; oda ekranı doldurur.
var anchored := false
var tepeden := false
var oda_xf := Transform3D.IDENTITY
var oda_yari := Vector3(4, 3, 4)
var oda_uzaklik := 9.0
## Kamera oyuncunun başına değecek kadar yakın: oyuncu gizlenir, oda onun gözünden görünür.
var goz := false
var _oda_d := 0.0
const ANCHOR_WEIGHT := 0.6
const ODA_FOV := 62.0
const ODA_YAKIN := 3.3
const ODA_EN_UZAK := 4.6


func rotate_by(pixel_delta: Vector2) -> void:
	yaw -= pixel_delta.x * degrees_per_pixel
	var alt := -4.0
	if anchored:
		alt = 25.0 if tepeden else -25.0
	pitch = clampf(pitch + pixel_delta.y * degrees_per_pixel, alt, 80.0 if not anchored or tepeden else 50.0)


func zoom_by(amount: float) -> void:
	if not anchored:
		distance = clampf(distance + amount, min_distance, max_distance)
	elif tepeden:
		distance = minf(distance + amount, oda_uzaklik * 1.25)
		if distance < oda_uzaklik * 0.75:
			_oda_bakisi(false)
	else:
		distance = maxf(distance + amount, 0.4)
		if distance > ODA_EN_UZAK:
			_oda_bakisi(true)


func _oda_bakisi(yukaridan: bool) -> void:
	tepeden = yukaridan
	distance = oda_uzaklik if yukaridan else ODA_YAKIN
	pitch = 46.0 if yukaridan else 10.0
	_oda_d = 0.0
	snap()


## Odaya girince: xf odanın yeri, yari (yarı genişlik, yükseklik, yarı derinlik), uzaklik yukarıdan bakışın mesafesi.
func odaya_gir(xf: Transform3D, yari: Vector3, uzaklik: float) -> void:
	anchored = true
	collide = false
	oda_xf = xf
	oda_yari = yari
	oda_uzaklik = uzaklik
	_oda_bakisi(false)


func disari_cik() -> void:
	anchored = false
	tepeden = false
	goz = false
	distance = 7.0
	pitch = 11.0
	snap()


## Konuşma görünümü: oyuncunun (a) omzunun üstünden karşıdakine (b) bakar. Sağdaki konuşma paneli
## yüzleri kapatmasın diye iki kişi ekranın sol yarısında kalır. Arkada duvar ya da dolap varsa kamera biraz
## yana kayar; orada da yer yoksa karşıdakine başkomiserin gözünden bakar.
func set_talk(a: Vector3, b: Vector3, boy := 1.62) -> void:
	_talk = true
	var d := Vector3(b.x - a.x, 0, b.z - a.z)
	var gap := clampf(d.length(), 1.0, 2.4)
	if d.length() < 0.1:
		d = Vector3(0, 0, -1)
	d = d.normalized()
	var face := b + Vector3.UP * (boy - 0.08)
	# yüzler gerçekçi: karşıdaki kişi belden yukarı görünür, başkomiser omzuyla kadrajın solunda kalır
	for deg: float in [0.0, 20.0, -20.0, 38.0, -38.0]:
		var dir := d.rotated(Vector3.UP, deg_to_rad(deg))
		var right := dir.cross(Vector3.UP).normalized()
		_talk_pos = b - dir * (gap + 0.55) + right * 0.66 + Vector3.UP * (boy + 0.06)
		_talk_center = b + Vector3.UP * (boy - 0.20) + right * 0.50
		if _clip(face, _talk_pos) == _talk_pos:
			return
	# dar yer: başkomiserin gözünden bakış
	var side := d.cross(Vector3.UP).normalized()
	_talk_pos = b - d * (gap * 0.92) + Vector3.UP * (boy + 0.02)
	_talk_center = b + Vector3.UP * (boy - 0.20) + side * 0.42


func clear_talk() -> void:
	_talk = false


## Bir sonraki karede kamerayı yumuşatmadan yerine koyar (kapıdan girip çıkınca).
func snap() -> void:
	_initialized = false


## Kamera aracın ya da yürüyen başkomiserin arkasına doğru yavaşça döner.
func align_behind(forward: Vector3, delta: float, hiz := 1.5) -> void:
	var target := rad_to_deg(atan2(-forward.x, -forward.z))
	yaw = rad_to_deg(lerp_angle(deg_to_rad(yaw), deg_to_rad(target), clampf(delta * hiz, 0.0, 1.0)))


func _process(delta: float) -> void:
	if follow == null:
		return
	var icerde := anchored and not tepeden
	fov = lerpf(fov, TALK_FOV if _talk else (ODA_FOV if icerde else _base_fov), clampf(delta * 5.0, 0.0, 1.0))
	if _talk or not icerde:
		goz = false
	if _talk:
		_focus = _focus.lerp(_talk_center, clampf(delta * 5.0, 0.0, 1.0))
		_cur_pos = _cur_pos.lerp(_talk_pos, clampf(delta * 5.0, 0.0, 1.0))
		global_position = _cur_pos
		look_at(_focus, Vector3.UP)
		return
	if icerde:
		_oda_ici(delta)
		return
	var target_focus := follow.global_position + Vector3.UP * (1.2 if anchored else 1.7)
	if anchored:
		target_focus = target_focus.lerp(oda_xf.origin + Vector3.UP * 0.9, ANCHOR_WEIGHT)
	if not _initialized:
		_focus = target_focus
	_focus = _focus.lerp(target_focus, clampf(delta * 6.0, 0.0, 1.0))
	var pr := deg_to_rad(pitch)
	var yr := deg_to_rad(yaw)
	var want := _focus + Vector3(sin(yr) * cos(pr), sin(pr), cos(yr) * cos(pr)) * distance
	var clipped := false
	if collide:
		var hit := _clip(_focus, want)
		if hit != want:
			want = hit
			clipped = true
	if not _initialized:
		_cur_pos = want
		_initialized = true
	if clipped and _cur_pos.distance_to(_focus) > want.distance_to(_focus):
		_cur_pos = want  # duvarın içine girmesin: yaklaşma anında
	else:
		_cur_pos = _cur_pos.lerp(want, clampf(delta * 8.0, 0.0, 1.0))
	global_position = _cur_pos
	look_at(_focus, Vector3.UP)


## Odanın içinden bakış: oyuncunun arkasında, omzunun biraz sağında. Duvar ya da eşya araya girerse kamera yaklaşır.
func _oda_ici(delta: float) -> void:
	var pr := deg_to_rad(pitch)
	var yr := deg_to_rad(yaw)
	var geri := Vector3(sin(yr) * cos(pr), sin(pr), cos(yr) * cos(pr))
	var sag := Vector3(cos(yr), 0, -sin(yr))
	var bas := follow.global_position + Vector3.UP * 1.58
	var odak := bas + sag * _bosluk(bas, sag, 0.42)
	if not _initialized:
		_focus = odak
	_focus = _focus.lerp(odak, clampf(delta * 10.0, 0.0, 1.0))
	var d := _bosluk(_focus, geri, distance)
	# yaklaşma anında, uzaklaşma yavaş: kamera duvarın içine girmez, eşyaların yanında titremez
	_oda_d = d if not _initialized or d < _oda_d else lerpf(_oda_d, d, clampf(delta * 3.0, 0.0, 1.0))
	goz = _oda_d < (1.0 if goz else 0.8)
	_cur_pos = bas + (_focus - bas) * 0.3 if goz else _focus + geri * _oda_d
	_initialized = true
	global_position = _cur_pos
	look_at(_cur_pos - geri, Vector3.UP)


## from noktasından yon yönünde, odanın duvarlarına ve eşyalara çarpmadan gidilebilecek uzaklık (en çok d).
func _bosluk(from: Vector3, yon: Vector3, d: float) -> float:
	const PAY := 0.24
	var p := oda_xf.affine_inverse() * from
	var v := oda_xf.basis.inverse() * yon
	var alt := Vector3(-oda_yari.x + PAY, 0.25, -oda_yari.z + PAY)
	var ust := Vector3(oda_yari.x - PAY, oda_yari.y - PAY, oda_yari.z - PAY)
	for i in 3:
		if absf(v[i]) > 0.0001:
			d = minf(d, maxf(0.0, ((ust[i] if v[i] > 0.0 else alt[i]) - p[i]) / v[i]))
	var q := PhysicsRayQueryParameters3D.create(from, from + yon * (d + PAY), collision_mask)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		d = minf(d, maxf(0.0, from.distance_to(hit.position) - PAY))
	return d


## Kameranın yere izdüşen bakış yönü (ileri), joystick yönünü dünyaya çevirmek için.
func ground_forward() -> Vector3:
	var f := -global_transform.basis.z
	f.y = 0
	return f.normalized() if f.length() > 0.01 else Vector3(0, 0, -1)


## Odaktan istenen kamera noktasına ışın atar; arada bina varsa kamerayı engelin önüne çeker.
func _clip(from: Vector3, to: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	if space == null:
		return to
	var dir := to - from
	var len := dir.length()
	if len < 0.01:
		return to
	dir /= len
	var q := PhysicsRayQueryParameters3D.create(from, to + dir * 0.6, collision_mask)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return to
	var d := maxf(1.5, from.distance_to(hit.position) - 0.6)
	return from + dir * d
