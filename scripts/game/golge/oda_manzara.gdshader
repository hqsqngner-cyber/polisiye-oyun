// Pencerenin dışındaki bulanık sokak; gece kararır, sokak lambaları kalır.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D renk : source_color, filter_linear;
global uniform vec3 oda_gunduz;

void fragment() {
	vec3 c = texture(renk, UV).rgb;
	float a = dot(c, vec3(0.33));
	ALBEDO = c * oda_gunduz * 1.7 + vec3(0.9, 0.55, 0.25) * pow(a, 6.0) * 0.25 + vec3(0.006, 0.010, 0.02);
}
