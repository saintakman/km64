shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// Garın Blender parçaları. Köşe rengi: rgb = boya x ortam gölgesi (yarı değerde), a = doku sırası / 255.

uniform sampler2DArray layers : source_color, filter_linear_mipmap, repeat_enable;

const float PLATFORM = 12.0;

varying flat float layer;

void vertex() {
	layer = floor(COLOR.a * 255.0 + 0.5);
}

void fragment() {
	vec3 paint = texture(layers, vec3(UV, layer)).rgb;
	if (layer == PLATFORM) {
		// Döşemenin tekrarı göze batmasın: ikinci, dönük ve büyük örnekle karışır
		vec2 turned = mat2(vec2(0.31, 0.19), vec2(-0.19, 0.31)) * UV;
		float patch_ = texture(layers, vec3(turned * 0.4, 9.0)).b * 3.0 - 1.6;
		paint = mix(paint, texture(layers, vec3(turned.yx * 2.2, layer)).rgb, clamp(patch_, 0.0, 1.0));
		paint = mix(paint, vec3(0.3, 0.32, 0.37), 0.3);
	}
	ALBEDO = paint * COLOR.rgb * 2.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (layer == PLATFORM) {
		// Karın açılmış yerleri ıslaktır, lambayı yansıtır
		float wet = 1.0 - smoothstep(0.03, 0.22, paint.g);
		ROUGHNESS = mix(1.0, 0.34, wet);
		SPECULAR = 0.6 * wet;
	}
}
