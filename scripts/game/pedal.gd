## Ekranda gaz ya da fren pedalı: kaymaz yüzeyli, alttan menteşeli bir pedal çizer. Basılıyken
## pedal kısalır ve aydınlanır (ayağın bastığı hissi). Dokunuşu main.gd işler; burası yalnızca çizer.
extends Control

var title := "GAZ"
var subtitle := ""
var color := Color(0.15, 0.6, 0.3)
var pressed := false:
	set(v):
		if v != pressed:
			pressed = v
			queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w := size.x
	var h := size.y
	# zemin gölgesi ve menteşe
	draw_rect(Rect2(w * 0.1, h - 18, w * 0.8, 14), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(w * 0.3, h - 26, w * 0.4, 12), Color(0.25, 0.25, 0.28, 0.9))
	# pedal yüzü: basılıyken kısalır (yere yatar) ve parlar
	var top := h * (0.22 if pressed else 0.0)
	var face := Rect2(0, top, w, h - 22 - top)
	var base := color.lightened(0.3) if pressed else color
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(base, 0.88)
	sb.set_corner_radius_all(20)
	sb.border_color = Color(1, 1, 1, 0.55 if pressed else 0.3)
	sb.set_border_width_all(3)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 0 if pressed else 6
	draw_style_box(sb, face)
	# kaymaz çizgiler
	var rows := 5
	for i in rows:
		var y := face.position.y + face.size.y * (0.18 + i * 0.13)
		draw_line(Vector2(w * 0.18, y), Vector2(w * 0.82, y), Color(0, 0, 0, 0.28), 5.0)
	# yazı
	var font := get_theme_default_font()
	var fs := 24
	var ts := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var ty := face.position.y + face.size.y * 0.5 + fs * 0.35
	draw_string(font, Vector2((w - ts.x) / 2.0, ty), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	if subtitle != "":
		var ss := font.get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		draw_string(font, Vector2((w - ss.x) / 2.0, ty + 22), subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.85))
