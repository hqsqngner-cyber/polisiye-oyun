// Parkların çimi: fırça izli çim dokusu, büyük açık/koyu lekeler, kenarda toprak.
shader_type spatial;
#include "ortak.gdshaderinc"

uniform sampler2D cim_doku : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
varying vec3 dunya;

void vertex() {
	dunya = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 d = texture(cim_doku, dunya.xz / 3.0);
	vec4 g = texture(gurultu, dunya.xz / 33.0);
	vec3 renk = mix(vec3(0.105, 0.175, 0.050), vec3(0.260, 0.310, 0.090), smoothstep(0.2, 0.8, g.r));
	renk = mix(renk, vec3(0.250, 0.180, 0.105), smoothstep(0.74, 0.90, texture(gurultu, dunya.xz / 13.0).g) * 0.7);
	renk = ton_uygula(renk, d.r, 1.0);
	float puruz = 0.95;
	islat(renk, puruz, islak * 0.6);
	vec2 n = ayrinti_normal(d) * 0.6;
	ALBEDO = renk;
	ROUGHNESS = puruz;
	SPECULAR = 0.15;
	NORMAL = normalize((VIEW_MATRIX * vec4(n.x, 1.0, n.y, 0.0)).xyz);
}
