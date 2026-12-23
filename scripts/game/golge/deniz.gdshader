// Kıyıkent'in denizi: iki katman kayan dalgacık, kıyıda açık turkuaz ve köpük, açıkta koyu mavi, ufka doğru
// göğü yansıtan yüzey. Gece koyulaşır. Mobil için sade: dalgalar dokudan okunur.
shader_type spatial;
render_mode cull_back;
#include "ortak.gdshaderinc"

uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
uniform vec3 sig : source_color = vec3(0.24, 0.52, 0.53);
uniform vec3 derin : source_color = vec3(0.05, 0.20, 0.32);
uniform float kiyi_z = 160.0;  // rıhtımın dünya z konumu

uniform float plaj_x = 0.0;  // bu x'ten batıda kumsal var: su çizgisi daha ileride

varying vec3 dunya;

void vertex() {
	dunya = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (sin(dunya.x * 0.13 + TIME * 0.9) * 0.6 + sin(dunya.z * 0.19 - TIME * 1.2) * 0.4) * 0.10;
}

vec2 egim(vec2 p, float e) {
	float h = texture(gurultu, p).a;
	return vec2(texture(gurultu, p + vec2(e, 0.0)).a - h, texture(gurultu, p + vec2(0.0, e)).a - h);
}

void fragment() {
	vec2 p = dunya.xz;
	vec2 n = egim(p / 19.0 + vec2(TIME * 0.018, TIME * 0.011), 0.006) + egim(p / 47.0 - vec2(TIME * 0.007, TIME * 0.013), 0.006);
	float uzak = length(INV_VIEW_MATRIX[3].xyz - dunya);
	n *= mix(2.4, 0.5, smoothstep(20.0, 160.0, uzak));
	NORMAL = normalize((VIEW_MATRIX * vec4(-n.x, 1.0, -n.y, 0.0)).xyz);
	float kiyi = kiyi_z + 9.5 * smoothstep(plaj_x + 6.0, plaj_x - 2.0, dunya.x);
	float acik = clamp((dunya.z - kiyi) / 55.0, 0.0, 1.0);
	vec3 renk = mix(sig, derin, sqrt(acik));
	renk *= mix(0.85, 1.15, texture(gurultu, p / 61.0 + TIME * 0.004).r);
	// kıyı köpüğü ve seyrek dalga tepeleri
	float k = texture(gurultu, p / 6.0 + vec2(TIME * 0.03, -TIME * 0.02)).a * 0.6 + texture(gurultu, p / 2.3 - vec2(TIME * 0.02, TIME * 0.03)).a * 0.4;
	float kopuk = smoothstep(2.4 + sin(TIME * 0.8 + p.x * 0.25) * 0.5, 0.2, dunya.z - kiyi - 0.5) * smoothstep(0.50, 0.70, k);
	kopuk = max(kopuk, smoothstep(0.74, 0.86, k) * 0.18 * smoothstep(90.0, 25.0, uzak));
	renk = mix(renk * mix(1.0, 0.35, gece), vec3(0.85) * mix(1.0, 0.25, gece), kopuk);
	ALBEDO = renk;
	ROUGHNESS = mix(0.10, 0.7, kopuk);
	SPECULAR = 0.6;
}
