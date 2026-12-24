shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Trenin altında kayan kar. Zemin mesh'i sabittir, yalnızca desen "travel" kadar kayar.

uniform float travel = 0.0;
uniform vec3 snow : source_color = vec3(0.60, 0.66, 0.76);
uniform vec3 ballast : source_color = vec3(0.26, 0.25, 0.25);

varying vec3 world;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(world.x, world.z - travel);
	float away = length(world.xz);
	float fine = hash(floor(p * 4.0));
	float coarse = hash(floor(p * vec2(0.5, 0.18)) + 7.0);
	float shade = 1.0 - fine * 0.16 * smoothstep(34.0, 8.0, away) - coarse * 0.2;
	float edge = abs(world.x) + (hash(floor(p * vec2(1.0, 2.0)) + 3.0) - 0.5) * 0.7;
	ALBEDO = mix(ballast, snow, smoothstep(1.3, 1.9, edge)) * shade;
}
