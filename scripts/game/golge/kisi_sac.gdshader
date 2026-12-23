// Saç, kaş, kirpik: saydamlığı eşikle kesilen doku. Kenarlar uzakta erimesin diye eşik mip'e göre gevşer.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx, alpha_to_coverage;

uniform sampler2D renk : source_color, filter_linear_mipmap_anisotropic;

void fragment() {
	vec4 c = texture(renk, UV);
	vec2 b = fwidth(UV * vec2(textureSize(renk, 0)));
	float a = c.a * (1.0 + max(0.0, log2(max(b.x, b.y))) * 0.25);
	ALPHA = clamp((a - 0.42) / max(fwidth(a), 0.02) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = c.rgb;
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	RIM = 0.15;
	RIM_TINT = 0.8;
}
