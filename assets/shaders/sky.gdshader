// Himmel der Landzunge: Verlauf Zenit/Horizont/Boden, Sonnen- bzw. Mondscheibe mit Hof,
// Wolkendecke (fbm auf einer Ebene ueber der Welt), Gottstrahlen in den Wolkenluecken um die Sonne.
// Farben + Bedeckung setzt DayNightCycle; die Wolken nehmen Farbe und Staerke vom Licht (Sonne mittags weiss, abends rot, nachts Mond).
shader_type sky;
render_mode use_debanding;

uniform vec3 top_color : source_color = vec3(0.17, 0.25, 0.4);
uniform vec3 horizon_color : source_color = vec3(0.68, 0.66, 0.62);
uniform vec3 ground_color : source_color = vec3(0.1, 0.1, 0.12);
// Kleiner = Horizont-Band schmaler, Zenit-Farbe reicht tiefer.
uniform float curve : hint_range(0.05, 1.0) = 0.35;
uniform float sun_disc : hint_range(0.99, 1.0) = 0.9993;
uniform float sun_halo = 10.0;
uniform float halo_strength = 0.45;
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.45;
uniform float cloud_scale = 0.7;
// Helligkeit der Wolken-Unterseite relativ zum Himmel (dunkel = schwere, gotische Wolken).
uniform float cloud_shade = 0.45;
uniform vec2 cloud_offset = vec2(0.0);
// Gottstrahlen: Staerke, Streifen je Umlauf um die Sonne, Buendelung zur Sonne hin.
uniform float ray_strength = 0.22;
uniform float ray_count = 46.0;
uniform float ray_focus = 9.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

vec3 gradient(float h) {
	vec3 col = mix(horizon_color, top_color, pow(clamp(h, 0.0, 1.0), curve));
	return mix(col, ground_color, smoothstep(0.0, 0.2, -h));
}

// Radiale Streifen um die Sonne (Winkel um die Sonnenachse -> Rauschen); die Naht liegt unter der Sonne.
float sun_rays(vec3 d, vec3 sun) {
	vec3 u = normalize(cross(sun, vec3(0.0, 1.0, 0.0)));
	vec3 v = cross(u, sun);
	float ang = atan(dot(d, u), dot(d, v));
	float streak = noise(vec2(ang * ray_count, 0.0)) * noise(vec2(ang * ray_count * 0.37, 5.0));
	return smoothstep(0.2, 0.6, streak);
}

void sky() {
	vec3 d = EYEDIR;
	vec3 col = gradient(d.y);
	vec3 light = LIGHT0_ENABLED ? LIGHT0_COLOR * LIGHT0_ENERGY : vec3(0.0);
	float toward = LIGHT0_ENABLED ? max(dot(d, LIGHT0_DIRECTION), 0.0) : 0.0;
	float above = smoothstep(-0.05, 0.02, d.y);
	col += light * pow(toward, sun_halo) * halo_strength * above;
	col += light * smoothstep(sun_disc, sun_disc + 0.0003, toward) * 12.0 * above;
	if (d.y > 0.0) {
		// Projektion auf eine Wolkenebene: zum Horizont hin werden die Wolken flach und klein.
		vec2 uv = d.xz / (d.y + 0.1) * cloud_scale + cloud_offset;
		float shape = fbm(uv);
		// fbm liegt meist zwischen 0.25 und 0.75: Bedeckung verschiebt die Schwelle darin.
		float edge = mix(0.72, 0.3, cloud_cover);
		float cover = smoothstep(edge, edge + 0.18, shape);
		cover *= smoothstep(0.0, 0.12, d.y);
		float thick = fbm(uv * 2.3 + 4.0);
		vec3 base = mix(top_color, horizon_color, 0.6) * cloud_shade;
		vec3 lit = base + light * (0.22 + pow(toward, 4.0) * 0.9) * (1.1 - thick);
		col = mix(col, lit, cover * 0.9);
		// Strahlen nur bei Bewoelkung und nur dort, wo das Licht durch eine Luecke faellt.
		if (LIGHT0_ENABLED) {
			// fleckig: nicht jeder Strahl kommt ganz durch die Wolken
			float rays = sun_rays(d, LIGHT0_DIRECTION) * pow(toward, ray_focus) * (1.0 - cover) * smoothstep(0.3, 0.7, fbm(uv * 0.6 + 2.0));
			col += light * rays * ray_strength * smoothstep(0.3, 0.6, cloud_cover);
		}
	}
	COLOR = col;
}
