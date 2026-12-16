// Terrain der Landzunge: hebt das Gitter (ein Vertex je Texel) auf die gebackenen Hoehen (height_map, Float)
// und faerbt nach Hang und Hoehe. Style-Regeln: gedaempfte Welt – Moos/Gras auf Flaechen, Erdflecken,
// Fels an Haengen mit Schichtbaendern (lesbare Klippen-Silhouette statt Mikro-Detail), Sand am Meer,
// Schlamm im Sumpf; unter Wasser dunkler. Keine Texturen: Rauschen im Weltraum, Rim-Light.
shader_type spatial;

uniform sampler2D height_map : filter_nearest, repeat_disable;
uniform float world_size = 1600.0;
uniform vec3 grass_color : source_color = vec3(0.25, 0.28, 0.2);
uniform vec3 earth_color : source_color = vec3(0.3, 0.27, 0.22);
uniform vec3 rock_color : source_color = vec3(0.4, 0.39, 0.38);
uniform vec3 sand_color : source_color = vec3(0.5, 0.47, 0.4);
uniform vec3 mud_color : source_color = vec3(0.2, 0.21, 0.17);
uniform float rim_amount : hint_range(0.0, 1.0) = 0.2;

varying vec3 world_pos;
varying vec3 world_normal;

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
	ivec2 s = textureSize(height_map, 0);
	ivec2 c = ivec2(round((VERTEX.xz / world_size + 0.5) * vec2(s - 1)));
	VERTEX.y = h_at(c);
	float spacing = world_size / float(s.x - 1);
	float dx = h_at(c + ivec2(1, 0)) - h_at(c - ivec2(1, 0));
	float dz = h_at(c + ivec2(0, 1)) - h_at(c - ivec2(0, 1));
	NORMAL = normalize(vec3(-dx, 2.0 * spacing, -dz));
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
}

void fragment() {
	float slope = 1.0 - world_normal.y;
	float broad = fbm(world_pos.xz * 0.04);
	float fine = fbm(world_pos.xz * 0.35);
	vec3 col = mix(grass_color, earth_color, smoothstep(0.45, 0.7, broad));
	col *= mix(0.85, 1.08, fine);
	// Fels an Haengen, Schichtbaender laufen waagrecht durch die Klippen.
	float rock = smoothstep(0.22, 0.4, slope + (fine - 0.5) * 0.12);
	float strata = 0.82 + 0.18 * sin(world_pos.y * 0.8 + broad * 6.0);
	col = mix(col, rock_color * strata * mix(0.85, 1.05, fine), rock);
	// Ufer: Sand am Meer, Schlamm im Sumpf (flach, knapp ueber dem Meer).
	float shore = 1.0 - smoothstep(1.2, 3.2, world_pos.y + (fine - 0.5) * 1.5);
	col = mix(col, mix(sand_color, mud_color, smoothstep(0.42, 0.6, broad)), shore * (1.0 - rock));
	col *= mix(0.5, 1.0, smoothstep(-8.0, 0.0, world_pos.y));
	ALBEDO = col;
	ROUGHNESS = 0.95;
	RIM = rim_amount;
	RIM_TINT = 0.4;
}
