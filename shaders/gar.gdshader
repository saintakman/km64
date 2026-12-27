shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// Garın Blender parçaları. Köşe rengi: rgb = boya x ortam gölgesi (yarı değerde), a = doku sırası / 255.
// Yakında dokunun açıklığı kabartma sayılır: zemin ve taş gözün baktığı yere göre kayar (parallax), hepsinin pürüzü ışık alır. Uzakta hesaplanmaz.

uniform sampler2DArray layers : source_color, filter_linear_mipmap, repeat_enable;
uniform float reach = 0.0;             // 0'dan büyükse parça bu uzaklıkta eriyerek kaybolur

const float PLATFORM = 12.0;
const float RELIEF_FAR = 16.0;
// Dokuların sırası DKStationKit'teki gibidir: TAHTA, BOYALI, DEMIR, SIVA, TUGLA, DERI, YESIL, KARELI, CUVAL, KAR, PAS, EMAYE, PERON, SANDIK, KAGIT, CINKO, KUTUK, BETON, KOMUR, TAS, IGNE, HUSKABUGU
const float ROUGH[22] = { 0.9, 0.62, 0.42, 1.0, 0.95, 0.5, 0.6, 1.0, 1.0, 0.85, 0.78, 0.24, 1.0, 0.85, 1.0, 0.4, 0.95, 1.0, 0.55, 0.92, 1.0, 1.0 };
const float SHINE[22] = { 0.1, 0.35, 0.7, 0.0, 0.05, 0.4, 0.35, 0.0, 0.0, 0.2, 0.3, 0.7, 0.0, 0.15, 0.0, 0.7, 0.05, 0.0, 0.5, 0.1, 0.0, 0.0 };
const float BUMP[22] = { 0.5, 0.3, 0.3, 0.35, 0.9, 0.3, 0.3, 0.2, 0.7, 0.8, 0.6, 0.0, 0.9, 0.5, 0.0, 0.3, 0.8, 0.5, 1.0, 1.0, 0.3, 0.6 };
const float DEEP[22] = { 0.0, 0.0, 0.0, 0.0, 0.016, 0.0, 0.0, 0.0, 0.0, 0.022, 0.0, 0.0, 0.012, 0.0, 0.0, 0.0, 0.02, 0.0, 0.02, 0.025, 0.0, 0.0 };

const float BAYER[16] = {
	0.031, 0.531, 0.156, 0.656, 0.781, 0.281, 0.906, 0.406,
	0.219, 0.719, 0.094, 0.594, 0.969, 0.469, 0.844, 0.344 };

varying flat float layer;
varying float away;

float tall(vec2 at, vec2 dx, vec2 dy) {
	return dot(textureGrad(layers, vec3(at, layer), dx, dy).rgb, vec3(0.4, 0.4, 0.2));
}

void vertex() {
	layer = floor(COLOR.a * 255.0 + 0.5);
	away = distance(CAMERA_POSITION_WORLD, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	if (reach > 0.0) {
		float gone = clamp((away - reach * 0.86) / (reach * 0.14), 0.0, 1.0);
		if (BAYER[int(mod(FRAGCOORD.x, 4.0)) + int(mod(FRAGCOORD.y, 4.0)) * 4] < gone) {
			discard;
		}
	}
	int kind = int(layer);
	vec2 at = UV;
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	float near = smoothstep(RELIEF_FAR, RELIEF_FAR * 0.5, away);
	if (near > 0.0 && kind < 22 && BUMP[kind] > 0.0) {
		// Yüzeyin UV yönleri ekrandaki değişimden çıkarılır; ağda teğet tutulmaz
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		vec3 a = cross(py, NORMAL);
		vec3 b = cross(NORMAL, px);
		float turn = dot(px, a);
		if (abs(turn) > 1e-9) {
			vec3 along_u = (a * dx.x + b * dy.x) / turn;
			vec3 along_v = (a * dx.y + b * dy.y) / turn;
			if (DEEP[kind] > 0.0) {
				float facing = max(dot(NORMAL, VIEW), 0.18);
				vec2 slope = vec2(dot(along_u, VIEW), dot(along_v, VIEW)) / facing * DEEP[kind] * near;
				float level = 1.0;
				vec2 spot = at;
				for (int i = 0; i < 6; i++) {
					if (tall(spot, dx, dy) >= level) {
						break;
					}
					level -= 0.166;
					spot = at - slope * (1.0 - level);
				}
				at = spot;
			}
			const float STEP = 0.012;
			float here = tall(at, dx, dy);
			float over_u = tall(at + vec2(STEP, 0.0), dx, dy) - here;
			float over_v = tall(at + vec2(0.0, STEP), dx, dy) - here;
			NORMAL = normalize(NORMAL - (normalize(along_u) * over_u + normalize(along_v) * over_v) * BUMP[kind] * 3.2 * near);
		}
	}
	vec3 paint = textureGrad(layers, vec3(at, layer), dx, dy).rgb;
	if (layer == PLATFORM) {
		// Döşemenin tekrarı göze batmasın: ikinci, dönük ve büyük örnekle karışır
		vec2 turned = mat2(vec2(0.31, 0.19), vec2(-0.19, 0.31)) * UV;
		float patch_ = texture(layers, vec3(turned * 0.4, 9.0)).b * 3.0 - 1.6;
		paint = mix(paint, texture(layers, vec3(turned.yx * 2.2, layer)).rgb, clamp(patch_, 0.0, 1.0));
		paint = mix(paint, vec3(0.3, 0.32, 0.37), 0.3);
	}
	ALBEDO = paint * COLOR.rgb * 2.0;
	ROUGHNESS = kind < 22 ? ROUGH[kind] : 1.0;
	SPECULAR = kind < 22 ? SHINE[kind] : 0.0;
	if (layer == PLATFORM) {
		// Karın açılmış yerleri ıslaktır, lambayı yansıtır
		float wet = 1.0 - smoothstep(0.03, 0.22, paint.g);
		ROUGHNESS = mix(1.0, 0.34, wet);
		SPECULAR = 0.6 * wet;
	}
}
