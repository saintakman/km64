shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Kar bütünüyle ekran kartında yağar: her tane kameranın çevresindeki kutuda sarılır. UV2 = köşe, COLOR = tohum.
// Garda room sabittir; hatta (line = true) trenin yanındaki kar "drift" kadar geriye savrulur.

uniform vec3 room = vec3(18.0, 9.0, 26.0);
uniform vec3 wind = vec3(-0.5, -1.05, 0.35);
uniform vec3 drift = vec3(0.0);                      // birikmiş yol; hız değişince taneler sıçramaz
uniform float streak = 0.0;                          // hızlanınca tanenin uzaması (m)
uniform bool line = false;
uniform vec4 roof = vec4(4.2, 9.4, -8.0, 16.0);     // sundurma: x0, x1, z0, z1
uniform vec3 lamp_color = vec3(1.0, 0.62, 0.3);
uniform vec3 base = vec3(0.5, 0.56, 0.68);
uniform float lamps[8];
uniform bool night = true;
uniform float street = 1000.0;                       // binanın arkasında kasaba varsa sokağın başladığı x

varying vec3 glow;
varying vec2 at;
varying float solid;

void vertex() {
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 p = COLOR.rgb * room + (line ? drift * (0.8 + COLOR.a * 0.4) : wind * (0.7 + COLOR.a * 0.6) * TIME);
	p.x += sin(TIME * 0.9 + COLOR.a * 40.0) * 0.3;
	p = mod(p - eye, room) - room * 0.5 + eye;
	float size = mix(0.011, 0.026, COLOR.a);
	bool hidden;
	if (line) {
		hidden = abs(p.x) < 1.85 && p.y < 3.2 || p.y < -1.15;
	} else {
		bool under = p.x > roof.x && p.x < roof.y && p.z > roof.z && p.z < roof.w && p.y < 3.4;
		bool out_back = p.x > street;
		hidden = under || (p.x > 9.4 && !out_back) || (abs(p.x) < 1.75 && p.y < 4.2) || p.y < (out_back ? -1.15 : -0.25);
	}
	// Yüze gelen tane yaklaştıkça saydamlaşır, kutunun ucundaki de öyle: hiçbiri birden kaybolmaz
	float away = distance(p, eye);
	vec3 rim = abs(p - eye) / (room * 0.5);
	solid = smoothstep(0.3, 2.4, away) * (1.0 - smoothstep(0.8, 1.0, max(rim.x, max(rim.y, rim.z))));
	if (hidden || solid <= 0.0) {
		size = 0.0;
	}
	float lit = 0.0;
	for (int i = 0; i < 8; i++) {
		float far_ = distance(p, vec3(5.75, 3.4, lamps[i]));
		lit += 1.0 / (1.0 + far_ * far_ * 0.5);
	}
	glow = night ? base * 0.42 + lamp_color * min(lit * 1.3, 0.9) : vec3(0.78, 0.8, 0.84);
	at = UV2;
	vec3 here = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz + vec3(UV2 * size, 0.0);
	here += (MODELVIEW_MATRIX * vec4(0.0, 0.0, streak * UV2.y * step(0.0001, size), 0.0)).xyz;
	VERTEX = (inverse(MODELVIEW_MATRIX) * vec4(here, 1.0)).xyz;
}

void fragment() {
	float edge = dot(at, at);
	if (edge > 1.0) {
		discard;
	}
	ALBEDO = glow;
	ALPHA = solid * smoothstep(1.0, 0.55, edge);
}
