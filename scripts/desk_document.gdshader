shader_type spatial;
render_mode unshaded, cull_back;
// Belge yüzü. Zımba delikleri piksel piksel açılır, arkası görünür.

uniform sampler2D face : source_color, filter_nearest;
uniform sampler2D punch_shape : filter_nearest;
uniform vec2 size_px = vec2(156.0, 270.0);
uniform bool is_back = false;
uniform vec2 holes[8];
uniform int hole_count = 0;
uniform vec2 preview = vec2(-1.0);
uniform float brightness = 1.0;

float shape_at(vec2 pixel, vec2 center) {
	ivec2 shape_size = textureSize(punch_shape, 0);
	ivec2 p = ivec2(pixel - center) + shape_size / 2;
	if (any(lessThan(p, ivec2(0))) || any(greaterThanEqual(p, shape_size))) {
		return 0.0;
	}
	return texelFetch(punch_shape, p, 0).r;
}

void fragment() {
	vec4 color = texture(face, UV);
	if (color.a < 0.5) {
		discard;
	}
	// Delikler ön yüze göre kayıtlı, arka yüzde aynalanır
	vec2 pixel = floor(UV * size_px);
	if (is_back) {
		pixel.x = size_px.x - 1.0 - pixel.x;
	}
	float rim = 0.0;
	for (int i = 0; i < hole_count; i++) {
		float s = shape_at(pixel, holes[i]);
		if (s > 0.75) {
			discard;
		}
		rim = max(rim, step(0.25, s));
	}
	float ghost = preview.x >= 0.0 ? step(0.75, shape_at(pixel, preview)) : 0.0;
	ALBEDO = color.rgb * brightness * (1.0 - 0.55 * rim) * (1.0 - 0.35 * ghost);
}
