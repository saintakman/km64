shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
// Bütün kutu geometrinin tek malzemesi: renk köşeden, leke dokusu üç yönden gelir (UV: lekenin miktarı ve sıklığı). Aynı ağdaki farklı renkler böylece tek çizimdir.
// UV2 parçanın göründüğü uzaklık aralığıdır. Aralığın ucunda parça noktalarla (dither) eriyerek kaybolur ya da belirir.

uniform sampler2D grain : source_color, filter_nearest_mipmap, repeat_enable;
uniform bool whole = false;    // true: uzaklık parçaya değil nesnenin (ağacın) dibine ölçülür

varying vec3 spot;
varying vec3 facing;
varying float stain;
varying float fade_in;
varying float fade_out;

const float BAYER[16] = {
	0.031, 0.531, 0.156, 0.656, 0.781, 0.281, 0.906, 0.406,
	0.219, 0.719, 0.094, 0.594, 0.969, 0.469, 0.844, 0.344 };

void vertex() {
	vec3 at = whole ? NODE_POSITION_WORLD : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float away = distance(CAMERA_POSITION_WORLD, at);
	fade_in = UV2.x > 0.0 ? clamp((away - UV2.x + 2.0) * 0.25, 0.0, 1.0) : 1.0;
	fade_out = UV2.y > 0.0 ? clamp((away - UV2.y + 2.0) * 0.25, 0.0, 1.0) : 0.0;
	spot = VERTEX * UV.y * vec3(1.0, -1.0, 1.0);
	stain = UV.x;
	facing = abs(NORMAL);
	facing /= dot(facing, vec3(1.0));
	if (whole && (fade_in <= 0.0 || fade_out >= 1.0)) {
		VERTEX = vec3(0.0);    // bu düzeyde görünmeyen ağaç hiç boyanmaz
	}
}

void fragment() {
	if (fade_in < 1.0 || fade_out > 0.0) {
		float level = BAYER[int(mod(FRAGCOORD.x, 4.0)) + int(mod(FRAGCOORD.y, 4.0)) * 4];
		if (level >= fade_in || level < fade_out) {
			discard;
		}
	}
	vec3 shade = texture(grain, spot.xy).rgb * facing.z + texture(grain, spot.xz).rgb * facing.y + texture(grain, spot.zy * vec2(-1.0, 1.0)).rgb * facing.x;
	ALBEDO = mix(vec3(1.0), shade, stain) * COLOR.rgb;
	ROUGHNESS = 1.0;
}
