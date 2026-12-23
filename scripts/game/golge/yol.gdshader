// Yollar ve kaldırımlar (tools/blender/sokak_uret.py): asfalt, kaldırım taşı, bordür, çim; aşınmış yol çizgileri,
// yağ lekeleri, rögar, bina dibinde gölge, yağmurda birikinti. Dokular dünya konumundan serilir, ek yeri görünmez.
// Köşe rengi: r dilim, g çizgi karosu + 1, b bordür, a yan yüz. INSTANCE_CUSTOM: x kaldırım dilimi, y karoda yapı var, z yol türü (0 asfalt, 1 parke taşı yol)
shader_type spatial;
#include "ortak.gdshaderinc"

uniform sampler2DArray renk_dizi : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_dizi : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D isaret : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
// dilimlerin metre karşılığı (tools/sehir_doku.py ZEMIN)
const float olcek[8] = {3.0, 7.0, 1.6, 1.6, 1.6, 3.0, 3.0, 3.0};

varying flat vec4 k;
varying flat vec3 ozel;
varying vec3 dunya;
varying vec2 yerel;
varying flat vec3 dn;

void vertex() {
	k = floor(COLOR * 255.0 + 0.5);
	ozel = INSTANCE_CUSTOM.xyz;
	dunya = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	yerel = VERTEX.xz;
}

void fragment() {
	vec4 g = texture(gurultu, dunya.xz / 37.0);
	vec4 g2 = texture(gurultu, dunya.xz / 9.0);
	int dilim = int(k.r);
	if (dilim == 3) dilim = int(ozel.x + 0.5);
	bool yol = dilim < 2;
	if (yol && ozel.z > 0.5) dilim = 4;
	vec2 uv = dunya.xz;
	bool yan = k.a > 100.0;
	if (yan) uv = vec2(dunya.x + dunya.z, dunya.y);
	vec3 c;
	vec3 nr;
	if (dilim == 0) {
		// iki asfalt dokusu büyük lekelerle karışır: tekrar görünmez
		float kar = smoothstep(0.56, 0.62, g.g);
		c = mix(texture(renk_dizi, vec3(uv / olcek[0], 0.0)).rgb, texture(renk_dizi, vec3(uv.yx / olcek[1], 1.0)).rgb, kar);
		nr = mix(texture(normal_dizi, vec3(uv / olcek[0], 0.0)).rgb, texture(normal_dizi, vec3(uv.yx / olcek[1], 1.0)).rgb, kar);
		c *= vec3(1.62, 1.58, 1.52);  // güneşte ağarmış, eskimiş asfalt
	} else {
		c = texture(renk_dizi, vec3(uv / olcek[dilim], float(dilim))).rgb;
		nr = texture(normal_dizi, vec3(uv / olcek[dilim], float(dilim))).rgb;
	}
	float puruz = nr.b;
	c *= mix(0.80, 1.16, g.r) * mix(0.90, 1.08, g2.r);
	float ao = 1.0;
	float ust = step(0.5, dn.y);
	if (k.b > 100.0) {
		// beton bordür taşı: 80 cm'lik parçalar, üst köşesi aşınmış
		float ek = abs(fract((dunya.x + dunya.z) / 0.8) - 0.5) * 0.8;
		c = vec3(0.40, 0.385, 0.36) * mix(0.72, 1.12, g2.r) * mix(0.86, 1.08, texture(gurultu, dunya.xz * 1.3 + dunya.y).g);
		c *= mix(1.0, 0.45, smoothstep(0.392, 0.399, ek));
		nr = vec3(0.5, 0.5, 0.85);
		puruz = 0.85;
		if (yan) c *= mix(0.55, 1.0, smoothstep(-0.15, -0.02, dunya.y));
	}
	if (yol && k.g > 0.5) {
		float i = k.g - 1.0;
		vec2 iu = (vec2(mod(i, 3.0), floor(i / 3.0)) + clamp(UV, 0.002, 0.998)) / vec2(3.0, 2.0);
		vec3 m = texture(isaret, iu).rgb;
		c *= 1.0 - 0.42 * m.g;
		puruz = mix(puruz, 0.55, m.g * 0.6);
		// bordür dibinde toz, yaprak ve kir birikir
		vec2 q = abs(yerel);
		float kn = i < 2.0 || i > 4.0 ? smoothstep(3.3, 4.5, q.x) : (i > 2.5 && i < 3.5 ? smoothstep(3.3, 4.5, -yerel.x) : 0.0);
		c = mix(c, c * vec3(0.72, 0.68, 0.62) + vec3(0.012, 0.010, 0.006), kn * (0.35 + 0.65 * g2.g));
		if (ozel.z < 0.5) {
			c = mix(c, vec3(0.70, 0.69, 0.65) * mix(0.8, 1.05, g2.r), m.r * 0.88);
			puruz = mix(puruz, 0.62, m.r);
		}
		// rögar ve ızgara: dökme demir
		float r = smoothstep(0.30, 0.50, m.b);
		c = mix(c, vec3(0.095, 0.088, 0.082) * (0.35 + 1.1 * smoothstep(0.55, 1.0, m.b)), r);
		puruz = mix(puruz, 0.50, r);
		nr.rg = mix(nr.rg, vec2(0.5), r);
	}
	if (ozel.y > 0.5 && ust > 0.5 && !yol) {
		// yapının önünde yumuşak gölge ve kir
		float u = -3.8 - yerel.y;
		ao = mix(0.50, 1.0, smoothstep(-0.1, 1.5, u));
		c *= mix(0.80, 1.0, smoothstep(0.0, 0.7, u + (g2.r - 0.5) * 0.5));
	}
	vec2 n = (nr.rg * 2.0 - 1.0) * vec2(1.0, -1.0);
	islat(c, puruz, islak * (dilim == 5 ? 0.4 : 1.0));
	float cukur = texture(gurultu, dunya.xz / 27.0).b;
	float su = (dilim == 5 || yan) ? 0.0 : smoothstep(0.52, 0.62, cukur + (yol ? 0.0 : -0.05)) * smoothstep(0.15, 0.7, islak) * ust;
	c = mix(c, c * 0.45, su);
	puruz = mix(puruz, 0.03, su);
	n *= 1.0 - 0.95 * su;
	if (yagmur > 0.0) {
		vec2 hp = dunya.xz * 1.6;
		vec2 hc = floor(hp);
		float faz = fract(TIME * 0.9 + rastgele(hc));
		vec2 f = fract(hp) - 0.5 - (vec2(rastgele(hc + 3.1), rastgele(hc + 7.7)) - 0.5) * 0.5;
		float r = length(f);
		float halka = sin((r - faz * 0.45) * 42.0) * smoothstep(0.07, 0.0, abs(r - faz * 0.45)) * (1.0 - faz);
		n += normalize(f + 1e-4) * halka * 0.35 * yagmur * ust * (0.35 + 0.65 * su);
	}
	ALBEDO = c;
	ROUGHNESS = puruz;
	SPECULAR = mix(0.35, 0.55, islak);
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
	if (ust > 0.5) {
		NORMAL = normalize((VIEW_MATRIX * vec4(n.x, 1.0, n.y, 0.0)).xyz);
	}
}
