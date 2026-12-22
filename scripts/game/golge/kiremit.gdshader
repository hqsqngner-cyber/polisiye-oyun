// Kiremit çatı: eğime göre sıralı oluklar; her kiremitin tonu biraz farklı. UV: metre (x yatay, y eğim boyunca).
shader_type spatial;
#include "ortak.gdshaderinc"

uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
uniform vec3 renk_a : source_color = vec3(0.58, 0.26, 0.15);
uniform vec3 renk_b : source_color = vec3(0.42, 0.17, 0.11);

varying vec3 dunya;

void vertex() {
	dunya = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV / vec2(0.34, 0.46);
	float sira = floor(p.y);
	vec2 h = vec2(floor(p.x), sira);
	vec2 f = fract(p);
	float uzak = clamp(length(fwidth(p)) * 1.2, 0.0, 1.0);
	float oluk = sin(f.x * PI);
	float golge = mix(mix(0.45, 1.05, oluk) * mix(0.62, 1.0, smoothstep(0.0, 0.22, f.y)), 0.80, uzak);
	float leke = texture(gurultu, dunya.xz / 9.0).r;
	vec3 renk = mix(renk_b, renk_a, mix(rastgele(h), 0.5, uzak)) * golge * mix(0.78, 1.15, leke);
	float puruz = 0.9;
	islat(renk, puruz, islak * 0.8);
	ALBEDO = renk;
	ROUGHNESS = puruz;
	SPECULAR = 0.25;
}
