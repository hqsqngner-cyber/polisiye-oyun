// Kodla örülen yapıların (yapilar.gd: cami, saat kulesi, pazar, iskele) yüzeyi: şehir doku dizilerinden bir malzeme,
// dünya konumundan üç yönden serilir; UV gerekmez. Yağmur izi ve dip kiri yapi.gdshader ile aynı dildedir.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "ortak.gdshaderinc"

uniform sampler2DArray renk_dizi : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_dizi : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
uniform float dilim = 0.0;
uniform float olcek = 2.0;
uniform vec3 ton : source_color = vec3(1.0);
uniform float parlaklik = 1.0;
uniform float acik = 1.0;  // açık renk çarpanı (1'den büyük olabilir)
uniform float metal = 0.0;
uniform float kir_pay = 1.0;
uniform vec3 gece_isik : source_color = vec3(0.0);  // gece içeriden aydınlanan camlar

varying vec3 dunya;
varying vec3 dn;

void vertex() {
	dunya = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 w = pow(abs(dn), vec3(6.0));
	w /= w.x + w.y + w.z;
	// yatayda yüzeyin baktığı yöne dik eksen: eğik duvarda doku sünmez
	vec2 uy = dunya.xz / olcek;
	vec2 ux = vec2(dunya.z * -sign(dn.x), -dunya.y) / olcek;
	vec2 uz = vec2(dunya.x * sign(dn.z), -dunya.y) / olcek;
	vec3 c = texture(renk_dizi, vec3(ux, dilim)).rgb * w.x + texture(renk_dizi, vec3(uy, dilim)).rgb * w.y + texture(renk_dizi, vec3(uz, dilim)).rgb * w.z;
	vec3 nx = texture(normal_dizi, vec3(ux, dilim)).rgb;
	vec3 ny = texture(normal_dizi, vec3(uy, dilim)).rgb;
	vec3 nz = texture(normal_dizi, vec3(uz, dilim)).rgb;
	float puruz = (nx.b * w.x + ny.b * w.y + nz.b * w.z) * parlaklik;
	vec2 a = nx.rg * 2.0 - 1.0;
	vec2 b = ny.rg * 2.0 - 1.0;
	vec2 d = nz.rg * 2.0 - 1.0;
	vec3 n = dn + vec3(0.0, a.y, -a.x * sign(dn.x)) * w.x + vec3(b.x, 0.0, -b.y) * w.y + vec3(d.x * sign(dn.z), d.y, 0.0) * w.z;
	c *= ton * acik;
	float iz = texture(gurultu, vec2((dunya.x + dunya.z) * 0.31, dunya.y * 0.028)).r;
	float buyuk = texture(gurultu, vec2(dunya.x + dunya.z, dunya.y) * 0.043).g;
	float kir = clamp((iz - 0.42) * 2.2, 0.0, 1.0) * 0.45 + (1.0 - smoothstep(0.0, 1.0, dunya.y + (buyuk - 0.5))) * 0.4;
	c *= mix(vec3(1.0), vec3(0.62, 0.58, 0.52), clamp(kir, 0.0, 1.0) * kir_pay * (1.0 - w.y));
	c *= mix(0.88, 1.08, buyuk);
	islat(c, puruz, islak * mix(0.3, 0.9, w.y));
	ALBEDO = c;
	ROUGHNESS = puruz;
	METALLIC = metal;
	SPECULAR = 0.4;
	EMISSION = gece_isik * smoothstep(0.1, 0.6, gece);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
