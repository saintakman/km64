shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Duvar dibine savrulmuş kar. COLOR.a = kenara yakınlık: kenarda kar tane tane seyrelir, altındaki zemin ve duvar görünür.

varying vec3 spot;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float puff(vec2 p) {
	vec2 c = floor(p);
	vec2 f = p - c;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(vec3(c, 1.0)), hash(vec3(c + vec2(1.0, 0.0), 1.0)), f.x), mix(hash(vec3(c + vec2(0.0, 1.0), 1.0)), hash(vec3(c + vec2(1.0, 1.0), 1.0)), f.x), f.y);
}

void vertex() {
	spot = VERTEX;
}

void fragment() {
	float grain = hash(floor(spot * 40.0) + 5.0);
	float patch_ = puff(spot.xz * 3.1 + spot.y * 2.0);
	if (COLOR.a < grain * 0.55 + patch_ * 0.4 + 0.03) {
		discard;
	}
	ALBEDO = COLOR.rgb * (0.9 + 0.1 * grain) * (0.93 + 0.07 * patch_);
	ROUGHNESS = 1.0;
}
