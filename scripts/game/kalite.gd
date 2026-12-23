## Görüntü kalitesi: çözünürlük, gölge, kenar yumuşatma ve görüş menzili. "Otomatik" seçiliyken kare hızını izler;
## oyun yavaşlarsa bir basamak düşürür, uzun süre akıcıysa bir basamak yükseltir. Seçim user://ayarlar.cfg'de durur.
extends Node

const AYAR := "user://ayarlar.cfg"
## Basamaklar: [çözünürlük payı, gölge menzili (m, 0: kapalı), kenar yumuşatma, eşyaların görüş menzili çarpanı]
const BASAMAK := [
	[0.55, 0.0, Viewport.MSAA_DISABLED, 0.45],
	[0.65, 32.0, Viewport.MSAA_DISABLED, 0.6],
	[0.80, 48.0, Viewport.MSAA_2X, 0.8],
	[1.0, 65.0, Viewport.MSAA_2X, 1.0],
	[1.0, 80.0, Viewport.MSAA_4X, 1.0],
]
## Seçenekler: ad, basamak (-1: otomatik)
const SECENEK := [["Otomatik", -1], ["Düşük", 0], ["Orta", 2], ["Yüksek", 4]]
## Yakın yapı modeli en az bu mesafeye kadar çizilir (yapi_dizi.gd bölgesinin köşegeni sığsın)
const YAKIN_EN_AZ := 78.0

var game
var secim := 0
var basamak := 3
var _sure := 0.0
var _kare := 0
var _iyi := 0.0
var _artis := 0
var _bekle := 6.0
var _dev := 0


func setup(g) -> void:
	game = g
	var cfg := ConfigFile.new()
	if cfg.load(AYAR) == OK:
		secim = clampi(int(cfg.get_value("goruntu", "kalite", 0)), 0, SECENEK.size() - 1)
	var telefon := OS.has_feature("mobile") or OS.has_feature("web")
	uygula(SECENEK[secim][1] if secim > 0 else (2 if telefon else 4))


func ad() -> String:
	return SECENEK[secim][0]


func sonraki() -> void:
	secim = (secim + 1) % SECENEK.size()
	if secim > 0:
		uygula(SECENEK[secim][1])
	var cfg := ConfigFile.new()
	cfg.load(AYAR)
	cfg.set_value("goruntu", "kalite", secim)
	cfg.save(AYAR)


func uygula(b: int) -> void:
	basamak = clampi(b, 0, BASAMAK.size() - 1)
	var k: Array = BASAMAK[basamak]
	var v := get_viewport()
	v.scaling_3d_scale = k[0]
	v.msaa_3d = k[2]
	game.sun.shadow_enabled = k[1] > 0.0
	if k[1] > 0.0:
		game.sun.directional_shadow_max_distance = k[1]
	for n: GeometryInstance3D in game.city.find_children("*", "GeometryInstance3D", true, false):
		if n.visibility_range_end <= 0.0 and n.visibility_range_begin <= 0.0:
			continue
		if not n.has_meta("menzil"):
			n.set_meta("menzil", [n.visibility_range_begin, n.visibility_range_end])
		var m: Array = n.get_meta("menzil")
		var yapi: bool = String(n.name).begins_with("UzakYapilar") or String(n.name).begins_with("YakinYapi")
		var kat := maxf(k[3], YAKIN_EN_AZ / float(m[0] if m[0] > 0.0 else m[1])) if yapi else float(k[3])
		n.visibility_range_begin = m[0] * minf(kat, 1.0)
		n.visibility_range_end = m[1] * minf(kat, 1.0)
	_bekle = 4.0


func _process(delta: float) -> void:
	if secim != 0 or game == null or game.session == null:
		return
	if _bekle > 0.0:
		_bekle -= delta
		_sure = 0.0
		_kare = 0
		return
	# sekme arka plandayken gelen tek tük dev kare ölçüyü bozmasın; arka arkaya geliyorsa cihaz gerçekten yavaştır
	_dev = _dev + 1 if delta > 0.5 else 0
	if _dev > 0 and _dev < 4:
		return
	_sure += delta
	_kare += 1
	if _sure < 3.0:
		return
	var hiz := _kare / _sure
	_sure = 0.0
	_kare = 0
	# oyun saniyede en çok Engine.max_fps kare çizer: sınıra dayanmış bir hız "rahat" demektir
	if hiz < Engine.max_fps * 0.8 and basamak > 0:
		_iyi = 0.0
		_artis = 2 if _artis > 0 else 0  # yükseltince yavaşladıysa bir daha denenmez
		uygula(basamak - 1)
	elif hiz > Engine.max_fps * 0.96:
		_iyi += 3.0
		if _iyi >= 15.0 and basamak < BASAMAK.size() - 1 and _artis < 2:
			_iyi = 0.0
			_artis += 1
			uygula(basamak + 1)
	else:
		_iyi = 0.0
