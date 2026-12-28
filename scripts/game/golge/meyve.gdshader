// Kasalardaki meyve ve sebze yığınları: tümseğin üstü altıgen dizilmiş küreler gibi gölgelenir.
// Tek tek küre çizmeden (telefonda ucuz) dolu kasa görüntüsü verir.
shader_type spatial;
#include "ortak.gdshaderinc"

uniform vec3 renk : source_color = vec3(0.7, 0.2, 0.1);
uniform vec3 renk2 : source_color = vec3(0.8, 0.4, 0.1);  // bazı meyveler bu renge kayar
uniform float cap = 0.078;
uniform float puruz = 0.38;

varying vec3 yer;

void vertex() {
	yer = VERTEX;
}

void fragment() {
	// altıgen örgü: iki kaydırılmış ızgaradan yakın olan
	vec2 s = vec2(1.0, 1.7320508);
	vec2 p = yer.xz / cap;
	vec2 a1 = floor(p / s + 0.5) * s;
	vec2 a2 = (floor(p / s) + 0.5) * s;
	vec2 m = dot(p - a1, p - a1) < dot(p - a2, p - a2) ? a1 : a2;
	float r1 = rastgele(m + 3.1);
	float r2 = rastgele(m * 1.7 + 11.0);
	vec2 q = (p - m - (vec2(r1, r2) - 0.5) * 0.16) / (0.53 + 0.07 * r2);
	float d2 = dot(q, q);
	float ic = clamp(1.0 - d2, 0.0, 1.0);
	float yakin = 1.0 - smoothstep(9.0, 22.0, -VERTEX.z);  // uzakta küreler tek renge döner
	vec3 n = normalize(vec3(q.x, sqrt(ic) + 0.25, q.y));
	vec3 yuzey = normalize(NORMAL);
	vec3 n_kure = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	NORMAL = normalize(mix(yuzey, n_kure, 0.85 * yakin));
	vec3 c = mix(renk, renk2, smoothstep(0.55, 1.0, r1)) * mix(0.80, 1.15, r2);
	float bosluk = smoothstep(1.0, 0.55, d2);
	c *= mix(0.62, mix(0.20, 1.0, bosluk), yakin);
	// sapın dibi
	c = mix(c, vec3(0.05, 0.07, 0.02), (1.0 - smoothstep(0.010, 0.030, d2)) * step(0.35, r1) * yakin);
	ALBEDO = c;
	ROUGHNESS = puruz;
	SPECULAR = 0.5 * mix(0.3, 1.0, bosluk);
	AO = mix(0.8, bosluk, yakin);
}
