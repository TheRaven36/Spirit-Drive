// Wasser (Meer, Fluss, Sumpf, Wasserfall): Wellen-Normalen aus Rauschen, die mit der Stroemung (flow)
// wandern; Schaum als atmender Saum an den Kanten (Ufer, Brandung an der Felswand) und als Wasserlinie an
// Felsen und Staemmen (Tiefe der Szene unter der Oberflaeche, unabhaengig vom Blickwinkel); foam_base =
// Grund-Schaum in Stroemungsrichtung gestreckt, zerfranste Seiten (Wasserfall); soft_sides = Band ohne
// Saum, Raender weich ausgeblendet (Fluss: die Uferlinie macht das Gelaende). Style-Regeln: gedaempft,
// aber lesbar – Ufer, Hindernisse und Fliessrichtung auf einen Blick.
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque;

uniform vec4 water_color : source_color = vec4(0.06, 0.14, 0.17, 0.82);
uniform vec3 foam_color : source_color = vec3(0.78, 0.83, 0.86);
// Flaeche in m (UV 0..1 -> m) und Stroemung in m/s entlang UV.
uniform vec2 size_m = vec2(10.0, 10.0);
uniform vec2 flow = vec2(0.0);
uniform float wave_size = 8.0;
uniform float wave_strength : hint_range(0.0, 1.0) = 0.3;
// Schaumsaum an den Kanten (m); Wasserlinie: Szene hoechstens so tief unter der Oberflaeche (m, kleiner
// als die Wassertiefe, sonst schaeumt der Boden).
uniform float shore_foam = 1.6;
uniform float contact_foam = 0.3;
uniform float foam_base : hint_range(0.0, 1.0) = 0.0;
uniform float soft_sides : hint_range(0.0, 1.0) = 0.0;
// Breite (m) der weichen Ausblendung bei soft_sides.
uniform float side_fade = 4.0;
// Anteil am Ende des Bands (UV.y -> 1), ueber den es sich aufloest (Wasserfall, der im Wind verweht).
uniform float fade_end : hint_range(0.0, 1.0) = 0.0;
// Tiefen-Verlauf: im Flachen tuerkis und klarer, ab depth_fade (m) die volle Wasserfarbe (0 = aus).
uniform vec3 shallow_color : source_color = vec3(0.12, 0.36, 0.36);
uniform float depth_fade = 0.0;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;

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

float waves(vec2 q) {
	return noise(q) * 0.6 + noise(q * 2.3 + 7.1) * 0.4;
}

// Wie tief (m, senkrecht) liegt die sichtbare Szene unter der Wasseroberflaeche? Boden = Wassertiefe,
// Felsen/Staemme nahe der Wasserlinie ~ 0.
float depth_below(vec2 screen_uv, vec3 vertex, mat4 inv_projection, mat4 inv_view) {
	float depth = texture(depth_tex, screen_uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(screen_uv, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(screen_uv * 2.0 - 1.0, depth);
#endif
	vec4 scene = inv_projection * vec4(ndc, 1.0);
	return (inv_view * vec4(vertex, 1.0)).y - (inv_view * vec4(scene.xyz / scene.w, 1.0)).y;
}

void fragment() {
	// Muster wandert mit der Stroemung, kraeuselt leicht auch bei stehendem Wasser.
	vec2 p = UV * size_m - flow * TIME;
	vec2 q = p / wave_size + vec2(0.05, 0.03) * TIME;
	float h = waves(q);
	vec2 grad = vec2(waves(q + vec2(0.05, 0.0)) - h, waves(q + vec2(0.0, 0.05)) - h) / 0.05;
	NORMAL_MAP = vec3(clamp(-grad * wave_strength * 0.5, -1.0, 1.0) * 0.5 + 0.5, 1.0);

	float grain = noise(p * 0.8);
	float side = min(UV.x, 1.0 - UV.x) * size_m.x;
	float edge = min(side, min(UV.y, 1.0 - UV.y) * size_m.y);
	// Saum atmet mit der Zeit vor und zurueck (Brandung, Uferwellen).
	float surf = 0.5 + 0.5 * sin(TIME * 1.3 - edge * 0.7 + grain * 5.0);
	float foam = smoothstep(shore_foam, shore_foam * 0.2, edge - grain * shore_foam * 0.6) * mix(0.45, 0.9, surf)
			* (1.0 - soft_sides);
	// Wasserlinie nur auf liegenden Flaechen (am Wasserfall laege die Wand direkt dahinter).
	float level = step(0.5, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	float below = depth_below(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
	float contact = smoothstep(contact_foam, contact_foam * 0.3, below);
	float deep = depth_fade > 0.0 ? smoothstep(0.0, depth_fade, below) : 1.0;
	// Wasserlinie in weichen, unregelmaessigen Flecken (keine durchgezogene oder gestrichelte Linie).
	float patches = smoothstep(0.35, 0.75, noise(p * 0.15 + grain));
	foam = max(foam, contact * level * patches * 0.75);
	vec2 stretch = abs(flow.x) > abs(flow.y) ? vec2(0.12, 0.5) : vec2(0.5, 0.12);
	foam = max(foam, foam_base * mix(0.3, 1.0, smoothstep(0.3, 0.7, noise(p * stretch))));
	// Steiles Wasser (Wasserfall-Stueck eines Flussbands) schaeumt von selbst.
	float steep = 1.0 - abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	foam = max(foam, smoothstep(0.3, 0.7, steep) * mix(0.5, 1.0, noise(p * stretch)));

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(mix(shallow_color, water_color.rgb, deep), foam_color, foam);
	ALPHA = mix(clamp(water_color.a * mix(0.7, 1.0, deep) + fresnel * 0.15, 0.0, 1.0), 1.0, foam);
	// Wasserfall: zerfranste Seiten statt gerader Kanten; Fluss: Raender weich ausblenden.
	ALPHA *= mix(1.0, smoothstep(0.0, shore_foam, side - grain * shore_foam), foam_base);
	ALPHA *= mix(1.0, smoothstep(0.0, side_fade, edge - grain * side_fade * 0.5), soft_sides);
	if (fade_end > 0.0) {
		ALPHA *= 1.0 - smoothstep(1.0 - fade_end, 1.0, UV.y + (grain - 0.5) * fade_end * 0.6);
	}
	ROUGHNESS = mix(0.06, 0.85, foam);
	METALLIC = mix(0.2, 0.0, foam);
	// Wasserfall-Gischt leuchtet leicht (Blickfang auch an der schattigen Wand).
	EMISSION = foam_color * foam * foam_base * 0.3;
}
