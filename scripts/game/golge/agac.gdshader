// Ağaçların yaprak kartları (tools/agac_uret.py). Doku: R ton, G yaprağın sayısı, B tür (0 yaprak, 0.5 begonvil çiçeği, 1 turunç), A biçim. Köşe rengi: R iç gölge, G kart tonu, B salınım.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
#include "ortak.gdshaderinc"

uniform sampler2D yaprak : filter_linear_mipmap, repeat_disable;
uniform vec3 koyu : source_color = vec3(0.10, 0.17, 0.07);
uniform vec3 acik : source_color = vec3(0.42, 0.50, 0.20);
uniform vec3 kuru : source_color = vec3(0.62, 0.42, 0.14);  // sararan yapraklar
uniform float kuru_pay = 0.25;
uniform float salinim = 0.10;

varying flat float tohum;
varying vec3 kose;

void vertex() {
	vec3 d = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 kok = MODEL_MATRIX[3].xyz;
	tohum = rastgele(floor(kok.xz * 3.0));
	kose = COLOR.rgb;
	float faz = TIME * 1.2 + kok.x * 0.35 + kok.z * 0.27;
	// bütün tacın yavaş salınımı ve tek tek kartların titremesi
	vec2 it = vec2(sin(faz) + 0.35 * sin(faz * 2.7 + d.y * 1.3), 0.7 * cos(faz * 0.83));
	vec3 titre = vec3(sin(TIME * 3.1 + COLOR.g * 40.0 + d.x), cos(TIME * 2.7 + COLOR.g * 60.0), sin(TIME * 2.9 + COLOR.g * 80.0 + d.z)) * 0.022;
	vec3 kay = (vec3(it.x, 0.0, it.y) * salinim + titre) * COLOR.b * (1.0 + 1.2 * yagmur);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * kay;
}

void fragment() {
	vec4 y = texture(yaprak, UV);
	// uzaklaştıkça küçülen mip'ler tacı seyreltmesin
	float a = y.a * (1.0 + 0.6 * clamp(length(dFdx(UV * vec2(2048.0, 1024.0))) - 1.0, 0.0, 3.0) * 0.3);
	// kameranın dibindeki yapraklar noktalanarak silinir: ağaç görüşü kapatmaz
	float yakin = smoothstep(3.2, 5.6, -VERTEX.z);
	float nokta = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (nokta > yakin) discard;
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.38;
	float ton = clamp((y.r - 0.30) * 1.55, 0.0, 1.0);
	vec3 renk = mix(koyu, acik, clamp(ton * 0.75 + kose.g * 0.30, 0.0, 1.0));
	float kp = smoothstep(1.0 - kuru_pay, 1.0 - kuru_pay * 0.4, fract(y.g + kose.g * 0.35 + tohum));
	renk = mix(renk, kuru * (0.45 + 0.65 * ton), kp * 0.65);
	renk = mix(renk, vec3(0.62, 0.045, 0.24) * (0.35 + 0.95 * ton), smoothstep(0.2, 0.4, y.b) * (1.0 - smoothstep(0.6, 0.8, y.b)));
	renk = mix(renk, vec3(0.80, 0.24, 0.02) * (0.40 + 0.8 * ton), smoothstep(0.7, 0.9, y.b));
	renk *= mix(0.30, 1.12, kose.r * kose.r);
	renk *= mix(vec3(0.86, 0.93, 0.88), vec3(1.12, 1.04, 0.92), tohum);
	float puruz = 0.75;
	islat(renk, puruz, islak * 0.35);
	ALBEDO = renk;
	ROUGHNESS = puruz;
	SPECULAR = 0.25;
	// arkadan gelen ışık yaprağı aydınlatır
	BACKLIGHT = renk * vec3(0.75, 0.85, 0.35) * kose.r;
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
}
