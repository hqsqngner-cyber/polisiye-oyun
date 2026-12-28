// Şehrin çevresindeki tepeler: kuru ot, toprak ve maki; dik yerde kaya. Doku yakında, büyük lekeler uzakta okunur.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "ortak.gdshaderinc"

uniform sampler2DArray renk_dizi : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_dizi : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;

varying vec3 dunya;
varying vec3 dn;

void vertex() {
	dunya = VERTEX;
	dn = NORMAL;
}

void fragment() {
	vec2 p = dunya.xz;
	vec4 g = texture(gurultu, p / 140.0);
	vec4 g2 = texture(gurultu, p / 31.0);
	vec4 g3 = texture(gurultu, p / 7.0);
	float maki = smoothstep(0.44, 0.56, g2.r * 0.6 + g.g * 0.4 + (g3.r - 0.5) * 0.18);
	float toprak = smoothstep(0.58, 0.68, g.b * 0.5 + g2.g * 0.5);
	vec3 ot = texture(renk_dizi, vec3(p / 3.0, 5.0)).rgb * vec3(1.02, 0.95, 0.70);
	vec3 tp = texture(renk_dizi, vec3(p / 3.0, 6.0)).rgb * 0.72;
	vec3 c = mix(ot, tp, toprak);
	c = mix(c, vec3(0.055, 0.075, 0.030) * (0.6 + 0.9 * g3.g), maki * 0.85);
	float dik = smoothstep(0.80, 0.66, normalize(dn).y);
	c = mix(c, vec3(0.30, 0.27, 0.23) * (0.55 + 0.8 * g3.r), dik * (1.0 - maki * 0.6));
	// su kenarında çakıl
	c = mix(vec3(0.36, 0.33, 0.28) * (0.7 + 0.5 * g3.r), c, smoothstep(-0.4, 0.9, dunya.y + (g2.r - 0.5) * 0.8 + step(abs(dunya.y), 0.001) * 2.0));
	vec3 nr = texture(normal_dizi, vec3(p / 3.0, 5.0)).rgb;
	float puruz = 0.95;
	islat(c, puruz, islak * 0.4);
	ALBEDO = c;
	ROUGHNESS = puruz;
	SPECULAR = 0.2;
	vec3 n = normalize(normalize(dn) + vec3(nr.r * 2.0 - 1.0, 0.0, -(nr.g * 2.0 - 1.0)) * 0.8);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
