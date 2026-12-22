// Oda duvarları (KayKit restoran duvar parçaları): yeşil lambri ve krem üst bölüm her odanın kendi rengine ve
// malzemesine çevrilir. Pencereler gündüz aydınlık, gece lacivert ve sokak lambası turuncusudur.
shader_type spatial;
#include "ortak.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform sampler2D alt_doku : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ust_doku : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
uniform vec3 alt_renk : source_color = vec3(0.4, 0.3, 0.2);
uniform vec3 ust_renk : source_color = vec3(0.8, 0.75, 0.65);
uniform vec3 cerceve_renk : source_color = vec3(0.85, 0.82, 0.76);
uniform float alt_olcek = 2.0;
uniform float ust_olcek = 3.0;
uniform float alt_dondur = 0.0;  // 1: dokuyu dik çevir (dikey tahta)
uniform vec3 gun_isigi : source_color = vec3(1.0, 0.93, 0.80);

varying vec3 dunya;
varying vec3 dunya_n;

void vertex() {
	dunya = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dunya_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	ivec2 kare = atlas_karesi(UV);
	vec3 renk = texture(atlas, UV).rgb;
	float puruz = 0.85;
	vec3 nd = dunya_n;
	bool yan = abs(dunya_n.y) < 0.5;
	bool cam = kare.y == 3 && kare.x < 2;
	bool alt = kare == ivec2(2, 1);
	bool ust = kare == ivec2(4, 1);
	vec2 uv = abs(dunya_n.x) > 0.5 ? vec2(dunya.z, -dunya.y) : vec2(dunya.x, -dunya.y);
	SPECULAR = 0.3;
	if (cam) {
		float parlak = smoothstep(0.35, 0.95, dot(renk, vec3(0.333)));
		vec3 gunduz = gun_isigi * mix(0.75, 1.25, parlak);
		vec3 geceleyin = mix(vec3(0.020, 0.035, 0.075), vec3(0.16, 0.085, 0.03), smoothstep(2.0, 0.9, dunya.y));
		renk = vec3(0.04);
		EMISSION = mix(gunduz, geceleyin, smoothstep(0.1, 0.7, gece));
		puruz = 0.08;
	} else if ((alt || ust) && yan) {
		vec4 d = alt ? texture(alt_doku, (alt_dondur > 0.5 ? uv.yx : uv) / alt_olcek) : texture(ust_doku, uv / ust_olcek);
		vec2 n = ayrinti_normal(d) * 0.55;
		if (alt && alt_dondur > 0.5) n = n.yx;
		renk = ton_uygula(alt ? alt_renk : ust_renk, d.r, 0.9);
		renk *= mix(0.90, 1.06, texture(gurultu, uv / 9.0).r);
		puruz = d.a;
		vec3 teget = abs(dunya_n.x) > 0.5 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		nd = normalize(dunya_n + teget * n.x + vec3(0.0, 1.0, 0.0) * n.y);
		// süpürgelik ve lambri çıtası
		if (dunya.y < 0.16) { renk = cerceve_renk * 0.55; nd = dunya_n; }
	} else if (alt || ust) {
		renk = dunya.y > 2.8 ? vec3(0.030, 0.032, 0.040) : cerceve_renk * 0.8;
	} else {
		renk = cerceve_renk * mix(0.7, 1.1, dot(renk, vec3(0.333)));
	}
	if (!cam && yan) {
		renk *= mix(0.62, 1.0, smoothstep(0.0, 0.9, dunya.y)) * mix(1.0, 0.72, smoothstep(2.3, 3.0, dunya.y));
	}
	ALBEDO = renk;
	ROUGHNESS = puruz;
	NORMAL = normalize((VIEW_MATRIX * vec4(nd, 0.0)).xyz);
}
