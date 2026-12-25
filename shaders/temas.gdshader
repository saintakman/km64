shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back, shadows_disabled;
// Yere basan şeyin altındaki yumuşak koyuluk.

void fragment() {
	float r = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = vec3(0.01, 0.012, 0.02);
	ALPHA = smoothstep(0.0, 0.75, r) * 0.62;
}
