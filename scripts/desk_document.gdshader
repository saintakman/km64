shader_type spatial;
render_mode unshaded, cull_back;
// Belge yüzü. Elde damga varken basılacağı yeri çerçeveyle gösterir.

uniform sampler2D face : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 size_px = vec2(156.0, 270.0);
uniform vec2 stamp_size = vec2(112.0, 50.0);
uniform vec2 preview = vec2(-1.0);
uniform float brightness = 1.0;

void fragment() {
	vec4 color = texture(face, UV);
	if (color.a < 0.5) {
		discard;
	}
	float outline = 0.0;
	if (preview.x >= 0.0) {
		vec2 d = abs(floor(UV * size_px) - preview) - stamp_size * 0.5;
		float edge = max(d.x, d.y);
		outline = step(-1.5, edge) * step(edge, 0.0);
	}
	ALBEDO = color.rgb * brightness * (1.0 - 0.45 * outline);
}
