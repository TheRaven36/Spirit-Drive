// Stylized Dark-Fantasy-Stein (triplanar im Weltraum) fuer alle Greybox-Geometrie.
// Style-Regeln: gedaempfte Welt (entsaettigt, Flecken, Moos/Schmutz = Verfall), damit Spirits,
// Anker, Loot und Gefahren als Akzente herausstechen; grobe Steinfugen statt Mikro-Detail
// (geben bei hohem Tempo weiter Geschwindigkeits-Feedback wie das alte Raster); Rim-Light fuer
// klare Silhouetten. Nutzt die MultiMesh-Instanzfarbe (COLOR) als Tint; deren Alpha < 0.5 = Naturstein/Holz
// (keine Fugen, Maserung in Laengsrichtung) statt Mauerwerk.
shader_type spatial;

uniform vec3 base_color : source_color = vec3(0.42, 0.44, 0.48);
uniform vec3 line_color : source_color = vec3(0.08, 0.08, 0.09);
uniform vec3 moss_color : source_color = vec3(0.17, 0.22, 0.15);
// Blockhoehe in m; Mauersteine sind doppelt so breit, Bodenplatten quadratisch.
uniform float cell_size = 2.0;
uniform float line_width = 0.05;
uniform float desaturate : hint_range(0.0, 1.0) = 0.45;
uniform float moss_amount : hint_range(0.0, 1.0) = 0.6;
uniform float rim_amount : hint_range(0.0, 1.0) = 0.3;
// Verwitterte Kanten: Anteil der Blockgroesse, ueber den ein Stein zur Fuge hin dunkler wird (wirkt
// plastisch statt aufgemalt), und Staerke der Regenschlieren an Waenden (senkrecht gezogener Schmutz).
uniform float bevel : hint_range(0.0, 0.5) = 0.14;
uniform float streaks : hint_range(0.0, 1.0) = 0.35;
uniform bool use_instance_tint = false;
// Schnee (nur Berg): Gipfel-Mitte xz, Radius (m), Schneegrenze (Welt-Hoehe); Radius 0 = aus.
uniform vec4 snow_peak = vec4(0.0);
uniform vec3 snow_color : source_color = vec3(0.9, 0.92, 0.96);

varying vec3 world_pos;
varying vec3 world_normal;
varying vec3 instance_tint;
varying float masonry;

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
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	instance_tint = use_instance_tint ? COLOR.rgb : vec3(1.0);
	masonry = use_instance_tint ? step(0.5, COLOR.a) : 1.0;
}

void fragment() {
	vec3 n = abs(world_normal);
	bool top = n.y > 0.5;
	vec2 uv = top ? world_pos.xz : (n.x > n.z ? world_pos.zy : world_pos.xy);

	// Mauerverband: jede zweite Reihe um einen halben Stein versetzt.
	vec2 cell = vec2(top ? cell_size : cell_size * 2.0, cell_size);
	vec2 q = uv / cell;
	q.x += mod(floor(q.y), 2.0) * 0.5;
	vec2 edge = (0.5 - abs(fract(q) - 0.5)) * cell;
	float d = min(edge.x, edge.y);
	float aa = fwidth(d);
	float joint = 1.0 - smoothstep(line_width - aa, line_width + aa, d);
	float block = hash(floor(q));

	vec3 col = base_color * instance_tint;
	col = mix(col, vec3(dot(col, vec3(0.299, 0.587, 0.114))), desaturate);
	col *= mix(0.72, 1.08, fbm(uv * 0.12)) * mix(0.88, 1.06, mix(0.5, block, masonry));
	col *= mix(mix(0.78, 1.1, fbm(vec2(uv.x * 0.7, uv.y * 0.06))), 1.0, masonry);
	// Moos/Schmutz sammelt sich auf Oberseiten.
	float moss = smoothstep(0.55, 0.95, world_normal.y) * smoothstep(0.45, 0.72, fbm(uv * 0.3 + 7.0));
	col = mix(col, moss_color * mix(0.8, 1.2, block), moss * moss_amount);
	col *= mix(1.0, mix(0.68, 1.0, smoothstep(line_width, cell_size * bevel, d)), masonry);
	float streak = smoothstep(0.5, 0.8, fbm(vec2(uv.x * 0.9, world_pos.y * 0.04)));
	col *= 1.0 - streak * streaks * (1.0 - n.y);
	col = mix(col, line_color, joint * 0.7 * masonry);
	// Schnee liegt auf flacheren Stellen oberhalb der (verrauschten) Schneegrenze, steile Grate bleiben Fels.
	float near_peak = 1.0 - step(snow_peak.z, distance(world_pos.xz, snow_peak.xy));
	float snow_y = smoothstep(snow_peak.w - 12.0, snow_peak.w + 12.0, world_pos.y + (fbm(world_pos.xz * 0.05) - 0.5) * 40.0);
	float snow = near_peak * snow_y * smoothstep(0.25, 0.55, world_normal.y + snow_y * 0.15);
	col = mix(col, snow_color * mix(0.9, 1.04, fbm(uv * 0.2)), snow);

	ALBEDO = col;
	ROUGHNESS = 0.9;
	RIM = rim_amount;
	RIM_TINT = 0.4;
}
