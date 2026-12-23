// Bina içi yüzeyleri: ışık Blender'da pişirilir (gün ışığı ve lambalar ayrı iki harita), burada saate göre karışır.
// Yansıma odanın ortasından çekilmiş panoramadan, oda kutusuna göre düzeltilerek okunur.
// normal dokusu: rg = normal, b = pürüzlülük.
uniform sampler2D renk : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_d : hint_default_white, filter_linear_mipmap_anisotropic;
uniform bool normal_var = true;
uniform vec3 ton = vec3(1.0); // doğrusal renk; 1'den büyük olabilir
uniform float puruz = 1.0;
uniform float metal = 0.0;
uniform vec3 isir = vec3(0.0); // lambanın kendisi
uniform float ekran = 0.0; // bilgisayar ekranı

uniform sampler2D gunduz_h : source_color, filter_linear;
uniform sampler2D lamba_h : source_color, filter_linear;
uniform vec2 h_olcek = vec2(1.0);
uniform sampler2D gunduz_p : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D lamba_p : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 p_olcek = vec2(1.0);
uniform vec3 kutu_min = vec3(-4.0, 0.0, -4.0);
uniform vec3 kutu_max = vec3(4.0, 3.0, 4.0);
uniform vec3 merkez = vec3(0.0, 1.4, 0.0);

global uniform vec3 oda_gunduz;
global uniform vec3 oda_lamba;

// Tavandaki gölge ışığının payı: kişilerin gölgesi bu kadar koyulaştırır.
const float GOLGE_PAYI = 0.42;

varying vec3 yer; // odanın kendi düzleminde
varying vec3 v_isik;

vec3 panorama(vec3 d, float lod) {
	vec2 uv = vec2(0.5 + atan(d.x, -d.z) / TAU, acos(clamp(d.y, -1.0, 1.0)) / PI);
	return textureLod(gunduz_p, uv, lod).rgb * p_olcek.x * oda_gunduz + textureLod(lamba_p, uv, lod).rgb * p_olcek.y * oda_lamba;
}

vec3 yansima(vec3 p, vec3 r, float lod) {
	vec3 t = max((kutu_max - p) / r, (kutu_min - p) / r);
	float m = min(t.x, min(t.y, t.z));
	return panorama(normalize(p + r * m - merkez), lod);
}

vec3 oda_isigi(vec2 uv2) {
	return texture(gunduz_h, uv2).rgb * h_olcek.x * oda_gunduz + texture(lamba_h, uv2).rgb * h_olcek.y * oda_lamba;
}

// Yüzeyin son rengi: x = dağınık, golgeli pay ayrı döner.
void oda_yuzey(vec3 c, float rough, vec3 n_geo, vec3 n_doku, vec3 bak, vec3 isik, out vec3 sabit, out vec3 golgeli, out vec3 albedo) {
	// ana ışık yönü: tavana ve odanın ortasına doğru; normal dokusu ışığı buna göre kırar
	vec3 l = normalize(vec3(merkez.x, kutu_max.y, merkez.z) - yer + vec3(0.0, 0.6, 0.0));
	isik *= clamp(1.0 + 1.1 * (dot(n_doku, l) - dot(n_geo, l)), 0.35, 1.7);
	vec3 r = reflect(-bak, n_doku);
	float nv = clamp(dot(n_doku, bak), 0.0, 1.0);
	vec3 f0 = mix(vec3(0.04), c, metal);
	vec3 f = f0 + (max(vec3(1.0 - rough), f0) - f0) * pow(1.0 - nv, 5.0);
	float parla = dot(isik, vec3(0.3, 0.5, 0.2));
	vec3 ys = yansima(yer, r, rough * 6.0) * f * clamp(parla * 2.2 + 0.10, 0.0, 1.0);
	albedo = c * (1.0 - metal);
	sabit = albedo * isik * (1.0 - GOLGE_PAYI) + ys;
	golgeli = isik * GOLGE_PAYI;
}
