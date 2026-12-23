// Yapıların camı: arkasında derinliği olan oda (ışın-kutu), perde, gök yansıması; gece yanan odalar ve vitrinler.
// Köşe rengi: r = en/boy x 64, g = tür (0 ev, 1 vitrin, 2 kapı, 3 ofis, 4 merdiven, 5 okul, 6 apartman girişi), b = no, a = uzak (çerçeveyi gölgelendirici çizer)
#include "yapi_ortak.gdshaderinc"

uniform sampler2DArray ic_dizi : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
// özel yerlerin (tools/tabela_uret.py YERLER) dükkân içi: vitrin dizisinin dilimi
const float yer_ici[24] = {16.0, 7.0, 17.0, 15.0, 15.0, 18.0, 12.0, 3.0, 13.0, 14.0, 4.0, 0.0, 19.0, 12.0, 3.0, 20.0, 15.0, 20.0, 20.0, 20.0, 20.0, 12.0, 7.0, 15.0};

varying flat vec4 k;
varying flat vec2 tohum;
varying vec3 dunya;
varying flat vec3 dn;

void vertex() {
	k = floor(COLOR * 255.0 + 0.5);
	tohum = yapi_bilgisi(INSTANCE_CUSTOM, UV2).zw;
	dunya = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	int tur = int(k.g);
	float en = k.r / 64.0;
	// odanın yarı eni, yarı boyu, derinliği ve görüntüyü çeken kameranın uzaklığı (m); pencerenin yarı boyu ve odadaki orta yüksekliği
	vec4 oda = vec4(2.0, 1.3, 4.0, 2.6);
	float hy = 0.75;
	float orta = 0.15;
	float dilim = 8.0;
	float sans = karma(tohum.x, k.b);
	if (tur == 1) { oda = vec4(1.85, 1.375, 4.5, 3.0); hy = 1.36; orta = 0.0; }
	else if (tur == 3) { oda = vec4(2.0, 1.4, 4.0, 2.6); hy = 0.90; orta = 0.1; }
	else if (tur == 5) { oda = vec4(3.0, 1.6, 5.0, 3.5); hy = 0.95; orta = 0.2; }
	else if (tur == 6) { oda = vec4(1.3, 1.3, 4.5, 2.6); hy = 1.2; orta = -0.05; }
	float hx = hy * en;
	vec3 sag = vec3(-dn.z, 0.0, dn.x) * -1.0;
	vec3 bak = normalize(dunya - CAMERA_POSITION_WORLD);
	vec3 d = vec3(dot(bak, sag), bak.y, -dot(bak, dn));
	d.z = max(d.z, 0.02);
	// geniş camda yan yana odalar
	float adet = max(1.0, floor(hx / oda.x + 0.35));
	float x = (UV.x * 2.0 - 1.0) * hx;
	float gen = 2.0 * hx / adet;
	float hucre = clamp(floor((x + hx) / gen), 0.0, adet - 1.0);
	float yx = x + hx - (hucre + 0.5) * gen;
	float ohx = max(oda.x, gen * 0.5);
	float s2 = karma(sans + hucre * 0.37, tohum.x + 1.7);
	if (tur == 1) dilim = floor(dukkan_no(tohum.x, k.b) / 8.0);
	else if (tur == 3) dilim = 12.0 + floor(s2 * 1.99);
	else if (tur == 5) dilim = 14.0;
	else if (tur == 6) dilim = 15.0;
	else dilim = 8.0 + floor(s2 * 3.99);
	if (tur == 1 && tohum.y > 0.5 && k.b < 1.5 && !apartman_adi(tohum.y)) {
		int yer = int(tohum.y - 72.5);
		if (yer >= 0 && yer < 24) dilim = yer_ici[yer];
	}
	vec2 p = vec2(yx, (1.0 - 2.0 * UV.y) * hy + orta);
	vec3 t = vec3((sign(d.x) * ohx - p.x) / (abs(d.x) < 1e-4 ? 1e-4 : d.x), (sign(d.y) * oda.y - p.y) / (abs(d.y) < 1e-4 ? 1e-4 : d.y), oda.z / d.z);
	float m = max(0.0, min(min(t.x, t.y), t.z));
	vec3 h = vec3(p, 0.0) + d * m;
	vec2 im = h.xy / vec2(ohx, oda.y) * oda.w / (oda.w + h.z);
	if (s2 > 0.5 && tur != 1) im.x = -im.x;
	vec3 ic = texture(ic_dizi, vec3(clamp(vec2(im.x, -im.y) * 0.5 + 0.5, 0.002, 0.998), dilim)).rgb;

	// gece yanan ışıklar
	float karanlik = smoothstep(0.05, 0.5, gece);
	float esik = tur == 1 ? 0.80 : (tur == 0 ? 0.50 : (tur == 6 ? 1.0 : 0.22));
	float yanik = step(s2, esik) * karanlik;
	vec3 isik = mix(vec3(1.0, 0.62, 0.30), vec3(1.0, 0.86, 0.66), fract(s2 * 17.3));
	if (tur == 1 || tur == 3) isik = mix(vec3(1.0, 0.90, 0.76), vec3(0.86, 0.94, 1.0), fract(s2 * 7.7));
	float gunduz = 1.0 - gece * 0.97;
	vec3 iceri = ic * (0.26 * gunduz + yanik * 1.7 * isik + 0.004);

	// perde: tül ve kalın perde; yalnız evlerde ve bazı ofislerde
	float perde = 0.0;
	vec3 perde_renk = vec3(0.80, 0.78, 0.73);
	if (tur == 0 || tur == 3) {
		float px = UV.x * hx * 2.0;
		float ac = fract(s2 * 5.31);
		float kiv = 0.5 + 0.5 * sin(px * 42.0 + sin(px * 9.0 + s2 * 30.0) * 2.2);
		if (tur == 0) {
			float kenar = min(UV.x, 1.0 - UV.x) * 2.0;
			float tul = ac < 0.72 ? 1.0 : step(kenar, 0.45);
			perde = tul * mix(0.62, 0.90, kiv);
			perde_renk *= mix(0.66, 1.0, kiv);
			float kalin = step(kenar, 0.16 + 0.34 * fract(ac * 7.1)) * step(0.35, fract(ac * 13.0));
			vec3 kr = mix(vec3(0.42, 0.30, 0.22), vec3(0.50, 0.52, 0.50), fract(ac * 23.0));
			perde = max(perde, kalin);
			perde_renk = mix(perde_renk, kr * mix(0.45, 1.0, kiv), kalin);
			if (fract(ac * 31.0) > 0.86) {  // yarı inik stor
				float st = step(UV.y, 0.35 + 0.4 * fract(ac * 3.0));
				perde = max(perde * (1.0 - st), st * 0.97);
				perde_renk = mix(perde_renk, vec3(0.66, 0.60, 0.50), st);
			}
		} else {
			// jaluzi
			float lam = fract(UV.y * hy * 2.0 / 0.055);
			float in_ = step(UV.y, fract(ac * 3.0) * 1.1) * step(0.35, ac);
			perde = in_ * mix(0.35, 0.95, smoothstep(0.1, 0.35, lam));
			perde_renk = vec3(0.62) * mix(0.6, 1.0, lam);
		}
	}
	// gölgede kalan iç kısım: camın üst ve yan kenarları içeride kasanın gölgesini alır
	vec3 cam = mix(iceri, vec3(0.0), perde);
	EMISSION = cam + perde_renk * perde * yanik * isik * (tur == 0 ? 0.62 : 0.5);
	ALBEDO = perde_renk * perde * 0.55 + vec3(0.008);
	// toz ve lekeler yansımayı kırar
	float toz = texture(gurultu, dunya.xy * 0.4 + dunya.z * 0.37).r;
	ROUGHNESS = 0.04 + 0.05 * toz;
	SPECULAR = 0.75;
	vec3 r = reflect(bak, dn);
	float fr = 0.07 + 0.93 * pow(1.0 - clamp(-dot(bak, dn), 0.0, 1.0), 5.0);
	// karşı sıranın yansıması: ufkun hemen üstü bina rengi
	float siluet = 0.34 + 0.16 * texture(gurultu, vec2(atan(r.x, r.z) * 0.9, 0.3)).r;
	float bina = (1.0 - smoothstep(siluet - 0.02, siluet + 0.02, r.y)) * smoothstep(-0.25, 0.0, r.y);
	AO = 1.0 - bina * 0.75;
	EMISSION += vec3(0.30, 0.27, 0.23) * bina * fr * gunduz * 0.55;
	if (k.a > 100.0 && tur != 1) {
		// uzak kopya: çerçeve ve orta kayıt burada çizilir
		vec2 kn = min(UV, 1.0 - UV) * vec2(hx, hy) * 2.0;
		float bol = max(1.0, floor(hx * 2.0 / 0.8));
		float kay = abs(fract(UV.x * bol + 0.5) - 0.5) / bol * hx * 2.0;
		float c = max(1.0 - smoothstep(0.05, 0.07, min(kn.x, kn.y)), 1.0 - smoothstep(0.03, 0.05, kay));
		vec3 cr = karma(tohum.x, 2.0) < 0.68 ? vec3(0.72) : vec3(0.10, 0.09, 0.08);
		ALBEDO = mix(ALBEDO, cr, c);
		EMISSION *= 1.0 - c;
		ROUGHNESS = mix(ROUGHNESS, 0.5, c);
	}
}
