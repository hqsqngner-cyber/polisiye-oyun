shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;

#include "res://scripts/game/golge/oda.gdshaderinc"

void vertex() {
	yer = VERTEX;
}

void fragment() {
	vec4 d = texture(renk, UV);
	vec3 c = d.rgb * ton;
	vec3 nd = texture(normal_d, UV).rgb;
	mat3 yerel = mat3(INV_VIEW_MATRIX);
	mat3 oda = transpose(mat3(MODEL_MATRIX));
	vec3 ng = normalize(oda * (yerel * NORMAL));
	vec3 n = ng;
	float rough = puruz;
	if (normal_var) {
		vec2 q = nd.rg * 2.0 - 1.0;
		n = normalize(oda * (yerel * (TANGENT * q.x + BINORMAL * q.y + NORMAL * sqrt(max(0.05, 1.0 - dot(q, q))))));
		rough = clamp(nd.b * puruz, 0.03, 1.0);
	}
	vec3 bak = normalize(oda * (yerel * VIEW));
	vec3 isik = oda_isigi(UV2);
	vec3 sabit, golgeli, alb;
	oda_yuzey(c, rough, ng, n, bak, isik, sabit, golgeli, alb);
	ALBEDO = alb;
	v_isik = golgeli;
	EMISSION = sabit + isir * oda_lamba + d.rgb * ekran;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = d.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
}

void light() {
	// yalnızca tavandaki gölge ışığı bu katmanı aydınlatır; pişmiş ışığın bir payını gölgesiyle geri verir
	DIFFUSE_LIGHT += v_isik * ATTENUATION;
}
