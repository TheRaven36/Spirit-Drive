// Terrain der Insel: hebt die Gitter-Kacheln auf die gebackenen Hoehen (height_map, Texel ueber die
// Weltposition; mask_map: R = nass, G = Wueste) und faerbt nach Hang und Hoehe. Style-Regeln: gedaempfte Welt – Moos/Gras auf
// Flaechen, Erdflecken, Fels an Haengen (Rauschen auf die Wandflaeche projiziert -> keine gezogenen
// Streifen; unregelmaessige, verzogene Schichten), nasser Kies/Schlamm am Fluss, Sand am Meer, Schlamm im
// Sumpf; unter Wasser dunkler; Schnee nur am Schneegipfel (snow_peak). Keine Texturen: Rauschen im Weltraum, Relief per Bump (nah), Rim-Light.
shader_type spatial;

uniform sampler2D height_map : filter_nearest, repeat_disable;
// Groesse des Gelaende-Rechtecks (m, x/z).
uniform sampler2D mask_map : filter_nearest, repeat_disable;
// Welt-x/z des Texels (0, 0) und Texelabstand (m): Kacheln lesen ihre Hoehen ueber die Weltposition.
uniform vec2 map_origin = vec2(0.0);
uniform float map_step = 4.0;
uniform vec3 grass_color : source_color = vec3(0.25, 0.28, 0.2);
uniform vec3 earth_color : source_color = vec3(0.3, 0.27, 0.22);
uniform vec3 rock_color : source_color = vec3(0.33, 0.31, 0.29);
uniform vec3 sand_color : source_color = vec3(0.5, 0.47, 0.4);
uniform vec3 mud_color : source_color = vec3(0.2, 0.21, 0.17);
// Wueste (B-Kanal der Hoehenkarte): warmer Sand mit feinen Windrippeln.
uniform vec3 dune_color : source_color = vec3(0.6, 0.49, 0.34);
uniform vec3 steppe_color : source_color = vec3(0.4, 0.37, 0.25);
// Schnee: Gipfel-Mitte xz, Radius (m), Schneegrenze (Welt-Hoehe); Radius 0 = aus.
uniform vec3 moss_color : source_color = vec3(0.19, 0.25, 0.14);
// Grossflaechige Farbvariation (warm/kuehl) gegen gleichfoermige Flaechen ueber Kilometer.
uniform float macro_tint : hint_range(0.0, 0.3) = 0.09;
uniform vec4 snow_peak = vec4(0.0);
uniform vec3 snow_color : source_color = vec3(0.88, 0.9, 0.95);
uniform float rim_amount : hint_range(0.0, 1.0) = 0.2;
// Relief (m) von Fels und Boden, ausgeblendet zwischen detail_range.x und .y (m) gegen Flimmern.
uniform float rock_bump = 0.9;
uniform float ground_bump = 0.06;
uniform vec2 detail_range = vec2(40.0, 160.0);

varying vec3 world_pos;
varying vec3 world_normal;
varying float wet;
varying float desert;

float h_at(ivec2 c) {
	ivec2 s = textureSize(height_map, 0);
	return texelFetch(height_map, clamp(c, ivec2(0), s - 1), 0).r;
}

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
	return noise(p) * 0.55 + noise(p * 2.1) * 0.3 + noise(p * 4.3) * 0.15;
}

void vertex() {
	vec2 wxz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	ivec2 c = ivec2(round((wxz - map_origin) / map_step));
	VERTEX.y = h_at(c);
	float spacing = map_step;
	float dx = h_at(c + ivec2(1, 0)) - h_at(c - ivec2(1, 0));
	float dz = h_at(c + ivec2(0, 1)) - h_at(c - ivec2(0, 1));
	NORMAL = normalize(vec3(-dx, 2.0 * spacing, -dz));
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
	vec4 mask = texelFetch(mask_map, clamp(c, ivec2(0), textureSize(mask_map, 0) - 1), 0);
	wet = mask.r;
	desert = mask.g;
}

// Fels-Rauschen auf der Wandflaeche (triplanar): an Klippen nicht von oben gezogen.
float rock_noise(vec3 p, vec3 n) {
	vec3 w = abs(n) / (abs(n.x) + abs(n.y) + abs(n.z));
	return fbm(p.zy * 0.3) * w.x + fbm(p.xz * 0.3) * w.y + fbm(p.xy * 0.3) * w.z;
}

// Normale aus einer Hoehe h (Bildschirm-Ableitungen, View-Space): Relief ohne Geometrie.
vec3 bump(vec3 n, vec3 pos, float h) {
	vec3 dpdx = dFdx(pos);
	vec3 dpdy = dFdy(pos);
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	return normalize(abs(det) * n - grad);
}

void fragment() {
	vec3 n = normalize(world_normal);
	float slope = 1.0 - n.y;
	float near = 1.0 - smoothstep(detail_range.x, detail_range.y, length(VERTEX));
	float broad = fbm(world_pos.xz * 0.04);
	float fine = fbm(world_pos.xz * 0.35);
	float grain = noise(world_pos.xz * 2.2);
	vec3 col = mix(grass_color, earth_color, smoothstep(0.45, 0.7, broad));
	col *= mix(0.85, 1.08, fine) * mix(1.0, mix(0.82, 1.1, grain), near);
	// Fels an Haengen: Rauschen auf der Wand + Schichten, die mit dem Fels wellen (keine Linien).
	float rn = rock_noise(world_pos, n);
	float rock = smoothstep(0.27, 0.38, slope + (fine - 0.5) * 0.1);
	float layer = noise(vec2(world_pos.y * 0.45 + rn * 2.5, (world_pos.x + world_pos.z) * 0.015));
	vec3 rock_col = rock_color * mix(0.68, 1.12, rn) * mix(0.86, 1.04, layer);
	col = mix(col, rock_col, rock);
	// Moos auf flacheren Felsbaendern (nicht in der Wueste).
	float moss = rock * smoothstep(0.5, 0.72, n.y + (rn - 0.5) * 0.3) * smoothstep(0.4, 0.65, fine);
	col = mix(col, moss_color * mix(0.85, 1.15, grain), moss * (1.0 - desert));
	float macro = fbm(world_pos.xz * 0.004 + 3.0);
	col *= mix(vec3(1.0 + macro_tint, 1.0, 1.0 - macro_tint), vec3(1.0 - macro_tint, 1.0, 1.0 + macro_tint * 0.5), macro);
	// Wueste: Sand statt Gras, Rippel quer zum Wind, an steilen Duenenflanken heller.
	float ripple = sin(dot(world_pos.xz, vec2(0.8, 0.6)) * 1.6 + fine * 6.0) * 0.5 + 0.5;
	vec3 dune = dune_color * mix(0.9, 1.06, broad) * mix(0.94, 1.04, ripple * near);
	// Uebergang: erst trockenes Steppengras, dann offener Sand (kein aufgeklebter Fleck).
	col = mix(col, steppe_color * mix(0.85, 1.1, fine), smoothstep(0.0, 0.45, desert) * (1.0 - rock));
	col = mix(col, dune, smoothstep(0.3, 0.85, desert + (fine - 0.5) * 0.3) * (1.0 - rock * 0.6));
	// Flussufer: nasser Kies/Schlamm, im Bett dunkler.
	vec3 bank = mix(sand_color * 0.8, mud_color, smoothstep(0.4, 0.65, broad));
	col = mix(col, bank * mix(1.0, 0.65, smoothstep(0.7, 1.0, wet)), wet * (1.0 - rock * 0.5));
	// Ufer: Sand am Meer, Schlamm im Sumpf (flach, knapp ueber dem Meer).
	float shore = 1.0 - smoothstep(1.2, 3.2, world_pos.y + (fine - 0.5) * 1.5);
	col = mix(col, mix(sand_color, mud_color, smoothstep(0.42, 0.6, broad)), shore * (1.0 - rock));
	// Schnee am Gipfel oberhalb der verrauschten Grenze; nur die steilsten Grate bleiben Fels.
	float near_peak = 1.0 - smoothstep(snow_peak.z * 0.8, snow_peak.z, distance(world_pos.xz, snow_peak.xy));
	float snow_y = smoothstep(snow_peak.w - 15.0, snow_peak.w + 15.0, world_pos.y + (broad - 0.5) * 60.0);
	float snow = near_peak * snow_y * smoothstep(0.12, 0.35, n.y + snow_y * 0.1);
	col = mix(col, snow_color * mix(0.92, 1.03, fine), snow);
	col *= mix(0.5, 1.0, smoothstep(-8.0, 0.0, world_pos.y));
	ALBEDO = col;
	NORMAL = bump(NORMAL, VERTEX, (rn * rock * rock_bump + grain * ground_bump) * near);
	ROUGHNESS = mix(0.95, 0.75, wet);
	RIM = rim_amount;
	RIM_TINT = 0.4;
}
