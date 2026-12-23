// Yağmur: tek MultiMesh çizimi. Damla çizgileri kameranın çevresindeki kutuda düşer ve kutunun içinde başa sarar;
// işlemciye yük bindirmez.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
#include "ortak.gdshaderinc"

uniform vec3 kutu = vec3(26.0, 14.0, 26.0);
uniform vec3 merkez;
uniform float hiz = 15.0;
varying float solma;

void vertex() {
	vec3 r = INSTANCE_CUSTOM.xyz;
	vec3 p = r * kutu;
	p.y -= TIME * hiz * (0.8 + 0.4 * INSTANCE_CUSTOM.w);
	p.x += TIME * 1.6;
	p = mod(p - merkez, kutu) - kutu * 0.5;
	vec3 taban = merkez + p;
	vec3 asagi = normalize(vec3(-0.10, 1.0, 0.0));
	vec3 bak = normalize(INV_VIEW_MATRIX[3].xyz - taban);
	vec3 yana = normalize(cross(asagi, bak));
	VERTEX = taban + asagi * VERTEX.y * 0.75 + yana * VERTEX.x * 0.014;
	solma = smoothstep(0.5, 0.2, abs(p.y) / kutu.y) * step(INSTANCE_CUSTOM.w, yagmur);
}

void fragment() {
	ALBEDO = vec3(0.62, 0.70, 0.82) * mix(0.22, 0.13, gece) * solma * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.6, UV.y);
}
