// Işığın yere ya da havaya düşen parıltısı (sokak lambası, far, vitrin, hale): toplamalı, tek dörtgen.
// hep = 0 ise yalnızca gece, gunduz = 1 ise yalnızca gündüz görünür.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
#include "ortak.gdshaderinc"

uniform vec3 renk : source_color = vec3(1.0, 0.72, 0.38);
uniform float guc = 0.35;
uniform float us = 2.0;
uniform float hep = 0.0;
uniform float tabela = 0.0;   // 1: kameraya dönük hale
uniform float gunduz = 0.0;
uniform float koni = 0.0;     // 1: far/ışık hüzmesi (v ekseninde uzar)
uniform float pencere = 0.0;  // 1: yere düşen pencere ışığı (çerçeve gölgeli), 2: pencereden inen hüzme

void vertex() {
	if (tabela > 0.5) {
		float s = length(MODEL_MATRIX[0].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a;
	if (pencere > 1.5) {
		a = smoothstep(1.0, 0.55, abs(p.x)) * smoothstep(1.0, 0.1, UV.y) * 0.8;
	} else if (pencere > 0.5) {
		vec2 q = abs(p);
		a = smoothstep(1.0, 0.72, q.x) * smoothstep(1.0, 0.72, q.y);
		a *= mix(0.35, 1.0, smoothstep(0.03, 0.10, q.x)) * mix(0.35, 1.0, smoothstep(0.02, 0.08, abs(p.y + 0.1)));
	} else if (koni > 0.5) {
		float ilerle = UV.y;
		float gen = mix(0.18, 1.0, ilerle);
		a = smoothstep(1.0, 0.0, abs(p.x) / gen) * smoothstep(1.0, 0.15, ilerle) * smoothstep(0.0, 0.06, ilerle);
	} else {
		a = pow(max(1.0 - length(p), 0.0), us);
	}
	ALBEDO = renk * guc * a * max(hep, mix(smoothstep(0.08, 0.6, gece), 1.0 - smoothstep(0.1, 0.7, gece), gunduz)) * (1.0 + 0.35 * islak);
}
