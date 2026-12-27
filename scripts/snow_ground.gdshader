shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Trenin altında kayan kar. Zemin mesh'i sabittir, desen ve tümsekler "travel" kadar kayar.
// Tümseklerin yüksekliği DKSnowField.height() ile aynıdır: ağaçlar ve yürünen zemin oradan hesaplanır. Birini değiştiren ötekini de değiştirir.

uniform float travel = 0.0;
uniform float swell = 0.0;             // 1: tümsekli arazi, 0: düz (vadi tabanı)
uniform vec4 flats[12];                // düz kalan yerler: x = dünyadaki z, y = yarı boyu
uniform int flat_count = 0;
uniform vec3 snow : source_color = vec3(0.60, 0.66, 0.76);
uniform vec3 ballast : source_color = vec3(0.26, 0.25, 0.25);

const float ROUND = 0.00157079632679;  // TAU / 4000

varying vec3 world;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

// Karşılıklı köşeler arasında yumuşak geçer: iri lekelerin kenarı çizgi gibi görünmez
float puff(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = p - cell;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

float height(float x, float z, float keep) {
	float side = abs(x);
	float track = z - travel;
	float small = 0.5 + 0.25 * sin(track * ROUND * 290.0 + x * 0.37) + 0.25 * sin(track * ROUND * 170.0 - x * 0.21 + 1.3);
	float large = 0.5 + 0.3 * sin(track * ROUND * 47.0 + x * 0.05) + 0.2 * sin(track * ROUND * 81.0 - x * 0.034 + 2.1);
	return keep * (small * 0.34 * smoothstep(4.8, 13.0, side) + large * 3.2 * smoothstep(16.0, 95.0, side));
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (swell > 0.0) {
		float keep = swell;
		for (int i = 0; i < flat_count; i++) {
			keep *= smoothstep(flats[i].y, flats[i].y + 34.0, abs(world.z - flats[i].x));
		}
		float here = height(world.x, world.z, keep);
		VERTEX.y += here;
		vec3 up = vec3(here - height(world.x + 0.8, world.z, keep), 0.8, here - height(world.x, world.z + 0.8, keep));
		NORMAL = normalize(up);
	}
}

void fragment() {
	vec2 p = vec2(world.x, world.z - travel);
	float away = length(world.xz);
	float fine = hash(floor(p * 4.0));
	float coarse = puff(p * vec2(0.5, 0.18) + 7.0);
	float shade = 1.0 - fine * 0.16 * smoothstep(34.0, 8.0, away) - coarse * 0.2 * smoothstep(120.0, 20.0, away);
	float edge = abs(world.x) + (hash(floor(p * vec2(1.0, 2.0)) + 3.0) - 0.5) * 0.7;
	ALBEDO = mix(ballast, snow, smoothstep(1.3, 1.9, edge)) * shade;
}
