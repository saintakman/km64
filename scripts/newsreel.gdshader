shader_type canvas_item;
// Açılış filmi eski bir tüplü televizyonda oynar. look 0: karlanma, 1: memurun evi (solgun, soğuk), 2: devletin filmi (fazla parlak renkler), 3: gerçek (gri).
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float clock = 0.0;
uniform float cut = 0.0;          // çekim değişince kısa kayma
uniform float noise = 0.0;        // 1: yalnızca karlanma
uniform float opening = 1.0;      // tüp ısınırken görüntü ince bir çizgiden açılır
uniform int look = 1;

const vec4 GLASS = vec4(0.125, 0.0, 0.875, 1.0);    // 4:3 ekranın yeri

float hash(vec2 p) {
	return fract(sin(dot(mod(p, 977.0), vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 tube = (UV - GLASS.xy) / (GLASS.zw - GLASS.xy) * 2.0 - 1.0;
	// Camın bombesi ve yuvarlak köşeleri
	vec2 bent = tube * (1.0 + 0.035 * dot(tube.yx, tube.yx));
	vec2 corner = max(abs(bent) - vec2(0.88, 0.86), 0.0) / vec2(0.105, 0.125);
	float inside = 1.0 - smoothstep(0.85, 1.0, length(corner));
	float slot = max(opening, 0.004);
	inside *= 1.0 - smoothstep(slot, slot + 0.02, abs(tube.y));

	float frame = floor(clock * 24.0);
	vec2 at = mix(GLASS.xy, GLASS.zw, bent * 0.5 + 0.5);
	at.x += (hash(vec2(floor(UV.y * 90.0), frame)) - 0.5) * (0.012 * cut + 0.03 * noise * (1.0 - noise));
	at.y += cut * 0.03;
	vec3 color = texture(screen, vec2(at.x, 1.0 - (1.0 - SCREEN_UV.y) + (at.y - UV.y))).rgb;
	float grey = dot(color, vec3(0.3, 0.55, 0.15));
	if (look == 1) {
		color = mix(vec3(grey), color, 0.62) * vec3(0.98, 1.0, 1.05);
		color = pow(color * 1.25, vec3(0.74));
	} else if (look == 2) {
		color = mix(vec3(grey), color, 1.28);
		color = mix(color, smoothstep(vec3(-0.04), vec3(1.02), color), 0.5) * vec3(1.05, 1.01, 0.93);
	} else {
		color = mix(vec3(grey), color, 0.4);
	}
	// Karlanma: iri, yumuşak taneler ve yavaşça kayan koyu bant
	vec2 cell = floor(UV * vec2(300.0, 170.0));
	float snow = hash(cell + frame * 3.7);
	snow = mix(0.12, 0.8, snow * snow) * (0.75 + 0.25 * sin(UV.y * 9.0 - clock * 5.0));
	color = mix(color, vec3(snow) * vec3(0.92, 0.97, 1.05), noise);
	color += (hash(cell + frame) - 0.5) * 0.045;
	color *= 0.93 + 0.07 * sin(UV.y * 360.0 * 3.14159);
	color *= 1.0 - 0.32 * dot(tube, tube) * 0.5;
	color += cut * 0.12;
	COLOR = vec4(color * inside, 1.0);
}
