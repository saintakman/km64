shader_type canvas_item;
// Eski haber filmi: siyah-beyaz, titreyen ışık, çizikler, tozlar ve kararan köşeler.
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float clock = 0.0;
uniform float cut = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float frame = floor(clock * 18.0);
	vec2 jitter = vec2(0.0, (hash(vec2(frame, 1.0)) - 0.5) * 0.004 + cut * 0.03);
	vec3 color = texture(screen, SCREEN_UV + jitter).rgb;
	float grey = dot(color, vec3(0.3, 0.55, 0.15));
	grey = smoothstep(0.02, 0.82, grey * 1.12);
	grey *= 0.93 + 0.1 * hash(vec2(frame, 7.0));
	vec2 cell = floor(UV * vec2(320.0, 180.0));
	grey += (hash(cell + frame) - 0.5) * 0.13;
	for (int i = 0; i < 2; i++) {
		float x = 0.15 + 0.7 * hash(vec2(floor(clock * (1.3 + float(i))), float(i) + 3.0));
		grey += 0.28 * step(abs(UV.x - x), 0.0008) * step(0.45, hash(vec2(floor(clock * 3.0), float(i) + 9.0)));
	}
	vec2 speck = floor(UV * vec2(160.0, 90.0));
	grey -= 0.5 * step(0.9996, hash(speck + frame * 1.7));
	vec2 centered = (UV - 0.5) * vec2(1.25, 1.1);
	grey *= 1.0 - 0.85 * dot(centered, centered);
	grey += cut * 0.4;
	float inside = step(0.125, UV.x) * step(UV.x, 0.875);
	COLOR = vec4(vec3(grey) * vec3(1.0, 0.985, 0.95) * inside, 1.0);
}
