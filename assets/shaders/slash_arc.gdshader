shader_type spatial;
// Slash-Bogen: leuchtender Sichel-Streifen (Alpha-Mischung, damit er auch vor hellem Himmel sichtbar ist), der von uv.x = 0 nach 1 aufzieht und dabei ausblendet.
// uv.x = Position entlang des Bogens, uv.y = 0 innen .. 1 aussen (Klingen-Schneide).
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.6, 0.3, 1.0);
// Kopf des Schwungs (0..1+tail), wandert entlang des Bogens.
uniform float head = 0.0;
// Laenge des leuchtenden Schweifs (Anteil des Bogens).
uniform float tail = 0.55;
uniform float intensity = 2.0;
uniform float fade = 1.0;

void fragment() {
	float d = head - UV.x;
	float along = step(0.0, d) * (1.0 - smoothstep(0.0, tail, d));
	// Scharfe helle Schneide aussen, weicher Schleier nach innen.
	float edge = pow(UV.y, 3.0);
	float core = smoothstep(0.82, 1.0, UV.y);
	float a = along * edge * fade;
	vec3 c = mix(color.rgb, vec3(1.0), core * 0.85);
	// Ueber 1.0 -> Glow/Bloom der Umgebung greift
	ALBEDO = c * intensity;
	ALPHA = clamp(a * 1.2, 0.0, 1.0);
}
