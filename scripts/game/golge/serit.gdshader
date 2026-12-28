// Olay yeri şeridi: sarı-siyah çapraz çizgili kenarlar, ortası sarı; hafifçe dalgalanır.
shader_type spatial;
render_mode cull_disabled;
uniform float uzunluk = 3.0;

void vertex() {
	float orta = 1.0 - abs(UV.x * 2.0 - 1.0);
	VERTEX.z += sin(TIME * 2.1 + UV.x * 7.0) * 0.035 * orta;
	VERTEX.y -= orta * orta * 0.05;
}

void fragment() {
	float kenar = step(0.36, abs(UV.y - 0.5));
	float cizgi = step(0.5, fract(UV.x * uzunluk * 2.6 + UV.y * 0.6));
	vec3 sari = vec3(0.92, 0.60, 0.03);
	ALBEDO = mix(sari, mix(sari, vec3(0.02), cizgi), kenar);
	ROUGHNESS = 0.5;
}
