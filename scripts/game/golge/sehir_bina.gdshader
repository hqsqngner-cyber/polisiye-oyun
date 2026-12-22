// Şehir binaları: KayKit atlasındaki çok doygun duvar renkleri yerine sahil kasabası paleti (tuğla ve sıva),
// duvar dokusu, dipte kir ve gölge, gündüz göğü yansıtan ve gece yanan pencereler.
// Her binanın rengi dünya konumundan seçilir. UV2.x: pencerenin rastgele sayısı, UV2.y: 1 = vitrin (city.gd yazar).
shader_type spatial;
#include "ortak.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform sampler2D tugla_doku : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D siva_doku : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
// Özel yerlerin (fırın, büro...) kendi renkleri: a = 1 ise kullanılır; tugla_ozel: 0 sıva, 1 tuğla
uniform vec4 renk_ozel : source_color = vec4(0.0);
uniform float tugla_ozel = 0.0;

varying vec3 dunya;
varying vec3 dunya_n;
varying flat float tohum;

void vertex() {
	dunya = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dunya_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	tohum = rastgele(floor(MODEL_MATRIX[3].xz + 0.5));
}

// Cephe renkleri; ilk üçü tuğla
vec3 cephe(int i) {
	if (i == 0) return vec3(0.360, 0.150, 0.100);
	if (i == 1) return vec3(0.255, 0.110, 0.085);
	if (i == 2) return vec3(0.440, 0.285, 0.170);
	if (i == 3) return vec3(0.690, 0.580, 0.410);
	if (i == 4) return vec3(0.590, 0.370, 0.285);
	if (i == 5) return vec3(0.340, 0.400, 0.300);
	if (i == 6) return vec3(0.310, 0.400, 0.450);
	if (i == 7) return vec3(0.600, 0.420, 0.210);
	return vec3(0.730, 0.680, 0.580);
}

void fragment() {
	ivec2 kare = atlas_karesi(UV);
	vec3 renk = texture(atlas, UV).rgb;
	float puruz = 0.85;
	vec3 nd = dunya_n;
	bool yan = abs(dunya_n.y) < 0.5;
	bool cam = kare.y == 3 && kare.x < 2;
	bool gri = kare.y == 0 && kare.x >= 1 && kare.x <= 3;
	bool duvar = !cam && yan && (kare == ivec2(2, 1) || kare == ivec2(3, 2) || kare == ivec2(7, 2) || kare == ivec2(5, 0)
			|| kare == ivec2(6, 0) || kare == ivec2(0, 1) || kare == ivec2(5, 1) || kare == ivec2(2, 2) || kare == ivec2(5, 2)
			|| kare == ivec2(7, 1) || kare == ivec2(4, 1));
	vec2 duvar_uv = abs(dunya_n.x) > 0.5 ? vec2(dunya.z, -dunya.y) : vec2(dunya.x, -dunya.y);
	vec4 g = texture(gurultu, duvar_uv / 17.0 + tohum);
	SPECULAR = 0.3;
	if (cam) {
		// pencere: gündüz göğü yansıtan koyu cam, gece bir kısmı yanan ışık
		float parlak = dot(renk, vec3(0.333));
		float yan_hash = fract(UV2.x * 7.31 + tohum * 5.17);
		float esik = mix(0.0, UV2.y > 0.5 ? 0.92 : 0.52, smoothstep(0.05, 0.55, gece));
		float yanik = step(yan_hash, esik);
		vec3 isik = mix(vec3(1.0, 0.56, 0.22), vec3(1.0, 0.76, 0.46), fract(yan_hash * 13.7));
		if (fract(yan_hash * 41.3) > 0.88) isik = vec3(0.45, 0.66, 1.0);  // televizyon ışığı
		float perde = 0.55 + 0.75 * smoothstep(0.0, 0.25, UV.y - 0.75);
		renk = mix(vec3(0.055, 0.080, 0.105), vec3(0.24, 0.31, 0.37), smoothstep(0.05, 0.25, parlak));
		EMISSION = isik * yanik * perde * mix(0.0, 1.35, smoothstep(0.0, 0.5, gece));
		puruz = 0.10;
		SPECULAR = 0.7;
	} else if (duvar) {
		float ton = 1.12 - 0.34 * fract(UV.y * 4.0);
		int i = int(floor(fract(tohum * 9.13 + float(kare.x) * 0.37 + float(kare.y) * 0.61) * 8.99));
		vec3 c = cephe(i);
		float tugla = i < 3 ? 1.0 : 0.0;
		if (renk_ozel.a > 0.5) {
			c = renk_ozel.rgb;
			tugla = tugla_ozel;
			if (kare == ivec2(3, 2) || kare == ivec2(0, 1)) c *= 0.55;  // giriş katı daha koyu
		}
		vec4 t = texture(tugla_doku, duvar_uv / 2.6);
		vec4 s = texture(siva_doku, duvar_uv / 4.5);
		vec4 d = mix(s, t, tugla);
		renk = ton_uygula(c, d.r, mix(0.8, 1.0, tugla)) * ton * mix(0.86, 1.10, g.r);
		puruz = d.a;
		vec2 n = ayrinti_normal(d) * 0.6;
		vec3 teget = abs(dunya_n.x) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		nd = normalize(dunya_n + teget * n.x + vec3(0.0, 1.0, 0.0) * n.y);
	} else if (gri && dunya_n.y > 0.7) {
		// çatı ve çıkıntı üstleri: çakıllı, lekeli
		float r = texture(gurultu, dunya.xz / 7.0).a;
		renk = mix(vec3(0.34, 0.32, 0.29), vec3(0.50, 0.47, 0.43), r) * mix(0.8, 1.1, texture(gurultu, dunya.xz / 29.0).r);
	} else if (gri) {
		// söve, korniş, taş kenarlar: sıcak kırık beyaz
		float l = dot(renk, vec3(0.333));
		renk = vec3(1.0, 0.955, 0.87) * mix(0.30, 0.80, smoothstep(0.10, 0.85, l)) * mix(0.90, 1.05, g.a);
	} else {
		// tente, kapı, saksı: atlasın rengi, biraz yumuşatılmış
		renk = mix(vec3(dot(renk, vec3(0.30, 0.55, 0.15))), renk, 0.82);
	}
	if (yan && !cam) {
		// binanın dibi: yumuşak gölge ve sıçramış kir
		float dip = smoothstep(0.0, 1.7, dunya.y + (g.b - 0.5) * 0.9);
		renk *= mix(0.55, 1.0, dip);
	}
	if (!cam) islat(renk, puruz, islak * (yan ? 0.45 : 1.0));
	ALBEDO = renk;
	ROUGHNESS = puruz;
	NORMAL = normalize((VIEW_MATRIX * vec4(nd, 0.0)).xyz);
}
