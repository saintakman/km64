shader_type canvas_item;
// Az renk ve 4x4 Bayer. Ekranın tamamına uygulanır.

const float LEVELS = 47.0;
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;

const float BAYER[16] = {
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
};

void fragment() {
	ivec2 p = ivec2(FRAGCOORD.xy) % 4;
	float threshold = (BAYER[p.y * 4 + p.x] + 0.5) / 16.0;
	vec3 color = texture(screen, SCREEN_UV).rgb;
	// Dokulu retro: solgun renk, sert karşıtlık, kenarlarda karartı ve film greni
	color = mix(vec3(dot(color, vec3(0.3, 0.59, 0.11))), color, 0.8);
	color = mix(color, color * color * (3.0 - 2.0 * color), 0.35);
	vec2 off = SCREEN_UV - 0.5;
	color *= 1.0 - dot(off, off) * 0.75;
	float grain = fract(sin(dot(floor(FRAGCOORD.xy / 2.0) + floor(TIME * 12.0) * 7.31, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	color += grain * 0.028;
	COLOR = vec4(floor(color * LEVELS + threshold) / LEVELS, 1.0);
}
