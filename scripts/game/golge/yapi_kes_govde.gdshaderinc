// Delikli parçalar: demir korkuluk, ferforje, tel örgü, çamaşır. Köşe rengi: r dilim (0..3), g ton.
#include "yapi_ortak.gdshaderinc"

uniform sampler2D kes_doku : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 kapi_renk[8] : source_color;
uniform vec3 sabit_renk[16] : source_color;

varying flat float dilim;
varying vec3 ton;

void vertex() {
	vec4 k = floor(COLOR * 255.0 + 0.5);
	dilim = k.r;
	int t = int(k.g);
	ton = t == 5 ? kapi_renk[int(karma(yapi_bilgisi(INSTANCE_CUSTOM, UV2).z, 5.0) * 7.99)] : (t >= 8 ? sabit_renk[(t - 8) % 16] : vec3(1.0));
}

void fragment() {
	vec2 u = fract(UV);
	vec2 dx = dFdx(UV) * vec2(0.25, 1.0);
	vec2 dy = dFdy(UV) * vec2(0.25, 1.0);
	vec4 c = textureGrad(kes_doku, vec2((dilim + clamp(u.x, 0.004, 0.996)) * 0.25, clamp(u.y, 0.004, 0.996)), dx, dy);
	// uzakta çubuklar kaybolmasın: eşik mip'e göre düşer
	float mip = log2(max(length(dx) * 2048.0, length(dy) * 512.0) + 0.001);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = clamp(0.5 - 0.11 * max(mip, 0.0), 0.12, 0.5);
	ALBEDO = c.rgb * ton * 1.15;
	ROUGHNESS = 0.6;
	SPECULAR = 0.35;
}
