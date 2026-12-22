// Ağaç yaprakları, çalılar ve ot kümeleri: rüzgârda salınım, dipten tepeye açılan renk, küreye yakın normal.
shader_type spatial;
render_mode cull_disabled;
#include "ortak.gdshaderinc"

uniform vec3 alt_renk : source_color = vec3(0.16, 0.27, 0.12);
uniform vec3 ust_renk : source_color = vec3(0.47, 0.60, 0.25);
uniform float boy = 4.0;        // modelin dünya boyu (m)
uniform float salinim = 0.10;   // tepedeki salınım (m)
uniform float yumusat = 0.65;   // normali küreye yaklaştırma

varying float yukseklik;
varying flat float tohum;

void vertex() {
	vec3 d = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 kok = MODEL_MATRIX[3].xyz;
	tohum = rastgele(floor(kok.xz * 3.0));
	float y = max(d.y - kok.y, 0.0);
	yukseklik = clamp(y / boy, 0.0, 1.2);
	float faz = TIME * 1.3 + kok.x * 0.35 + kok.z * 0.27;
	vec2 it = vec2(sin(faz) + 0.4 * sin(faz * 2.3 + d.y), cos(faz * 0.8) * 0.6);
	vec2 kay = it * salinim * yukseklik * yukseklik * (1.0 + yagmur);
	vec3 dn = normalize(mix((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz, normalize(d - kok - vec3(0.0, boy * 0.55, 0.0)), yumusat));
	mat3 ters = inverse(mat3(MODEL_MATRIX));
	VERTEX += ters * vec3(kay.x, 0.0, kay.y);
	NORMAL = normalize(transpose(mat3(MODEL_MATRIX)) * dn);
}

void fragment() {
	vec3 renk = mix(alt_renk, ust_renk, smoothstep(0.25, 1.0, yukseklik));
	renk *= mix(vec3(0.88, 0.92, 0.85), vec3(1.14, 1.05, 0.95), tohum);
	float puruz = 0.85;
	islat(renk, puruz, islak * 0.5);
	ALBEDO = renk;
	ROUGHNESS = puruz;
	SPECULAR = 0.2;
}
