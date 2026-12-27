shader_type spatial;
// Direğe bağlı bayrak: direkten uzaklaştıkça genliği artan dalga. Garın gece ışığında da rengi seçilir.
render_mode cull_disabled, diffuse_burley;

uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic;
uniform float swing = 0.16;
uniform float wind = 2.6;

void vertex() {
	float far = UV.x;
	float phase = TIME * wind + float(INSTANCE_ID) + MODEL_MATRIX[3].z * 1.7;
	VERTEX.z += sin(far * 6.0 - phase) * swing * far;
	VERTEX.y -= far * far * swing * 0.5;
	NORMAL = normalize(vec3(-cos(far * 6.0 - phase) * swing * 5.0 * far, 0.0, 1.0));
}

void fragment() {
	vec3 color = texture(cloth, UV).rgb;
	ALBEDO = color * (0.82 + 0.3 * NORMAL.x);
	EMISSION = color * 0.05;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
