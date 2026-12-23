// Cam: odanın yansıması ve hafif kendi rengi.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

#include "res://scripts/game/golge/oda.gdshaderinc"

void vertex() {
	yer = VERTEX;
}

void fragment() {
	mat3 yerel = mat3(INV_VIEW_MATRIX);
	mat3 oda = transpose(mat3(MODEL_MATRIX));
	vec3 n = normalize(oda * (yerel * NORMAL));
	vec3 bak = normalize(oda * (yerel * VIEW));
	if (dot(n, bak) < 0.0) {
		n = -n;
	}
	float f = 0.05 + 0.75 * pow(1.0 - clamp(dot(n, bak), 0.0, 1.0), 5.0);
	vec3 y = yansima(yer, reflect(-bak, n), 0.0);
	ALBEDO = mix(ton * (oda_lamba + oda_gunduz) * 0.35, y, clamp(f * 3.0, 0.0, 1.0));
	ALPHA = clamp(f + 0.05, 0.0, 0.9);
}
