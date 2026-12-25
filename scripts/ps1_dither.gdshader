shader_type canvas_item;
// 15-bit renk ve 4x4 Bayer. Ekranın tamamına uygulanır.

uniform float block = 1.0;        // bir görüntü pikselinin ekrandaki boyu (DKRetroScreen verir)
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;

const float BAYER[16] = {
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
};

void fragment() {
	ivec2 p = ivec2(FRAGCOORD.xy / block) % 4;
	float threshold = (BAYER[p.y * 4 + p.x] + 0.5) / 16.0;
	COLOR = vec4(floor(texelFetch(screen, ivec2((floor(FRAGCOORD.xy / block) + 0.5) * block), 0).rgb * 31.0 + threshold) / 31.0, 1.0);
}
