## Ekranda direksiyon simidi: parmakla tutulup çevrilir. Açıyı main.gd hesaplar (angle, radyan;
## artı = saat yönü = sağa); bırakınca kendiliğinden ortaya döner. Burası yalnızca çizer.
extends Control

## En çok bu kadar döner (her iki yana).
const MAX_ANGLE := deg_to_rad(120.0)

var angle := 0.0:
	set(v):
		if not is_equal_approx(v, angle):
			angle = v
			queue_redraw()
var held := false:
	set(v):
		if v != held:
			held = v
			queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func center() -> Vector2:
	return global_position + size / 2.0


func radius() -> float:
	return minf(size.x, size.y) / 2.0


func _draw() -> void:
	var c := size / 2.0
	var r := radius()
	var rim := Color(0.13, 0.13, 0.15, 0.92) if not held else Color(0.2, 0.2, 0.24, 0.95)
	# gölge ve simit
	draw_circle(c + Vector2(0, 5), r, Color(0, 0, 0, 0.3))
	draw_arc(c, r - 13, 0, TAU, 64, rim, 24.0, true)
	draw_arc(c, r - 13, 0, TAU, 64, Color(1, 1, 1, 0.12), 3.0, true)
	# kollar ve göbek (dönen kısım)
	var rot := Transform2D(angle, c)
	var spoke := Color(0.22, 0.22, 0.25, 0.95)
	for a in [PI / 2.0, PI + 0.35, -0.35]:
		var d := Vector2(cos(a), sin(a))
		draw_line(rot * (d * r * 0.2), rot * (d * (r - 22)), spoke, 16.0, true)
	draw_circle(c, r * 0.24, Color(0.18, 0.18, 0.21, 0.97))
	draw_arc(c, r * 0.24, 0, TAU, 32, Color(1, 1, 1, 0.2), 2.0, true)
	# üst işaret (direksiyonun ne kadar döndüğü görünsün)
	var mark := rot * Vector2(0, -(r - 13))
	draw_circle(mark, 9.0, Color(0.95, 0.75, 0.3))
	# yazı
	var font := get_theme_default_font()
	var t := "DİREKSİYON"
	var ts := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	draw_string(font, c + Vector2(-ts.x / 2.0, r * 0.24 + 18), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.7))
