shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Perde kumaşı. Ağ düz bir ızgaradır (UV: enine, aşağı); kıvrımı ve sallanışı burada verilir. Kumaşın boyu değişmez:
// kanat toplandıkça aynı kumaş daha derin kıvrılır. sway, DKCurtain'in hesapladığı sallanmadır (metre).

uniform sampler2D sway : filter_linear, repeat_disable;
uniform vec2 span = vec2(0.0, 1.0);    // kanadın o anki iki ucu, ray boyunca
uniform float cloth = 1.3;             // kumaşın gerçek eni
uniform float drop = 1.0;
uniform float pleats = 6.0;
uniform float deepest = 0.05;          // kıvrımın en çok derinliği
uniform vec3 color : source_color = vec3(0.4, 0.15, 0.12);
uniform vec3 band : source_color = vec3(0.7, 0.55, 0.3);
uniform float band_at = 2.0;           // eteğe yakın şerit, 1'den büyükse yok

varying float fold;

vec3 place(vec2 uv) {
	float wide = max(span.y - span.x, 0.02);
	float k = 6.28318 * pleats / wide;
	float depth = min(2.0 / k * sqrt(max(cloth / wide - 1.0, 0.0)), deepest);
	// Kıvrımlar tepede sık ve düzgün, etekte biraz açık ve kaymış
	float phase = 6.28318 * pleats * uv.x + sin(uv.x * 9.0) * 0.5 * uv.y;
	float z = sin(phase) * depth * mix(0.7, 1.1, uv.y) + sin(phase * 0.5 + 1.0) * depth * 0.25 * uv.y;
	vec2 moved = texture(sway, uv).rg;
	return vec3(mix(span.x, span.y, uv.x) + moved.g, -uv.y * drop, z + moved.r);
}

void vertex() {
	const float NUDGE = 0.004;
	vec3 here = place(UV);
	vec3 along = place(UV + vec2(NUDGE, 0.0)) - place(UV - vec2(NUDGE, 0.0));
	vec3 down = place(UV + vec2(0.0, NUDGE * 4.0)) - place(UV - vec2(0.0, NUDGE * 4.0));
	VERTEX = here;
	NORMAL = normalize(cross(down, along));
	fold = here.z;
}

void fragment() {
	float weave = 0.94 + 0.06 * sin(UV.y * drop * 900.0) * sin(UV.x * cloth * 900.0);
	float crease = clamp(0.86 + fold * 5.0 * (FRONT_FACING ? 1.0 : -1.0), 0.62, 1.12);
	float trim = step(band_at, UV.y) * step(UV.y, band_at + 0.05);
	ALBEDO = mix(color, band, trim) * weave * crease;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 1.0;
	BACKLIGHT = color * 0.25;
}
