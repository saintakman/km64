shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// İnsanlar: dokunun rengi köşe rengiyle çarpılır. UV2 bu ayrıntı düzeyinin başladığı ve bittiği uzaklıktır;
// sınırda iki düzey birbirini tamamlayan noktalarla (dither) karışır, geçiş göze çarpmaz.

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;

varying float fade_in;
varying float fade_out;

const float BAYER[16] = {
	0.031, 0.531, 0.156, 0.656, 0.781, 0.281, 0.906, 0.406,
	0.219, 0.719, 0.094, 0.594, 0.969, 0.469, 0.844, 0.344 };

void vertex() {
	float away = distance(CAMERA_POSITION_WORLD, NODE_POSITION_WORLD);
	fade_in = UV2.x > 0.0 ? clamp((away - UV2.x + 1.0) * 0.5, 0.0, 1.0) : 1.0;
	fade_out = UV2.y > 0.0 ? clamp((away - UV2.y + 1.0) * 0.5, 0.0, 1.0) : 0.0;
}

void fragment() {
	if (fade_in < 1.0 || fade_out > 0.0) {
		float level = BAYER[int(mod(FRAGCOORD.x, 4.0)) + int(mod(FRAGCOORD.y, 4.0)) * 4];
		if (level >= fade_in || level < fade_out) {
			discard;
		}
	}
	// Kumaş dokusu açık boyanmıştır; köşe rengi biraz koyulaşınca kabanlar düz renk görünmez
	ALBEDO = texture(atlas, UV).rgb * pow(COLOR.rgb, vec3(1.45));
	ROUGHNESS = 1.0;
}
