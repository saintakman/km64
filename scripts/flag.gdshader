shader_type spatial;
// Direğe bağlı bayrak: direkten uzaklaştıkça genliği artan dalga. Garın gece ışığında da rengi seçilir.
render_mode cull_disabled, specular_disabled;

uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic;
uniform float swing = 0.16;
uniform float wind = 2.6;

varying float fold;

void vertex() {
	float far = UV.x;
	float phase = TIME * wind + MODEL_MATRIX[3].z * 1.7 + MODEL_MATRIX[3].x * 0.6;
	VERTEX.z += sin(far * 6.0 - phase) * swing * far;
	VERTEX.y -= far * far * swing * 0.5;
	fold = cos(far * 6.0 - phase) * far;
	NORMAL = normalize(vec3(-cos(far * 6.0 - phase) * swing * 5.0 * far, 0.0, 1.0));
}

void fragment() {
	vec3 color = texture(cloth, UV).rgb;
	ALBEDO = color * (0.86 + 0.2 * fold);
	EMISSION = color * 0.05;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

// Kumaş iki yüzünden de ışık alır ve toplam ışık sınırlıdır: dibindeki lamba bayrağı beyaza çeviremez.
void light() {
	float facing = abs(dot(NORMAL, LIGHT)) * 0.6 + 0.25;
	vec3 more = LIGHT_COLOR * ATTENUATION * facing / PI;
	DIFFUSE_LIGHT = min(DIFFUSE_LIGHT + more, max(DIFFUSE_LIGHT, vec3(0.8)));
}
