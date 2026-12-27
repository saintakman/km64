shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx, shadows_disabled;
// Üst kat pencereleri: camın arkasında resimden bir oda. Baktığın yere göre kayar, uzaktan küçük resme (mipmap) düşer.
// COLOR.r = oda, COLOR.g = tohum, COLOR.b = ışığı açık mı

uniform sampler2D rooms : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float night = 1.0;

const float GRID = 4.0;
const vec2 SEEN = vec2(0.56, 0.72);      // odanın camdan görünen parçası

varying vec3 right;
varying vec3 out_;

void vertex() {
	out_ = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	right = normalize(cross(vec3(0.0, 1.0, 0.0), out_));
}

void fragment() {
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float seed = COLOR.g;
	float lit = step(0.5, COLOR.b);
	float index = floor(COLOR.r * 255.0 + 0.5);
	vec2 cell = vec2(mod(index, GRID), floor(index / GRID));
	// Arka duvar camdan içeride durur
	vec2 slide = vec2(dot(eye, right), -eye.y) / max(dot(eye, out_), 0.2) * 0.42;
	vec2 at = (UV - 0.5) * SEEN + 0.5 - slide * vec2(1.0, 0.7);
	vec2 inside = clamp(at, 0.02, 0.98);
	float beyond = clamp(length(at - inside) * 3.0, 0.0, 1.0);
	vec2 spot = (cell + inside) / GRID;
	vec3 room = textureGrad(rooms, spot, dFdx(UV) * SEEN / GRID, dFdy(UV) * SEEN / GRID).rgb;
	room *= 1.0 - beyond * 0.55;
	// Kimi evde lamba daha sarı, kimi evde televizyon titrer, kimi evde biri camın önünden geçer
	vec3 lamp = mix(vec3(1.0, 0.72, 0.4), vec3(1.0, 0.86, 0.62), fract(seed * 7.3));
	float strength = 1.0;
	if (seed > 0.86) {
		lamp = vec3(0.42, 0.56, 0.95);
		strength = 0.62 + 0.3 * sin(floor(TIME * 7.0) * 12.9 + seed * 90.0) * sin(floor(TIME * 3.0) * 4.1);
	} else if (seed > 0.6) {
		float walk = fract(TIME * 0.018 + seed * 13.0) * 9.0 - 4.0;
		vec2 body = (UV - vec2(walk + slide.x * 0.6, 0.72)) * vec2(1.0, 1.4);
		float shade = min(length(body * vec2(1.25, 0.62)) - 0.24, length(body + vec2(0.0, 0.48)) - 0.11);
		room *= smoothstep(-0.02, 0.03, shade) * 0.86 + 0.14;
	}
	// Perde camın hemen arkasındadır
	float open = 0.2 + 0.16 * fract(seed * 23.0);
	float side = min(UV.x, 1.0 - UV.x);
	float fold = 0.82 + 0.18 * sin(UV.x * 70.0 + seed * 20.0);
	vec3 cloth = mix(vec3(0.62, 0.5, 0.36), vec3(0.5, 0.32, 0.28), step(0.5, fract(seed * 41.0))) * fold;
	float drawn = step(side, open * (0.55 + 0.25 * UV.y)) * step(0.3, fract(seed * 5.7));
	vec3 view_ = mix(room, cloth, drawn);
	vec3 on = view_ * lamp * 1.35 * strength;
	vec3 off = view_ * vec3(0.05, 0.06, 0.085);
	vec3 day = view_ * mix(vec3(0.2, 0.22, 0.25), vec3(0.34, 0.32, 0.3), lit);
	ALBEDO = vec3(0.02);
	EMISSION = mix(day, mix(off, on, lit), night);
	// Cam göğü yansıtır
	float edge = pow(1.0 - clamp(dot(eye, out_), 0.0, 1.0), 3.0);
	EMISSION += mix(vec3(0.42, 0.45, 0.49), vec3(0.03, 0.04, 0.06), night) * (0.12 + edge * 0.6);
	ROUGHNESS = 0.25;
	SPECULAR = 0.5;
}
