// Kıyıkent'in denizi: hafif dalgalanan, kıyıya yakın açık, açıkta koyu mavi su. Mobil için sade.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 shallow : source_color = vec4(0.30, 0.62, 0.70, 1.0);
uniform vec4 deep : source_color = vec4(0.12, 0.36, 0.52, 1.0);
uniform float wave_height = 0.12;

varying vec3 wpos;

float wave(vec2 p, float t) {
	return sin(p.x * 0.11 + t * 0.9) * 0.6 + sin(p.y * 0.17 - t * 1.3) * 0.4 + sin((p.x + p.y) * 0.07 + t * 0.6) * 0.5;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += wave(wpos.xz, TIME) * wave_height;
}

void fragment() {
	float t = TIME;
	vec2 p = wpos.xz;
	// küçük dalgacıklardan normal
	float e = 0.5;
	float h0 = sin(p.x * 0.9 + t * 1.7) * 0.5 + sin(p.y * 1.3 - t * 2.1) * 0.5 + sin((p.x - p.y) * 0.6 + t) * 0.4;
	float hx = sin((p.x + e) * 0.9 + t * 1.7) * 0.5 + sin(p.y * 1.3 - t * 2.1) * 0.5 + sin((p.x + e - p.y) * 0.6 + t) * 0.4;
	float hz = sin(p.x * 0.9 + t * 1.7) * 0.5 + sin((p.y + e) * 1.3 - t * 2.1) * 0.5 + sin((p.x - p.y - e) * 0.6 + t) * 0.4;
	vec3 n_world = normalize(vec3(-(hx - h0) * 0.25, 1.0, -(hz - h0) * 0.25));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
	float dist = clamp((wpos.z - 160.0) / 120.0, 0.0, 1.0);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(shallow.rgb, deep.rgb, dist) + vec3(fres * 0.15);
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.7;
}
