shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Ön camdaki buz ve kar. Buz kenardan ortaya yürür; karı sileceklerin yayı temizler.

uniform float frost = 0.0;
uniform float snow = 0.0;
uniform float wiped = 0.0;
uniform vec3 tint : source_color = vec3(0.55, 0.63, 0.74);
uniform vec2 size = vec2(2.4, 0.83);

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float sweep(vec2 at, float pivot) {
	float away = distance(at, vec2(pivot, -0.42));
	return smoothstep(0.76, 0.73, away) * smoothstep(0.1, 0.14, away);
}

void fragment() {
	vec2 at = (UV - 0.5) * size * vec2(1.0, -1.0);
	vec2 inset = size * 0.5 - abs(at);
	float edge = min(inset.x, inset.y);
	float grain = cloud(at * 9.0) * 0.6 + cloud(at * 31.0) * 0.4;
	float ice = smoothstep(0.0, 0.16, frost * 0.62 - edge + (grain - 0.5) * 0.24) * step(0.001, frost);
	ice *= 0.55 + 0.45 * cloud(at * vec2(70.0, 22.0));
	float flakes = smoothstep(1.0 - snow * 0.62, 1.04 - snow * 0.5, cloud(at * 26.0) * 0.55 + cloud(at * 61.0) * 0.45) * step(0.001, snow);
	flakes = max(flakes, smoothstep(0.17, 0.0, at.y + 0.415 + 0.1 * grain) * snow);
	flakes *= 1.0 - max(sweep(at, -0.55), sweep(at, 0.55)) * wiped;
	ALBEDO = tint * (0.8 + 0.3 * grain);
	ALPHA = clamp(max(ice * 0.9, flakes * 0.95), 0.0, 1.0);
}
