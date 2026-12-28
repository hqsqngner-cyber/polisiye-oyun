// Arabalar (tools/araba_uret.py): renk dokusunun saydamlığı "boya payı"dır, orada arabanın kendi rengi görünür.
// Özellik dokusu: R pürüz, G metal/yansıma, B ışık (far ve stoplar gece yanar).
#include "ortak.gdshaderinc"

uniform sampler2D renk_dokusu : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D ozellik : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform sampler2D normal_dokusu : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform vec3 boya : source_color = vec3(0.55, 0.57, 0.59);
// 0: düz boya, 1: metalik
uniform float metalik = 0.5;
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
// 1: farlar yanık (gece kendiliğinden, sürerken elle)
uniform float isiklar = 1.0;
// 1: frene basılıyor
uniform float fren = 0.0;

varying vec3 yer;
varying flat vec4 cila;  // rgb boya, a metalik

void vertex() {
	yer = VERTEX;
#ifdef TOPLU
	cila = INSTANCE_CUSTOM;
#else
	cila = vec4(boya, metalik);
#endif
}

void fragment() {
	vec4 d = texture(renk_dokusu, UV);
	vec3 o = texture(ozellik, UV).rgb;
	vec3 renk = mix(d.rgb, cila.rgb, d.a);
	float puruz = o.r;
	float metal = mix(o.g, cila.a * 0.45, d.a);
	// boyada çok ince ton oyunu: düz plastik gibi durmaz
	float toz = texture(gurultu, yer.xz * 0.35 + yer.y * 0.21).r;
	renk *= mix(1.0, 0.92 + toz * 0.16, d.a);
	puruz = mix(puruz, puruz + (toz - 0.5) * 0.10, d.a);
	islat(renk, puruz, islak * 0.45 * (1.0 - o.g));
	vec3 n = texture(normal_dokusu, UV).rgb;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 1.0;
	ALBEDO = renk;
	ROUGHNESS = clamp(puruz, 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = 0.55;
	// kenarda gökyüzü yansıması: cila etkisi
	float kenar = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	RIM = 0.25 * d.a + kenar * 0.0;
	RIM_TINT = 0.4;
	bool kirmizi = d.r > d.g * 2.2;
	float yan = max(gece * isiklar, kirmizi ? fren : 0.0);
	vec3 isik = kirmizi ? vec3(1.0, 0.06, 0.04) * (1.1 + 1.8 * fren) : vec3(1.0, 0.93, 0.78) * 3.2;
	EMISSION = isik * o.b * yan * (1.0 - d.a);
}
