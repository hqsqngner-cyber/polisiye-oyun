// Oda zemini: parke, fayans ya da beton; duvar diplerinde yumuşak gölge.
shader_type spatial;
#include "ortak.gdshaderinc"

uniform sampler2D doku : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
uniform vec3 renk_a : source_color = vec3(0.5);
uniform vec3 renk_b : source_color = vec3(0.5);  // dama deseni için ikinci renk
uniform float dama = 0.0;                        // dama karesi (m); 0: yok
uniform float olcek = 2.0;
uniform float parlaklik = 1.0;                   // pürüzlülük çarpanı
uniform vec2 yari = vec2(4.0);                   // oda yarı ölçüsü (m)

varying vec3 yerel;

void vertex() {
	yerel = VERTEX;
}

void fragment() {
	vec4 d = texture(doku, yerel.xz / olcek);
	vec3 c = renk_a;
	if (dama > 0.0) {
		vec2 k = floor(yerel.xz / dama);
		c = mix(renk_a, renk_b, mod(k.x + k.y, 2.0));
	}
	vec3 renk = ton_uygula(c, d.r, 1.0) * mix(0.84, 1.10, texture(gurultu, yerel.xz / 11.0).r);
	vec2 q = yari - abs(yerel.xz);
	float kenar = min(q.x, q.y);
	renk *= mix(0.45, 1.0, smoothstep(0.0, 1.1, kenar));
	vec2 n = ayrinti_normal(d) * 0.45;
	ALBEDO = renk;
	ROUGHNESS = clamp(d.a * parlaklik + 0.12 * texture(gurultu, yerel.xz / 5.0).a, 0.05, 1.0);
	SPECULAR = 0.4;
	NORMAL = normalize((VIEW_MATRIX * vec4(n.x, 1.0, n.y, 0.0)).xyz);
}
