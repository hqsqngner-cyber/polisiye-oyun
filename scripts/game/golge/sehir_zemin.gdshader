// Şehrin yol ve kaldırım karoları: asfalt, beton karo ve şerit boyası dokuları, bina diplerinde ve bordür
// kenarında yumuşak gölge, yağmurda ıslaklık ve su birikintileri. Hangi yüzeyin ne olduğu KayKit atlasındaki
// renk karesinden anlaşılır; dokular dünya konumundan serilir, karolar arasında ek yeri görünmez.
shader_type spatial;
#include "ortak.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform sampler2D asfalt_doku : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D kaldirim_doku : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
uniform vec3 asfalt_renk : source_color = vec3(0.335, 0.335, 0.350);
uniform vec3 kaldirim_renk : source_color = vec3(0.690, 0.665, 0.615);
uniform vec3 bordur_renk : source_color = vec3(0.600, 0.590, 0.565);
// Karonun ortasındaki binanın yarı genişliği (m); 0: bina yok
uniform float bina_yari = 0.0;
// Düz yolda bordür kenarının karartılması (yerel x ekseninde)
uniform float duz_yol = 0.0;

varying vec3 dunya;
varying vec3 dunya_n;
varying vec3 yerel;
varying flat vec3 merkez;

void vertex() {
	dunya = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dunya_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	yerel = VERTEX;
	merkez = MODEL_MATRIX[3].xyz;
}

void fragment() {
	ivec2 kare = atlas_karesi(UV);
	float v = fract(UV.y * 4.0);
	bool gri = kare == ivec2(2, 0);
	bool boya = kare == ivec2(3, 1) || kare == ivec2(1, 0);
	vec4 g = texture(gurultu, dunya.xz / 41.0);
	vec3 renk;
	float puruz;
	vec2 n = vec2(0.0);
	float ust = step(0.7, dunya_n.y);
	if (gri && v < 0.73) {
		// kaldırım (üst) ya da bordür (yan)
		vec4 d = texture(kaldirim_doku, dunya.xz / 3.2);
		renk = mix(bordur_renk, ton_uygula(kaldirim_renk, d.r, 0.9), ust);
		renk *= mix(0.88, 1.10, g.r);
		n = ayrinti_normal(d) * 0.55 * ust;
		puruz = d.a;
		if (bina_yari > 0.0) {
			vec2 q = abs(dunya.xz - merkez.xz) - vec2(bina_yari);
			float uzak = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
			renk *= mix(0.50, 1.0, smoothstep(-0.2, 1.5, uzak));
		}
	} else {
		vec4 d = texture(asfalt_doku, dunya.xz / 5.0);
		renk = ton_uygula(asfalt_renk, d.r, 0.95) * mix(0.80, 1.18, g.r);
		n = ayrinti_normal(d) * 0.5;
		puruz = d.a;
		if (duz_yol > 0.5) {
			float x = abs(yerel.x) * 5.0;
			renk *= mix(1.0, 0.66, smoothstep(3.7, 4.55, x));
			// tekerlek izleri: hafif koyu iki şerit
			renk *= 1.0 - 0.10 * smoothstep(0.75, 0.0, abs(abs(x - 2.3) - 0.8));
		}
		if (boya) {
			// şerit boyası: yer yer aşınmış
			float asinma = smoothstep(0.30, 0.62, texture(gurultu, dunya.xz / 5.5).a * 0.7 + d.r * 0.6);
			vec3 b = kare.y == 1 ? vec3(0.80, 0.56, 0.16) : vec3(0.80, 0.79, 0.75);
			renk = mix(renk, b, 0.35 + 0.55 * asinma);
			puruz = 0.75;
		}
	}
	// ıslaklık ve birikintiler
	islat(renk, puruz, islak);
	float su = smoothstep(0.52, 0.62, texture(gurultu, dunya.xz / 27.0).b + (boya ? -0.04 : 0.0)) * ust * smoothstep(0.15, 0.7, islak);
	renk = mix(renk, renk * 0.45, su);
	puruz = mix(puruz, 0.04, su);
	n *= 1.0 - 0.95 * su;
	if (yagmur > 0.0) {
		// damla halkaları
		vec2 hp = dunya.xz * 1.6;
		vec2 hc = floor(hp);
		float faz = fract(TIME * 0.9 + rastgele(hc));
		vec2 f = fract(hp) - 0.5 - (vec2(rastgele(hc + 3.1), rastgele(hc + 7.7)) - 0.5) * 0.5;
		float r = length(f);
		float halka = sin((r - faz * 0.45) * 42.0) * smoothstep(0.07, 0.0, abs(r - faz * 0.45)) * (1.0 - faz);
		n += normalize(f + 1e-4) * halka * 0.35 * yagmur * ust * (0.35 + 0.65 * su);
	}
	ALBEDO = renk;
	ROUGHNESS = puruz;
	SPECULAR = mix(0.25, 0.55, islak);
	if (ust > 0.5) {
		NORMAL = normalize((VIEW_MATRIX * vec4(n.x, 1.0, n.y, 0.0)).xyz);
	}
}
