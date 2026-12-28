// Kişilerin ve arabaların altındaki yumuşak temas gölgesi (dokusuz; tek dörtgen).
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled;

uniform float koyuluk = 0.55;
uniform float kose = 0.0;  // 0: elips, 1: köşeli (araba)

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float yuvarlak = length(p);
	float kutu = length(max(p - vec2(0.55), vec2(0.0))) / 0.45;
	float a = 1.0 - smoothstep(0.0, 1.0, mix(yuvarlak, kutu, kose));
	ALBEDO = vec3(1.0 - koyuluk * a * mix(a, 1.0, kose));
}
