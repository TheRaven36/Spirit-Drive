shader_type canvas_item;
// Bildschirm-Speedlines: radiale Streifen vom Rand Richtung Mitte, Staerke = Tempo.
// `strength` 0..1 setzt CombatFX, `tint` faerbt sie (z. B. Element beim Angriffs-Anflug).

uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float line_count = 90.0;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float r = length(p);
	float ang = atan(p.y, p.x) / 6.2831853 + 0.5;
	float cell = floor(ang * line_count);
	float rnd = hash(cell);
	// Jede Linie flackert in eigenem Takt und hat eine eigene Laenge.
	float flick = step(0.45, fract(rnd * 7.31 + TIME * (2.5 + rnd * 4.0)));
	float width = abs(fract(ang * line_count) - 0.5) * 2.0;
	float thin = 1.0 - smoothstep(0.0, 0.35 + rnd * 0.3, width);
	float inner = mix(0.62, 0.32, strength) + rnd * 0.12;
	float radial = smoothstep(inner, inner + 0.25, r);
	float a = thin * radial * flick * strength * 0.4;
	// Dunkle Vignette am Rand -> Tunnelblick bei hohem Tempo
	float vig = smoothstep(0.42, 0.9, r) * strength * 0.3;
	float alpha = a + vig * (1.0 - a);
	COLOR = vec4(tint.rgb * (a / max(alpha, 0.001)), alpha);
}
