// Bütün yüzey gölgelendiricilerinin ortak parçaları.
// gece: 0 gündüz, 1 tam gece. islak: 0 kuru, 1 sırılsıklam. yagmur: 0 yok, 1 sağanak. (main.gd her saat değişiminde yazar)
global uniform float gece;
global uniform float islak;
global uniform float yagmur;

// Ayrıntı haritasındaki normal (G, B kanalları) -> -1..1
vec2 ayrinti_normal(vec4 d) {
	return d.gb * 2.0 - 1.0;
}

// Ton kanalı 0,5 = değişmez; güç 0..1
vec3 ton_uygula(vec3 renk, float ton, float guc) {
	return renk * mix(1.0, ton * 2.0, guc);
}

float rastgele(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// KayKit renk atlası 8x4 karedir: hangi renk karesindeyiz?
ivec2 atlas_karesi(vec2 uv) {
	return ivec2(floor(fract(uv) * vec2(8.0, 4.0)));
}

// Islaklık yüzeyi koyulaştırır ve parlatır.
void islat(inout vec3 renk, inout float puruz, float miktar) {
	renk *= mix(1.0, 0.62, miktar);
	puruz = mix(puruz, puruz * 0.42, miktar);
}
