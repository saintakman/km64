shader_type canvas_item;
// Arkadaki görüntüyü fluya düşürür ve biraz karartır: eline aldığın eşya öne çıkar.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float dim : hint_range(0.0, 1.0) = 0.42;

void fragment() {
	vec2 step_size = vec2(0.5625, 1.0) * 0.034 * amount;
	vec3 sum = textureLod(screen, SCREEN_UV, 2.5 * amount).rgb;
	float weight = 1.0;
	for (int i = 1; i < 26; i++) {
		// Altın açı sarmalı: az örnekle yuvarlak, lekesiz bir bulanıklık
		float far = sqrt(float(i) / 26.0);
		float turn = float(i) * 2.39996;
		float share = 1.0 - far * 0.55;
		sum += textureLod(screen, SCREEN_UV + vec2(cos(turn), sin(turn)) * far * step_size, 2.5 * amount).rgb * share;
		weight += share;
	}
	vec2 away = SCREEN_UV - 0.5;
	COLOR = vec4(sum / weight * mix(1.0, 1.0 - dim - dot(away, away) * 0.5, amount), 1.0);
}
