// Dalgalanan bayrak: kırmızı zemin üstünde beyaz ay ve yıldız (ölçüler bayrak oranlarına göre).
shader_type spatial;
render_mode cull_disabled;
#include "ortak.gdshaderinc"

void vertex() {
	float u = UV.x;
	VERTEX.z += sin(TIME * 4.0 - u * 6.5) * 0.10 * u + sin(TIME * 2.3 - u * 3.0) * 0.07 * u;
	VERTEX.y -= 0.10 * u * u;
}

void fragment() {
	vec2 p = vec2(UV.x * 1.5, UV.y);  // yükseklik = 1
	float ay = max(length(p - vec2(0.5, 0.5)) - 0.25, 0.20 - length(p - vec2(0.5625, 0.5)));
	vec2 q = p - vec2(0.8208, 0.5);
	float yildiz = 1.0;
	float r = length(q);
	float a = atan(q.y, -q.x);
	float dilim = TAU / 5.0;
	a = abs(mod(a + dilim * 0.5, dilim) - dilim * 0.5);
	// beş kollu yıldızın kenarına uzaklık
	vec2 k = r * vec2(cos(a), sin(a));
	yildiz = dot(k - vec2(0.125, 0.0), normalize(vec2(sin(PI / 5.0 * 0.5), cos(PI / 5.0 * 0.5))));
	float e = fwidth(p.y) * 0.7 + 0.002;
	float beyaz = max(1.0 - smoothstep(-e, e, ay), 1.0 - smoothstep(-e, e, yildiz));
	ALBEDO = mix(vec3(0.72, 0.01, 0.03), vec3(0.95), beyaz);
	ROUGHNESS = 0.8;
	BACKLIGHT = vec3(0.25, 0.02, 0.02);
}
