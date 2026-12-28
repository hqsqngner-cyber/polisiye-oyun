## Şehrin kodla kurulan yapıları: cami, saat kulesi, halı saha, pazar yeri, otopark,
## balıkçı iskelesi, çay bahçesi ve bayrak direği. Hepsi kodla kurulur, dışarıdan model kullanılmaz.
## Yerel eksen: yapının önü -z (city.gd'deki yer düzeniyle aynı), y=0 kaldırım.
extends RefCounted

const Gorsel := preload("res://scripts/game/gorsel.gd")
const Araba := preload("res://scripts/game/araba.gd")

var city
## Saat kulesinin akrep ve yelkovanları: [akrep, yelkovan] (oyunun saatini gösterir)
var _ibreler: Array = []


# ---------- Ağ örme ----------

## Malzemeye göre yüzeyleri toplayan küçük yardımcı; sonunda tek ağ verir.
class Orgu:
	var st := {}
	var sira: Array = []

	func _al(mat: Material) -> SurfaceTool:
		if not st.has(mat):
			var s := SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			st[mat] = s
			sira.append(mat)
		return st[mat]

	func dortgen(mat: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv := []) -> void:
		var s := _al(mat)
		var n := (c - a).cross(b - a).normalized()
		var u: Array = uv if uv.size() == 4 else [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
		var p := [a, b, c, d]
		for i in [0, 1, 2, 0, 2, 3]:
			s.set_normal(n)
			s.set_uv(u[i])
			s.add_vertex(p[i])

	## Kutu; uv verilirse bütün köşeler atlastaki o noktayı kullanır.
	func kutu(mat: Material, o: Vector3, b: Vector3, uv := Vector2.ZERO, yaw := 0.0) -> void:
		var h := b * 0.5
		var bas := Basis(Vector3.UP, yaw)
		var u := [uv, uv, uv, uv]
		for f in [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD], [Vector3.UP, Vector3.BACK, Vector3.RIGHT],
				[Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT], [Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]:
			var n: Vector3 = f[0]
			var up: Vector3 = f[1]
			var r := up.cross(n)
			var c := n * h
			var p := func(i: float, j: float) -> Vector3: return o + bas * (c + r * h * i + up * h * j)
			dortgen(mat, p.call(-1, -1), p.call(-1, 1), p.call(1, 1), p.call(1, -1), u)

	## Önü -z'ye (döndürülmüş) bakan düz levha.
	func levha(mat: Material, o: Vector3, bas: Basis, b: Vector2, uv := Vector2.ZERO) -> void:
		var x := bas * Vector3(b.x * 0.5, 0, 0)
		var y := Vector3(0, b.y * 0.5, 0)
		dortgen(mat, o + x - y, o + x + y, o - x + y, o - x - y, [uv, uv, uv, uv])

	## İki yüzü de görünen, dokusu metreyle ölçülen levha (korkuluk, tel örgü).
	func perde(mat: Material, a: Vector3, b: Vector3, h: float) -> void:
		var u := a.distance_to(b)
		var y := Vector3.UP * h
		dortgen(mat, a, a + y, b + y, b, [Vector2(0, h), Vector2(0, 0), Vector2(u, 0), Vector2(u, h)])
		dortgen(mat, b, b + y, a + y, a, [Vector2(u, h), Vector2(u, 0), Vector2(0, 0), Vector2(0, h)])

	## Döndürme yüzeyi: [yarıçap, yükseklik] noktaları (alttan üste). Kubbe, minare, kule için.
	func torna(mat: Material, o: Vector3, prof: Array, n := 16, uv := Vector2.ZERO, yumusak := true) -> void:
		var s := _al(mat)
		var norm: Array[Vector2] = []
		for i in prof.size():
			var a: Array = prof[maxi(i - 1, 0)]
			var b: Array = prof[mini(i + 1, prof.size() - 1)]
			norm.append(Vector2(b[1] - a[1], -(b[0] - a[0])).normalized())
		for i in prof.size() - 1:
			for k in n:
				var t0 := TAU * k / n
				var t1 := TAU * (k + 1) / n
				var fn := Vector2(prof[i + 1][1] - prof[i][1], -(prof[i + 1][0] - prof[i][0])).normalized()
				for q in [[i, t0], [i + 1, t1], [i, t1], [i, t0], [i + 1, t0], [i + 1, t1]]:
					var e := Vector3(cos(q[1]), 0, sin(q[1]))
					var nn: Vector2 = norm[q[0]] if yumusak else fn
					s.set_normal((e * nn.x + Vector3.UP * nn.y).normalized())
					s.set_uv(uv)
					s.add_vertex(o + e * float(prof[q[0]][0]) + Vector3.UP * float(prof[q[0]][1]))

	func ag() -> ArrayMesh:
		var m: ArrayMesh = null
		for mat in sira:
			var s: SurfaceTool = st[mat]
			s.index()
			m = s.commit(m)
			m.surface_set_material(m.get_surface_count() - 1, mat)
		return m


static func kubbe(r: float, y: float, basik := 0.92) -> Array:
	var out := []
	for i in 9:
		var a := i / 8.0 * PI / 2.0
		out.append([cos(a) * r, y + sin(a) * r * basik])
	return out


func _malzeme(ad: String) -> Material:
	return Gorsel.yapi(ad)


# ---------- Yerler ----------

## Yerin yapısını kurar. xf: yerin dönüşümü (önü -z). Çarpışma kutularını da ekler.
func kur(p: Dictionary, xf: Transform3D) -> void:
	var sz: Array = p.get("size", [1, 1])
	var w := float(sz[0]) * 10.0
	var d := float(sz[1]) * 10.0
	match String(p.yapi):
		"cami": _cami(xf)
		"saat_kulesi": _saat_kulesi(xf)
		"hali_saha": _hali_saha(xf, w, d)
		"pazar": _pazar(xf, w)
		"otopark": _otopark(xf, w, d)
		"iskele": _iskele(xf)
		"cay_bahcesi": _cay_bahcesi(xf, w)
		"havuz": _havuz(xf)
		"cesme": _cesme(xf)
		"tersane": _tersane(xf, w)
		"plaj": _plaj(xf, w)


func _ekle(m: Mesh, xf: Transform3D, ad: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.transform = xf
	mi.name = ad
	city.add_child(mi)
	return mi


func _engel(xf: Transform3D, o: Vector3, b: Vector3) -> void:
	city._add_box_collider(xf * o, b, xf.basis.get_euler().y)


## Cami: kesme taş gövde, büyük kubbe, yarım kubbeler, son cemaat yeri ve iki minare.
func _cami(xf: Transform3D) -> void:
	var o := Orgu.new()
	var tas := _malzeme("tas")
	var kursun := _malzeme("kursun")
	var duvar := _malzeme("duvar")
	var sove := _malzeme("sove")
	var cam := _malzeme("vitray")
	var G := 5.6  # gövdenin yarısı
	var oz := 2.4
	# basamak ve gövde
	o.kutu(tas, Vector3(0, 0.12, 0), Vector3(17.6, 0.24, 18.6))
	o.kutu(duvar, Vector3(0, 3.6, oz), Vector3(G * 2, 7.0, G * 2))
	o.kutu(sove, Vector3(0, 7.15, oz), Vector3(G * 2 + 0.5, 0.30, G * 2 + 0.5))
	# köşe kuleleri ve küçük kubbeler
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			var k := Vector3(a * (G - 0.9), 7.3, oz + b * (G - 0.9))
			o.torna(duvar, k, [[1.05, 0.0], [1.05, 1.1], [1.15, 1.1], [1.15, 1.25]], 8, Vector2.ZERO, false)
			o.torna(kursun, k, kubbe(1.12, 1.25), 14)
			_alem(o, k + Vector3.UP * 2.25, 0.5)
	# dört yarım kubbe, kasnak ve ana kubbe
	for a in 4:
		var y := Vector3(sin(a * PI / 2.0), 0, cos(a * PI / 2.0)) * 2.7
		o.torna(kursun, Vector3(y.x, 7.2, oz + y.z), kubbe(2.75, 0.1, 0.80), 18)
	var pr := [[4.15, 7.2], [4.15, 9.5], [4.35, 9.5], [4.35, 9.75]]
	o.torna(duvar, Vector3(0, 0, oz), pr, 24, Vector2.ZERO, false)
	for i in 16:
		var a := TAU * (i + 0.5) / 16.0
		var e := Vector3(sin(a), 0, cos(a))
		o.kutu(cam, Vector3(0, 8.7, oz) + e * 4.13, Vector3(0.55, 1.15, 0.12), Vector2.ZERO, a)
	o.torna(kursun, Vector3(0, 0, oz), kubbe(4.30, 9.75, 0.86), 28)
	_alem(o, Vector3(0, 13.4, oz), 1.0)
	# gövde pencereleri: iki sıra kemerli
	for a in 4:
		var bs := Basis(Vector3.UP, a * PI / 2.0)
		for x in [-3.6, -1.2, 1.2, 3.6]:
			for y in [2.2, 5.0]:
				if a == 0 and y < 3.0:
					continue
				var h := 1.7 if y < 3.0 else 1.4
				o.kutu(sove, Vector3(0, 0, oz) + bs * Vector3(x, y, -G - 0.02), Vector3(1.05, h + 0.2, 0.10), Vector2.ZERO, a * PI / 2.0)
				o.kutu(cam, Vector3(0, 0, oz) + bs * Vector3(x, y, -G - 0.06), Vector3(0.78, h, 0.08), Vector2.ZERO, a * PI / 2.0)
				_yarim_daire(o, cam, Vector3(0, 0, oz) + bs * Vector3(x, y + h * 0.5, -G - 0.10), 0.39, bs)
	# son cemaat yeri: sütunlar, kemerler, üç küçük kubbe
	var fz := oz - G
	for x in [-5.0, -1.75, 1.75, 5.0]:
		o.torna(tas, Vector3(x, 0.24, fz - 2.9), [[0.30, 0.0], [0.30, 0.25], [0.20, 0.35], [0.19, 2.9], [0.30, 3.1], [0.30, 3.3]], 10)
	o.kutu(duvar, Vector3(0, 3.85, fz - 1.55), Vector3(10.7, 0.65, 3.1))
	o.kutu(sove, Vector3(0, 4.22, fz - 1.55), Vector3(11.0, 0.14, 3.4))
	for x in [-3.4, 0.0, 3.4]:
		o.torna(kursun, Vector3(x, 4.2, fz - 1.55), kubbe(1.45, 0.08, 0.75), 18)
		_alem(o, Vector3(x, 5.35, fz - 1.55), 0.4)
	# taç kapı
	o.kutu(sove, Vector3(0, 1.75, fz - 0.10), Vector3(2.4, 3.1, 0.3))
	o.kutu(_malzeme("ahsap"), Vector3(0, 1.5, fz - 0.28), Vector3(1.5, 2.5, 0.08))
	o.kutu(_malzeme("altin"), Vector3(0, 2.95, fz - 0.28), Vector3(1.6, 0.32, 0.06))
	# minareler
	for x in [-1.0, 1.0]:
		var m := Vector3(x * (G + 1.2), 0, oz - G + 1.0)
		o.kutu(duvar, m + Vector3(0, 2.0, 0), Vector3(1.9, 4.0, 1.9))
		o.torna(duvar, m, [[1.05, 4.0], [0.72, 5.0], [0.70, 12.6]], 12)
		o.torna(tas, m, [[0.70, 12.4], [1.22, 13.1], [1.25, 13.1], [1.25, 14.0], [1.12, 14.0], [1.12, 13.2], [0.62, 13.2]], 14, Vector2.ZERO, false)
		o.torna(duvar, m, [[0.62, 13.1], [0.60, 17.0]], 12)
		o.torna(tas, m, [[0.60, 16.8], [0.98, 17.4], [1.0, 17.4], [1.0, 18.2], [0.88, 18.2], [0.88, 17.5], [0.52, 17.5]], 14, Vector2.ZERO, false)
		o.torna(duvar, m, [[0.52, 17.4], [0.50, 20.0], [0.66, 20.1]], 12)
		o.torna(kursun, m, [[0.66, 20.1], [0.45, 21.6], [0.02, 24.4]], 14)
		_alem(o, m + Vector3.UP * 24.3, 0.8)
		for y in [14.0, 18.2]:
			var kandil := Gorsel.hale(3.4, Color(1.0, 0.86, 0.55), 0.55)
			kandil.position = xf * (m + Vector3.UP * y)
			city.add_child(kandil)
		_engel(xf, m + Vector3(0, 3, 0), Vector3(2.0, 6, 2.0))
	# şadırvan
	var s := Vector3(0, 0, -7.4)
	o.torna(tas, s, [[1.55, 0.24], [1.55, 0.95], [1.70, 1.0], [1.70, 1.1], [1.35, 1.1], [1.35, 0.8], [0.0, 0.8]], 12, Vector2.ZERO, false)
	o.torna(_malzeme("su"), s, [[1.36, 1.0], [0.0, 1.0]], 12)
	o.torna(tas, s, [[0.22, 0.8], [0.16, 1.7], [0.42, 1.75], [0.42, 1.85], [0.0, 1.85]], 10)
	_ekle(o.ag(), xf, "Cami")
	_engel(xf, Vector3(0, 4, oz), Vector3(G * 2 + 0.2, 8, G * 2 + 0.2))
	_engel(xf, s + Vector3(0, 0.8, 0), Vector3(3.0, 1.6, 3.0))
	for x in [-5.0, 5.0, -1.75, 1.75]:
		_engel(xf, Vector3(x, 1.5, fz - 2.9), Vector3(0.5, 3, 0.5))
	# gece kubbeye vuran sıcak ışık
	var isik := Gorsel.hale(17.0, Color(1.0, 0.78, 0.45), 0.16)
	isik.position = xf * Vector3(0, 10.0, oz)
	city.add_child(isik)


func _alem(o: Orgu, p: Vector3, s: float) -> void:
	o.torna(_malzeme("altin"), p, [[0.05 * s, -0.1], [0.16 * s, 0.15 * s], [0.05 * s, 0.35 * s], [0.12 * s, 0.5 * s], [0.03 * s, 0.7 * s], [0.02 * s, 1.0 * s]], 8)
	# hilal: iki yay arasında şerit
	var m := _malzeme("altin")
	var c := p + Vector3.UP * 1.2 * s
	for i in 8:
		var a0 := deg_to_rad(-60.0 + i * 37.5) + PI
		var a1 := deg_to_rad(-60.0 + (i + 1) * 37.5) + PI
		var k0 := sin((i / 8.0) * PI) * 0.10 * s + 0.015
		var k1 := sin(((i + 1) / 8.0) * PI) * 0.10 * s + 0.015
		var r := 0.26 * s
		var v := func(a: float, q: float) -> Vector3: return c + Vector3(sin(a) * q, -cos(a) * q * -1.0, 0)
		o.dortgen(m, v.call(a0, r - k0), v.call(a0, r), v.call(a1, r), v.call(a1, r - k1))
		o.dortgen(m, v.call(a1, r - k1), v.call(a1, r), v.call(a0, r), v.call(a0, r - k0))


func _yarim_daire(o: Orgu, mat: Material, c: Vector3, r: float, bs: Basis) -> void:
	for i in 6:
		var a := PI * i / 6.0
		var b := PI * (i + 1) / 6.0
		o.dortgen(mat, c, c + bs * Vector3(cos(b) * r, sin(b) * r, 0), c + bs * Vector3(cos(a) * r, sin(a) * r, 0), c)


## Taş saat kulesi; dört yüzündeki saat oyunun saatini gösterir.
func _saat_kulesi(xf: Transform3D) -> void:
	var o := Orgu.new()
	var tas := _malzeme("tas")
	var duvar := _malzeme("duvar")
	var sove := _malzeme("sove")
	var cam := _malzeme("vitray")
	for i in 3:
		o.kutu(tas, Vector3(0, 0.12 + i * 0.24, 0), Vector3(7.0 - i * 1.0, 0.24, 7.0 - i * 1.0))
	o.kutu(duvar, Vector3(0, 2.7, 0), Vector3(3.6, 4.0, 3.6))
	o.kutu(sove, Vector3(0, 4.8, 0), Vector3(4.1, 0.35, 4.1))
	o.kutu(duvar, Vector3(0, 8.0, 0), Vector3(2.7, 6.2, 2.7))
	o.kutu(sove, Vector3(0, 11.2, 0), Vector3(3.3, 0.35, 3.3))
	o.kutu(duvar, Vector3(0, 12.6, 0), Vector3(2.9, 2.6, 2.9))
	o.kutu(sove, Vector3(0, 14.05, 0), Vector3(3.4, 0.35, 3.4))
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			o.torna(tas, Vector3(a * 1.05, 14.2, b * 1.05), [[0.22, 0.0], [0.16, 0.2], [0.16, 1.7], [0.24, 1.9]], 10)
	o.kutu(tas, Vector3(0, 16.2, 0), Vector3(2.9, 0.3, 2.9))
	o.torna(_malzeme("kursun"), Vector3(0, 16.3, 0), kubbe(1.35, 0.0, 1.0), 18)
	_alem(o, Vector3(0, 17.6, 0), 0.9)
	o.torna(_malzeme("altin"), Vector3(0, 14.5, 0), [[0.50, 0.0], [0.42, 0.35], [0.25, 0.75], [0.05, 0.9]], 12)
	for a in 4:
		var bs := Basis(Vector3.UP, a * PI / 2.0)
		# kemerli niş, dar pencere ve saat kadranı
		o.kutu(sove, bs * Vector3(0, 2.5, -1.82), Vector3(1.6, 2.9, 0.12), Vector2.ZERO, a * PI / 2.0)
		o.kutu(_malzeme("koyu"), bs * Vector3(0, 2.4, -1.88), Vector3(1.1, 2.5, 0.08), Vector2.ZERO, a * PI / 2.0)
		o.kutu(sove, bs * Vector3(0, 7.6, -1.37), Vector3(0.8, 2.6, 0.10), Vector2.ZERO, a * PI / 2.0)
		o.kutu(cam, bs * Vector3(0, 7.6, -1.42), Vector3(0.5, 2.2, 0.08), Vector2.ZERO, a * PI / 2.0)
		_kadran(xf * Transform3D(bs, bs * Vector3(0, 12.6, -1.47)))
	_ekle(o.ag(), xf, "SaatKulesi")
	_engel(xf, Vector3(0, 3, 0), Vector3(5.0, 6, 5.0))


func _kadran(xf: Transform3D) -> void:
	var kok := Node3D.new()
	kok.name = "Kadran"
	kok.transform = xf
	city.add_child(kok)
	var disk := func(r: float, z: float, mat: Material) -> void:
		var c := CylinderMesh.new()
		c.top_radius = r
		c.bottom_radius = r
		c.height = 0.05
		c.radial_segments = 28
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.rotation.x = PI / 2.0
		mi.position.z = z
		mi.material_override = mat
		kok.add_child(mi)
	disk.call(1.12, 0.0, _malzeme("altin"))
	disk.call(1.0, -0.03, _malzeme("kadran"))
	for i in 12:
		var t := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.07 if i % 3 == 0 else 0.04, 0.20 if i % 3 == 0 else 0.13, 0.03)
		t.mesh = b
		t.material_override = _malzeme("koyu")
		t.position = Vector3(sin(i * TAU / 12.0) * 0.83, cos(i * TAU / 12.0) * 0.83, -0.07)
		t.rotation.z = -i * TAU / 12.0
		kok.add_child(t)
	var ibre := func(boy: float, en: float, z: float) -> Node3D:
		var p := Node3D.new()
		p.position.z = z
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(en, boy, 0.03)
		mi.mesh = b
		mi.position.y = boy * 0.38
		mi.material_override = _malzeme("koyu")
		p.add_child(mi)
		kok.add_child(p)
		return p
	_ibreler.append([ibre.call(0.55, 0.09, -0.10), ibre.call(0.84, 0.06, -0.13)])


func saati_goster(saat: float) -> void:
	for i in _ibreler:
		# kadran -z yönüne bakar: karşıdan bakana göre saat yönü yerel z çevresinde artı yöndür
		(i[0] as Node3D).rotation.z = fmod(saat, 12.0) / 12.0 * TAU
		(i[1] as Node3D).rotation.z = fmod(saat, 1.0) * TAU


## Halı saha: yeşil zemin, beyaz çizgiler, kaleler, tel örgü ve projektörler.
func _hali_saha(xf: Transform3D, w: float, d: float) -> void:
	var o := Orgu.new()
	var x := w * 0.5 - 1.2
	var z := d * 0.5 - 1.2
	for i in 8:
		var a := -x + i * x / 4.0
		o.kutu(_malzeme("hali_a" if i % 2 == 0 else "hali_b"), Vector3(a + x / 8.0, 0.02, 0), Vector3(x / 4.0, 0.06, z * 2))
	var c := _malzeme("cizgi")
	var ciz := func(p: Vector3, b: Vector3) -> void: o.kutu(c, p + Vector3.UP * 0.055, b + Vector3.UP * 0.012)
	ciz.call(Vector3(0, 0, -z + 0.4), Vector3(x * 2 - 0.8, 0, 0.09))
	ciz.call(Vector3(0, 0, z - 0.4), Vector3(x * 2 - 0.8, 0, 0.09))
	ciz.call(Vector3(0, 0, 0), Vector3(0.09, 0, z * 2 - 0.8))
	for s in [-1.0, 1.0]:
		ciz.call(Vector3(s * (x - 0.4), 0, 0), Vector3(0.09, 0, z * 2 - 0.8))
		ciz.call(Vector3(s * (x - 3.6), 0, 0), Vector3(0.09, 0, 8.0))
		for q in [-4.0, 4.0]:
			ciz.call(Vector3(s * (x - 2.0), 0, q), Vector3(3.2, 0, 0.09))
		# kale
		for q in [-1.5, 1.5]:
			o.kutu(_malzeme("beyaz"), Vector3(s * (x - 0.4), 1.05, q), Vector3(0.10, 2.1, 0.10))
		o.kutu(_malzeme("beyaz"), Vector3(s * (x - 0.4), 2.1, 0), Vector3(0.10, 0.10, 3.1))
	for i in 20:
		var a := TAU * i / 20.0
		o.kutu(c, Vector3(cos(a) * 2.6, 0.055, sin(a) * 2.6), Vector3(0.09, 0.012, 0.85), Vector2.ZERO, -a)
	# tel örgü: direkler ve yarı saydam ağ
	var ag := _malzeme("tel")
	for e in [[Vector3(-x, 0, -z), Vector3(x, 0, -z)], [Vector3(x, 0, -z), Vector3(x, 0, z)], [Vector3(x, 0, z), Vector3(-x, 0, z)], [Vector3(-x, 0, z), Vector3(-x, 0, -z)]]:
		var p: Vector3 = e[0]
		var q: Vector3 = e[1]
		var u := p.distance_to(q)
		o.dortgen(ag, p, p + Vector3.UP * 3.6, q + Vector3.UP * 3.6, q, [Vector2(0, 0), Vector2(0, 3.6), Vector2(u, 3.6), Vector2(u, 0)])
		o.dortgen(ag, q, q + Vector3.UP * 3.6, p + Vector3.UP * 3.6, p, [Vector2(0, 0), Vector2(0, 3.6), Vector2(u, 3.6), Vector2(u, 0)])
		var n := int(u / 3.0)
		for i in n:
			o.kutu(_malzeme("demir"), p.lerp(q, float(i) / n) + Vector3.UP * 1.8, Vector3(0.08, 3.6, 0.08))
		o.kutu(_malzeme("demir"), (p + q) * 0.5 + Vector3.UP * 3.6, Vector3(maxf(absf(q.x - p.x), 0.06), 0.06, maxf(absf(q.z - p.z), 0.06)))
		_engel(xf, (p + q) * 0.5 + Vector3.UP * 1.5, Vector3(maxf(absf(q.x - p.x), 0.3), 3.0, maxf(absf(q.z - p.z), 0.3)))
	# projektörler
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			var k := Vector3(a * x, 0, b * z)
			o.kutu(_malzeme("demir"), k + Vector3.UP * 3.6, Vector3(0.16, 7.2, 0.16))
			o.kutu(_malzeme("demir"), k + Vector3(0, 7.2, 0), Vector3(1.5, 0.12, 0.12))
			for i in 3:
				o.kutu(city.lamp_malzemesi(), k + Vector3(-0.5 + i * 0.5, 7.05, -b * 0.12), Vector3(0.36, 0.30, 0.14))
			var h := Gorsel.hale(4.0, Color(0.92, 0.95, 1.0), 0.7)
			h.position = xf * (k + Vector3.UP * 7.05)
			city.add_child(h)
	var isik := Gorsel.isik_lekesi(Vector2(w * 1.15, d * 1.3), Color(0.85, 0.95, 0.85), 0.35)
	isik.transform = xf * Transform3D(Basis.from_scale(isik.scale), Vector3.UP * 0.10)
	city.add_child(isik)
	_ekle(o.ag(), xf, "HaliSaha")


## Kasanın içindeki tümsek (boy: x ve z kenarı, yuk: tepenin yüksekliği).
func _yigin(o: Orgu, ad: String, orta: Vector3, boy: Vector2, yuk: float) -> void:
	var m := _malzeme(ad)
	var p := func(i: int, j: int) -> Vector3:
		var u := i / 2.0 - 1.0
		var v := j / 3.0 - 1.0
		return orta + Vector3(u * boy.x * 0.5, 0.03 + yuk * (1.0 - u * u) * (1.0 - v * v * v * v), v * boy.y * 0.5)
	for i in 4:
		for j in 6:
			o.dortgen(m, p.call(i, j), p.call(i + 1, j), p.call(i + 1, j + 1), p.call(i, j + 1))


## Pazar yeri: renkli tenteli tezgâhlar, kasalarda sebze ve meyve.
func _pazar(xf: Transform3D, w: float) -> void:
	var o := Orgu.new()
	var n := int(w / 5.0)
	var tente := ["tente_kirmizi", "tente_mavi", "tente_yesil", "tente_sari"]
	var mey := ["domates", "limon", "yesil", "patlican", "portakal"]
	for r in 2:
		for i in n:
			var c := Vector3(-w * 0.5 + 2.5 + i * 5.0, 0, -2.4 + r * 5.0)
			for a in [-1.7, 1.7]:
				for b in [-1.2, 1.2]:
					o.kutu(_malzeme("demir"), c + Vector3(a, 1.25, b), Vector3(0.06, 2.5, 0.06))
			var t := _malzeme(tente[(i + r * 2) % 4])
			for s in 6:
				var x0 := -2.0 + s * 4.0 / 6.0
				var m := t if s % 2 == 0 else _malzeme("beyaz")
				var x1 := x0 + 4.0 / 6.0
				for q in [[-1.6, 2.25, 0.0, 2.95], [0.0, 2.95, 1.6, 2.25]]:
					o.dortgen(m, c + Vector3(x0, q[1], q[0]), c + Vector3(x0, q[3], q[2]), c + Vector3(x1, q[3], q[2]), c + Vector3(x1, q[1], q[0]))
					o.dortgen(m, c + Vector3(x1, q[1] - 0.02, q[0]), c + Vector3(x1, q[3] - 0.02, q[2]), c + Vector3(x0, q[3] - 0.02, q[2]), c + Vector3(x0, q[1] - 0.02, q[0]))
			o.kutu(_malzeme("ahsap_acik"), c + Vector3(0, 0.45, 0), Vector3(3.4, 0.9, 1.5))
			for s in 5:
				var kx := -1.35 + s * 0.68
				o.kutu(_malzeme("ahsap_acik"), c + Vector3(kx, 1.0, -0.2), Vector3(0.60, 0.20, 0.95))
				_yigin(o, "meyve_" + mey[(s + i * 2 + r) % 5], c + Vector3(kx, 1.09, -0.2), Vector2(0.55, 0.90), 0.13)
			_engel(xf, c + Vector3(0, 0.8, 0), Vector3(3.6, 1.6, 1.7))
	_ekle(o.ag(), xf, "Pazar")


## Otopark: çizgili zemin ve park etmiş arabalar.
func _otopark(xf: Transform3D, w: float, d: float) -> void:
	var o := Orgu.new()
	o.kutu(_malzeme("asfalt"), Vector3(0, 0.0, 0), Vector3(w - 1.4, 0.05, d - 1.4))
	var n := int((w - 2.0) / 2.9)
	for i in n + 1:
		o.kutu(_malzeme("cizgi"), Vector3(-n * 1.45 + i * 2.9, 0.03, 1.8), Vector3(0.10, 0.02, 4.8))
	_ekle(o.ag(), xf, "Otopark")
	for i in n:
		if (i * 7 + 3) % 5 == 0:
			continue
		var x := -n * 1.45 + 1.45 + i * 2.9
		city.park_et(xf * Transform3D(Basis(Vector3.UP, PI if i % 3 != 0 else 0.0), Vector3(x, 0.03, 1.8)), i * 5 + 2)


## Balıkçı barınağı: denize uzanan ahşap iskele, ağlar, kasalar.
func _iskele(xf: Transform3D) -> void:
	var o := Orgu.new()
	var ah := _malzeme("ahsap_acik")
	# yerin önü kuzeye bakar, iskele arkaya (denize, +z) uzanır
	for i in 46:
		o.kutu(ah, Vector3(0, -0.02, 5.2 + i * 0.5), Vector3(3.2, 0.10, 0.44))
	for i in 7:
		for s in [-1.0, 1.0]:
			o.torna(_malzeme("ahsap"), Vector3(s * 1.65, -2.5, 5.6 + i * 3.7), [[0.16, 0.0], [0.16, 3.3], [0.0, 3.34]], 8)
	for i in 3:
		o.kutu(_malzeme("ahsap_acik"), Vector3(-3.4 + i * 0.75, 0.25, 1.6), Vector3(0.68, 0.45, 0.5))
		o.kutu(_malzeme("beyaz"), Vector3(-3.4 + i * 0.75, 0.42, 1.6), Vector3(0.58, 0.14, 0.4))
	o.kutu(_malzeme("ahsap_acik"), Vector3(-3.0, 0.70, 1.6), Vector3(0.68, 0.42, 0.5))
	# ağ askısı
	for x in [1.4, 4.2]:
		o.kutu(_malzeme("ahsap"), Vector3(x, 0.95, 1.8), Vector3(0.10, 1.9, 0.10))
	o.kutu(_malzeme("ahsap"), Vector3(2.8, 1.85, 1.8), Vector3(3.0, 0.08, 0.08))
	for y in [1, 0]:
		var a := Vector3(1.5, 0.15, 1.8 + y * 0.02)
		var b := Vector3(4.1, 0.15, 1.8 + y * 0.02)
		var u := Vector3.UP * 1.7
		if y == 0:
			o.dortgen(_malzeme("tel"), a, a + u, b + u, b, [Vector2(0, 0), Vector2(0, 1.7), Vector2(2.6, 1.7), Vector2(2.6, 0)])
		else:
			o.dortgen(_malzeme("tel"), b, b + u, a + u, a, [Vector2(0, 0), Vector2(0, 1.7), Vector2(2.6, 1.7), Vector2(2.6, 0)])
	_ekle(o.ag(), xf, "Iskele")


## Çay bahçesi: şemsiyeli masalar ve hasır iskemleler.
func _cay_bahcesi(xf: Transform3D, w: float) -> void:
	var o := Orgu.new()
	var n := int(w / 4.0)
	for i in n:
		for r in 2:
			var c := Vector3(-w * 0.5 + 2.4 + i * 4.0, 0, -1.8 + r * 3.6)
			o.torna(_malzeme("beyaz"), c, [[0.30, 0.0], [0.06, 0.06], [0.05, 0.70], [0.58, 0.72], [0.58, 0.76], [0.0, 0.76]], 12)
			o.torna(_malzeme("demir"), c, [[0.03, 0.7], [0.03, 2.5]], 6)
			var t: String = ["tente_kirmizi", "tente_yesil"][(i + r) % 2]
			for k in 8:
				var a0 := TAU * k / 8.0
				var a1 := TAU * (k + 1) / 8.0
				var u := c + Vector3.UP * 2.6
				var p := func(a: float) -> Vector3: return c + Vector3(cos(a) * 1.45, 2.15, sin(a) * 1.45)
				var m := _malzeme(t if k % 2 == 0 else "beyaz")
				o.dortgen(m, p.call(a1), u, u, p.call(a0))
				o.dortgen(m, p.call(a0), u, u, p.call(a1))
			for k in 4:
				var a := TAU * k / 4.0 + 0.4
				var s := c + Vector3(cos(a), 0, sin(a)) * 0.98
				o.kutu(_malzeme("ahsap_acik"), s + Vector3.UP * 0.44, Vector3(0.42, 0.06, 0.42), Vector2.ZERO, -a)
				o.kutu(_malzeme("ahsap"), s + Vector3(cos(a), 0, sin(a)) * 0.20 + Vector3.UP * 0.72, Vector3(0.05, 0.52, 0.40), Vector2.ZERO, -a)
				for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					o.kutu(_malzeme("ahsap"), s + Basis(Vector3.UP, -a) * Vector3(q.x * 0.17, 0.21, q.y * 0.17), Vector3(0.04, 0.42, 0.04))
			_engel(xf, c + Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.0))
	_ekle(o.ag(), xf, "CayBahcesi")


## Direk ve dalgalanan bayrak.
func bayrak(p: Vector3, boy := 7.0) -> void:
	var o := Orgu.new()
	o.torna(_malzeme("beyaz"), Vector3.ZERO, [[0.16, 0.0], [0.16, 0.25], [0.06, 0.3], [0.045, boy], [0.0, boy + 0.02]], 10)
	_ekle(o.ag(), Transform3D(Basis.IDENTITY, p), "BayrakDiregi")
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.1, 1.4)
	pm.subdivide_width = 14
	pm.orientation = PlaneMesh.FACE_Z
	mi.mesh = pm
	mi.position = p + Vector3(1.10, boy - 0.8, 0)
	mi.material_override = Gorsel.yapi("bayrak")
	mi.name = "Bayrak"
	city.add_child(mi)


## Kent Parkı'nın ortası: yuvarlak mermer havuz, fıskiye, banklar ve fenerler.
func _havuz(xf: Transform3D) -> void:
	var o := Orgu.new()
	var tas := _malzeme("sove")
	o.torna(tas, Vector3.ZERO, [[5.6, 0.0], [5.6, 0.46], [5.0, 0.46], [5.0, 0.12], [0.0, 0.12]], 32, Vector2.ZERO, false)
	o.torna(_malzeme("su"), Vector3.ZERO, [[5.01, 0.34], [0.0, 0.34]], 32)
	o.torna(tas, Vector3.ZERO, [[0.55, 0.1], [0.40, 0.4], [0.26, 0.9], [0.30, 1.05], [1.5, 1.35], [1.55, 1.46], [1.35, 1.46], [0.3, 1.25], [0.16, 1.5], [0.16, 1.9], [0.62, 2.1], [0.64, 2.18], [0.0, 2.12]], 20)
	o.torna(_malzeme("su"), Vector3.ZERO, [[1.36, 1.42], [0.0, 1.42]], 20)
	_ekle(o.ag(), xf, "Havuz")
	_engel(xf, Vector3(0, 0.6, 0), Vector3(9.4, 1.2, 9.4))
	for i in 12:
		var a := TAU * i / 12.0
		if i % 3 == 0:
			city._lamba(xf * Transform3D(Basis(Vector3.UP, a), Vector3(sin(a + PI / 4.0) * 8.4, 0, cos(a + PI / 4.0) * 8.4)), true)
		elif i % 3 == 1:
			city._esya("bank", xf * Vector3(sin(a) * 7.4, 0, cos(a) * 7.4), xf.basis.get_euler().y + a, 90.0)
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		for q in [Vector2(10.5, 10.5), Vector2(12.6, 8.0)]:
			var t: Node3D = city.tree("cinar_b" if q.x < 11.0 else "servi", 0.95)
			t.position = xf * Vector3(q.x * s.x, 0.02, q.y * s.y)
			t.rotation.y = q.x + s.x
			city.batch.add_model(t, true, 170.0)


## Çınaraltı: koca bir çınar, altında kesme taş çeşme, tahta sıralar.
func _cesme(xf: Transform3D) -> void:
	var o := Orgu.new()
	var d := _malzeme("duvar")
	var m := _malzeme("sove")
	var c := Vector3(-2.6, 0, 1.8)
	o.kutu(m, c + Vector3(0, 0.08, -0.3), Vector3(3.6, 0.16, 2.6))
	o.kutu(d, c + Vector3(0, 1.5, 0.3), Vector3(2.8, 2.8, 0.9))
	o.kutu(m, c + Vector3(0, 2.95, 0.3), Vector3(3.2, 0.18, 1.3))
	o.kutu(_malzeme("kursun"), c + Vector3(0, 3.10, 0.3), Vector3(2.9, 0.14, 1.05))
	o.kutu(m, c + Vector3(0, 1.45, -0.17), Vector3(1.7, 2.3, 0.10))
	_yarim_daire(o, m, c + Vector3(0, 2.05, -0.235), 0.62, Basis.IDENTITY)
	o.kutu(_malzeme("altin"), c + Vector3(0, 1.10, -0.30), Vector3(0.05, 0.05, 0.22))
	o.kutu(m, c + Vector3(0, 0.45, -0.55), Vector3(1.6, 0.6, 0.12))
	for s in [-1.0, 1.0]:
		o.kutu(m, c + Vector3(s * 0.8, 0.45, -0.35), Vector3(0.12, 0.6, 0.5))
	o.kutu(_malzeme("su"), c + Vector3(0, 0.62, -0.35), Vector3(1.5, 0.02, 0.36))
	_ekle(o.ag(), xf, "Cesme")
	_engel(xf, c + Vector3(0, 1.5, 0.1), Vector3(3.0, 3.0, 1.6))
	var t: Node3D = city.tree("cinar_b", 1.55)
	t.position = xf * Vector3(2.4, 0, 0.4)
	city.batch.add_model(t, true, 200.0)
	_engel(xf, Vector3(2.4, 1.0, 0.4), Vector3(0.9, 2.0, 0.9))
	for i in 3:
		city._esya("masa", xf * Vector3([0.2, 4.0, 1.2][i], 0, [-2.4, -2.6, 3.6][i]), 0.4 * i, 80.0, Vector3(0.8, 0.8, 0.8))


## Tersane: kızakta bakıma alınmış tekneler, kereste yığınları ve gezer vinç.
func _tersane(xf: Transform3D, w: float) -> void:
	var o := Orgu.new()
	var ah := _malzeme("ahsap_acik")
	var de := _malzeme("demir")
	for i in 2:
		var c := Vector3(-w * 0.5 + 6.0 + i * 9.5, 0, 0.8)
		for q in [-2.0, 0.0, 2.0]:
			o.kutu(ah, c + Vector3(q, 0.25, 0), Vector3(0.3, 0.5, 2.6))
			for s in [-1.0, 1.0]:
				o.kutu(ah, c + Vector3(q, 0.75, s * 1.15), Vector3(0.14, 1.3, 0.14))
		var t: Node3D = city.decor._boat(Color(["#2F6E86", "#A8432F"][i]))
		t.position = xf * (c + Vector3(0, 1.05, 0))
		t.rotation.y = xf.basis.get_euler().y
		city.add_child(t)
		_engel(xf, c + Vector3(0, 1.0, 0), Vector3(6.0, 2.0, 2.6))
	# kereste yığını
	for y in 4:
		for i in 5 - y:
			o.kutu(ah, Vector3(w * 0.5 - 6.0, 0.15 + y * 0.26, -2.6 + i * 0.30 + y * 0.15), Vector3(4.6, 0.22, 0.26))
	_engel(xf, Vector3(w * 0.5 - 6.0, 0.6, -2.0), Vector3(4.8, 1.2, 1.8))
	# gezer vinç: iki ayak, kiriş, zincir
	for s in [-1.0, 1.0]:
		for q in [-1.0, 1.0]:
			o.kutu(_malzeme("tente_sari"), Vector3(w * 0.5 - 6.0 + s * 3.6, 3.0, 2.6 + q * 1.2), Vector3(0.22, 6.0, 0.22))
		o.kutu(_malzeme("tente_sari"), Vector3(w * 0.5 - 6.0 + s * 3.6, 0.35, 2.6), Vector3(0.26, 0.26, 3.0))
	o.kutu(_malzeme("tente_sari"), Vector3(w * 0.5 - 6.0, 6.1, 2.6), Vector3(8.4, 0.42, 0.42))
	o.kutu(de, Vector3(w * 0.5 - 5.0, 5.7, 2.6), Vector3(0.6, 0.5, 0.6))
	o.kutu(de, Vector3(w * 0.5 - 5.0, 4.4, 2.6), Vector3(0.05, 2.4, 0.05))
	_ekle(o.ag(), xf, "Tersane")
	for i in 3:
		city._esya("kasa_yigini", xf * Vector3(1.0 + i * 1.6, 0, 3.4), i * 0.7, 80.0)


## Plaj: denize inen kum, sıra sıra hasır şemsiye ve şezlong, cankurtaran kulesi.
func _plaj(xf: Transform3D, w: float) -> void:
	var o := Orgu.new()
	var kum := Gorsel.yapi("kum")
	var h := w * 0.5 + 30.0
	# yerin önü kuzeye (yerel -z) bakar; kum güneye doğru alçalır. Batı ucu burnun altına girer.
	var kes := [[-5.0, 0.0], [3.0, 0.02], [6.0, -0.12], [11.0, -0.62], [17.0, -1.25], [26.0, -2.3]]
	for i in kes.size() - 1:
		var a: Array = kes[i]
		var b: Array = kes[i + 1]
		for k in 8:
			var x0 := lerpf(-w * 0.5, h, k / 8.0)
			var x1 := lerpf(-w * 0.5, h, (k + 1) / 8.0)
			o.dortgen(kum, Vector3(x1, a[1], a[0]), Vector3(x0, a[1], a[0]), Vector3(x0, b[1], b[0]), Vector3(x1, b[1], b[0]))
	for i in int(w / 6.5):
		var x := -w * 0.5 + 6.0 + i * 6.5
		for r in 2:
			var c := Vector3(x + r * 2.6, 0, 0.4 + r * 4.4)
			city._esya("semsiye", xf * c, float(i), 110.0)
			for s in [-0.95, 0.95]:
				o.kutu(_malzeme("beyaz"), c + Vector3(s, 0.28, 0.3), Vector3(0.62, 0.08, 1.5))
				o.kutu(_malzeme("tente_mavi" if (i + r) % 2 == 0 else "tente_sari"), c + Vector3(s, 0.35, 0.3), Vector3(0.56, 0.07, 1.4))
				o.kutu(_malzeme("beyaz"), c + Vector3(s, 0.14, -0.2), Vector3(0.5, 0.2, 0.08))
				o.kutu(_malzeme("beyaz"), c + Vector3(s, 0.14, 0.8), Vector3(0.5, 0.2, 0.08))
	# cankurtaran kulesi
	var k := Vector3(2.0, 0, 3.4)
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		o.kutu(_malzeme("ahsap_acik"), k + Vector3(s.x * 0.8, 1.6, s.y * 0.8), Vector3(0.12, 3.2, 0.12))
	o.kutu(_malzeme("ahsap_acik"), k + Vector3(0, 1.7, 0), Vector3(1.9, 0.1, 1.9))
	o.kutu(_malzeme("tente_kirmizi"), k + Vector3(0, 3.25, 0), Vector3(2.2, 0.1, 2.2))
	for i in 6:
		o.kutu(_malzeme("ahsap_acik"), k + Vector3(0, 0.25 + i * 0.27, -0.95 - 0.04 * (6 - i)), Vector3(0.6, 0.05, 0.08))
	_ekle(o.ag(), xf, "Plaj")
	_engel(xf, k + Vector3(0, 1.5, 0), Vector3(1.8, 3.0, 1.8))


## Tepedeki eski kale: mazgallı surlar, burçlar, bayrak (yalnızca uzaktan görünür).
func kale(xf: Transform3D) -> void:
	var o := Orgu.new()
	var d := _malzeme("moloz")
	var n := 7
	var kose: Array[Vector3] = []
	for i in n:
		var a := TAU * i / n
		var r := 29.0 + 5.0 * sin(i * 2.3)
		kose.append(Vector3(cos(a) * r * 1.25, 0, sin(a) * r * 0.85))
	for i in n:
		var a := kose[i]
		var b := kose[(i + 1) % n]
		var u := a.distance_to(b)
		var yaw := atan2(-(b.z - a.z), b.x - a.x)
		var orta := (a + b) * 0.5
		o.kutu(d, orta + Vector3.UP * 1.5, Vector3(u, 13.0, 1.8), Vector2.ZERO, yaw)
		for k in int(u / 1.9):
			o.kutu(d, a.lerp(b, (k + 0.5) / int(u / 1.9)) + Vector3.UP * 8.5, Vector3(1.05, 1.1, 1.8), Vector2.ZERO, yaw)
		var h := 12.5 if i % 2 == 0 else 10.5
		o.torna(d, a, [[4.2, -5.0], [3.7, h], [4.1, h + 0.5], [4.1, h + 1.4], [3.4, h + 1.4], [3.4, h + 0.4], [0.0, h + 0.4]], 14, Vector2.ZERO, false)
		for k in 7:
			var t := TAU * k / 7.0
			o.kutu(d, a + Vector3(sin(t) * 3.75, h + 1.9, cos(t) * 3.75), Vector3(1.4, 1.1, 0.7), Vector2.ZERO, t)
	# iç kale
	o.kutu(d, Vector3(4, 8.0, -2), Vector3(13, 18.0, 11))
	for i in 8:
		for q in [Vector3(-2.5 + i * 1.85, 17.6, 3.1), Vector3(-2.5 + i * 1.85, 17.6, -7.1)]:
			o.kutu(d, q, Vector3(1.0, 1.3, 0.8))
	var mi := _ekle(o.ag(), xf, "Kale")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bayrak(xf * Vector3(4, 17.0, 0), 11.0)
