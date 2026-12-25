shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Lambaların çevresindeki ışıltı (UV2 = kameraya dönen karenin köşesi) ve altındaki ışık konisi (UV2 = 0).

varying vec2 corner;

void vertex() {
	corner = UV2;
	if (UV2 != vec2(0.0)) {
		VERTEX = (inverse(MODELVIEW_MATRIX) * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) + vec4(UV2, 0.0, 0.0))).xyz;
	}
}

void fragment() {
	float strength;
	if (UV.x >= 0.0) {
		float r = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
		strength = r * r * 0.75 + pow(r, 7.0) * 0.8;
	} else {
		// Koninin kenarı incelir: içinden bakılan sis daha kalındır
		strength = pow(abs(dot(NORMAL, VIEW)), 1.6);
	}
	ALBEDO = COLOR.rgb * COLOR.a * strength;
}
