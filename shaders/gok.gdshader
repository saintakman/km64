shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, ambient_light_disabled;
// Gökyüzü: kameranın çevresinde duran kubbe. Ufku sisin rengidir, uzaktaki her şey ona erir; tepeye doğru koyulaşır, alçak bulut ağır ağır kayar.

uniform vec3 horizon : source_color = vec3(0.05, 0.07, 0.108);
uniform vec3 zenith : source_color = vec3(0.02, 0.03, 0.055);
uniform vec3 cloud : source_color = vec3(0.09, 0.1, 0.13);
uniform float cover = 0.6;

const float FAR = 385.0;      // kameranın görüş sınırı 400 m

varying vec3 way;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float puff(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = p - cell;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	way = VERTEX;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD + VERTEX * FAR, 1.0)).xyz;
}

void fragment() {
	vec3 look = normalize(way);
	float up = clamp(look.y, 0.0, 1.0);
	vec3 color = mix(horizon, zenith, pow(smoothstep(0.02, 0.85, up), 0.7));
	if (look.y > 0.03) {
		vec2 flat_ = look.xz / (look.y + 0.16) * 2.4 + vec2(TIME * 0.006, TIME * 0.011);
		float thick = puff(flat_) * 0.55 + puff(flat_ * 2.3 + 7.0) * 0.3 + puff(flat_ * 5.1 + 3.0) * 0.15;
		color = mix(color, cloud, smoothstep(0.42, 0.78, thick) * cover * smoothstep(0.03, 0.3, look.y));
	}
	ALBEDO = color;
}
