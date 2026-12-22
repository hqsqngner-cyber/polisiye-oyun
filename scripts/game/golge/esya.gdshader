// KayKit eşyaları (sokak eşyası, araba, mobilya): atlas rengi, hafif yumuşatılmış doygunluk, ıslaklık.
shader_type spatial;
#include "ortak.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform float puruz_taban = 0.8;
uniform float yansima = 0.3;
uniform float doygunluk = 0.85;
uniform vec3 carpan : source_color = vec3(1.0);
// 1: dışarıda (ıslanır)
uniform float disarida = 1.0;
// 1: araba (gece far ve stop lambaları yanar)
uniform float araba = 0.0;

void fragment() {
	vec3 renk = texture(atlas, UV).rgb;
	ivec2 kare = atlas_karesi(UV);
	float puruz = puruz_taban;
	float sp = yansima;
	renk = mix(vec3(dot(renk, vec3(0.30, 0.55, 0.15))), renk, doygunluk) * carpan;
	if (araba > 0.5 && kare.y == 3 && kare.x < 2) {
		renk *= 0.35;  // cam
		puruz = 0.06;
		sp = 0.8;
	}
	islat(renk, puruz, islak * disarida * 0.7);
	ALBEDO = renk;
	ROUGHNESS = puruz;
	SPECULAR = sp;
}
