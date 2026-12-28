// Kişinin opak yüzeyi: ten, kıyafet, göz, ayakkabı tek dokuda.
// normal dokusu: rg = normal, b = pürüzlülük. Köşe rengi r: 1 = ten, 0,5 = göz ve diş, 0 = kumaş.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, diffuse_burley;

uniform sampler2D renk : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal : filter_linear_mipmap_anisotropic;
uniform vec3 ton : source_color = vec3(1.0);

void fragment() {
	vec3 c = texture(renk, UV).rgb;
	vec3 n = texture(normal, UV).rgb;
	float ten = smoothstep(0.75, 1.0, COLOR.r);
	float parlak = smoothstep(0.25, 0.5, COLOR.r) * (1.0 - ten);
	ALBEDO = c * mix(ton, vec3(1.0), smoothstep(0.0, 0.25, COLOR.r));
	NORMAL_MAP = vec3(n.rg, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = n.b;
	SPECULAR = mix(0.28, 0.5, max(ten * 0.6, parlak));
	// ten: kenarda ve gölgede hafif kırmızı geçirgenlik; kumaş: kenarda ince tüy ışığı
	float kenar = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	RIM = mix(0.18, 0.10, ten);
	RIM_TINT = 0.7;
	BACKLIGHT = c * vec3(0.32, 0.10, 0.06) * ten;
	ALBEDO *= 1.0 + kenar * 0.25 * (1.0 - ten);
	// aşağı bakan yüzeyler (çene altı, koltuk altı, ceket altı) ortam ışığını az alır
	float yukari = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	AO = mix(0.30, 1.0, smoothstep(-0.9, 0.8, yukari));
	AO_LIGHT_AFFECT = 0.35;
}
