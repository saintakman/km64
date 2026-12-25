shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Blender'da üretilen insanlar. Ayrıntı düzeyi geçişi figure.gdshader ile aynıdır, aralığı kopyadan gelir.

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap, repeat_disable;
instance uniform vec2 span = vec2(0.0, 0.0);
instance uniform bool bag = true;
instance uniform vec3 dye = vec3(1.0);
instance uniform vec3 hat_dye = vec3(1.0);

varying float fade_in;
varying float fade_out;

const float BAYER[16] = {
	0.031, 0.531, 0.156, 0.656, 0.781, 0.281, 0.906, 0.406,
	0.219, 0.719, 0.094, 0.594, 0.969, 0.469, 0.844, 0.344 };

void vertex() {
	float away = distance(CAMERA_POSITION_WORLD, NODE_POSITION_WORLD);
	fade_in = span.x > 0.0 ? clamp((away - span.x + 1.0) * 0.5, 0.0, 1.0) : 1.0;
	fade_out = span.y > 0.0 ? clamp((away - span.y + 1.0) * 0.5, 0.0, 1.0) : 0.0;
	// Eli boş olanın çantası çizilmez; çanta atlasın kendi karesindedir
	if (!bag && UV.x > 0.25 && UV.x < 0.5 && UV.y > 0.75) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (fade_in < 1.0 || fade_out > 0.0) {
		float level = BAYER[int(mod(FRAGCOORD.x, 4.0)) + int(mod(FRAGCOORD.y, 4.0)) * 4];
		if (level >= fade_in || level < fade_out) {
			discard;
		}
	}
	// Atlasın sağ üst çeyreği kabandır
	bool coat = UV.x > 0.5 && UV.y < 0.5;
	// Sol alt şerit şapka ve atkıdır
	bool hat = UV.x < 0.25 && UV.y > 0.5;
	ALBEDO = texture(atlas, UV).rgb * (coat ? dye : hat ? hat_dye : vec3(1.0));
	NORMAL_MAP = texture(bumps, UV).rgb;
	NORMAL_MAP_DEPTH = 0.7;
	ROUGHNESS = 1.0;
}
