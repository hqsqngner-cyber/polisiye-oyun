// Şehir yapılarının ortak parçası: köşe rengindeki numaralar ve yapı başına seçilen renkler (bkz. yapi_dizi.gd).
// Yakın kopya MultiMesh ile çizilir, bilgisi INSTANCE_CUSTOM'dadır; uzak kopyalar bölge bölge tek ağda birleşir (yapi_dizi.gd),
// bilgileri UV2'dedir (UZAK tanımlıysa). x = cephe rengi no, y = ikinci renk no, z = yapının tohumu 0..1, w = özel tabela no + 1 (0: yok)
#include "ortak.gdshaderinc"

#ifdef UZAK
vec4 yapi_bilgisi(vec4 ozel, vec2 uv2) {
	return vec4(mod(uv2.x, 32.0), floor(uv2.x / 32.0), fract(uv2.y), floor(uv2.y));
}
#else
vec4 yapi_bilgisi(vec4 ozel, vec2 uv2) {
	return ozel;
}
#endif

float karma(float a, float b) {
	return fract(sin(a * 91.345 + b * 47.853) * 24634.6345);
}

// Dükkânın türü (0..7) ve tabela satırı: vitrin içi ile tabela aynı sonucu versin diye tek yerde.
float dukkan_no(float tohum, float no) {
	return floor(karma(tohum, no) * 63.99);
}

// Özel tabela no (w - 1): KALKAN APT. ve YENER APT. apartman girişine, diğerleri dükkânın üstüne asılır.
bool apartman_adi(float w) {
	return abs(w - 76.5) < 0.6;
}
