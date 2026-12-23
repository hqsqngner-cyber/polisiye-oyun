// Yapıların opak yüzeyi: doku dizisinden seçilen gerçek malzemeler, yapı başına boya rengi, pişmiş gök ışığı,
// yağmur izleri ve dip kiri. Köşe rengi: r doku dilimi (200 = tabela), g ton, b dükkân no.
#include "yapi_ortak.gdshaderinc"

uniform sampler2DArray renk_dizi : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_dizi : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tabela_doku : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
#ifndef UZAK
uniform sampler2D ao_doku : filter_linear_mipmap, repeat_disable;
#endif
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
uniform vec3 ana_renk[24] : source_color;
uniform vec3 ikinci_renk[12] : source_color;
uniform vec3 tente_renk[8] : source_color;
uniform vec3 kapi_renk[8] : source_color;
uniform vec3 sabit_renk[16] : source_color;

varying flat float dilim;
varying flat float boyali;
varying vec3 ton;
varying vec3 dunya;
varying vec2 tabela_uv;

void vertex() {
	vec4 k = floor(COLOR * 255.0 + 0.5);
	vec4 ozel = yapi_bilgisi(INSTANCE_CUSTOM, UV2);
	float tohum = ozel.z;
	dilim = k.r;
	int t = int(k.g);
	ton = vec3(1.0);
	boyali = 0.0;
	if (t == 1) { ton = ana_renk[int(ozel.x + 0.5) % 24]; boyali = 1.0; }
	else if (t == 2) { ton = ikinci_renk[int(ozel.y + 0.5) % 12]; boyali = 1.0; }
	else if (t == 3) ton = tente_renk[int(karma(tohum, k.b + 3.0) * 7.99)];
	else if (t == 4) ton = karma(tohum, 2.0) < 0.68 ? sabit_renk[0] : (karma(tohum, 2.0) < 0.86 ? sabit_renk[9] : sabit_renk[3]);
	else if (t == 5) ton = kapi_renk[int(karma(tohum, 5.0) * 7.99)];
	else if (t >= 8) ton = sabit_renk[(t - 8) % 16];
	if (dilim > 199.0) {
		float s = k.b > 249.0 ? 64.0 + floor(karma(tohum, 9.0) * 7.99) : dukkan_no(tohum, k.b);
		if (ozel.w > 0.5 && (apartman_adi(ozel.w) ? k.b > 249.0 : k.b < 1.5)) s = ozel.w - 1.0;
		tabela_uv = (vec2(mod(s, 4.0), floor(s / 4.0)) + clamp(UV, 0.004, 0.996)) / vec2(4.0, 24.0);
	}
	dunya = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
#ifdef UZAK
	float ao = mix(0.60, 0.97, smoothstep(0.0, 8.0, dunya.y));
#else
	float ao = texture(ao_doku, UV2).r;
#endif
	if (dilim > 199.0) {
		vec3 c = texture(tabela_doku, tabela_uv).rgb;
		ALBEDO = c;
		ROUGHNESS = 0.38;
		AO = max(ao, 0.45);
		EMISSION = c * 0.55 * smoothstep(0.1, 0.6, gece);
	} else {
		vec3 c = texture(renk_dizi, vec3(UV, dilim)).rgb;
		vec3 nr = texture(normal_dizi, vec3(UV, dilim)).rgb;
		float puruz = nr.b;
		c *= ton;
		// yağmur izi ve toz: düşeyde uzun lekeler; pencere altı ve köşelerde (az gök gören yerde) daha koyu
		vec2 yatay = vec2(dunya.x + dunya.z, dunya.y);
		float iz = texture(gurultu, vec2(yatay.x * 0.31, yatay.y * 0.028)).r;
		float buyuk = texture(gurultu, yatay * 0.043).g;
		float kir = clamp((iz - 0.42) * 2.2, 0.0, 1.0) * (0.35 + 0.65 * (1.0 - ao)) + (1.0 - smoothstep(0.0, 1.1, dunya.y + (buyuk - 0.5))) * 0.45;
		c *= mix(vec3(1.0), vec3(0.60, 0.56, 0.50), clamp(kir, 0.0, 1.0) * (0.35 + 0.55 * boyali));
		c *= mix(0.93, 1.06, buyuk);
		islat(c, puruz, islak * 0.4);
		ALBEDO = c;
		ROUGHNESS = puruz;
		NORMAL_MAP = vec3(nr.rg, 1.0);
		AO = ao;
		AO_LIGHT_AFFECT = 0.25;
	}
	SPECULAR = 0.4;
}
