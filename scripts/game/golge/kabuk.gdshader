// Ağaç gövdesi: gürültüden kabuk çizgileri; palmiyede yatay halkalar.
shader_type spatial;
#include "ortak.gdshaderinc"

uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
uniform vec3 renk_koyu : source_color = vec3(0.14, 0.125, 0.105);
uniform vec3 renk_acik : source_color = vec3(0.40, 0.37, 0.315);
uniform float halka = 0.0;

void fragment() {
	// kameranın dibindeki gövde de yapraklar gibi noktalanarak silinir (bkz. agac.gdshader)
	if (fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) > smoothstep(2.6, 4.6, -VERTEX.z)) discard;
	float n = texture(gurultu, vec2(UV.x * 0.9, UV.y * 0.16)).r;
	float t = mix(smoothstep(0.30, 0.72, n), 0.35 + 0.65 * abs(sin(UV.y * 17.0 + n * 1.5)), halka);
	vec3 renk = mix(renk_koyu, renk_acik, t);
	float puruz = 0.95;
	islat(renk, puruz, islak * 0.6);
	ALBEDO = renk;
	ROUGHNESS = puruz;
	SPECULAR = 0.2;
}
