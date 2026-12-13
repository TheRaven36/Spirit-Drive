shader_type spatial;
// Spirit-Aura: leuchtender Geister-Schleier um den Feld-Spirit. Fresnel-Rand (hell an den Kanten, innen
// durchsichtig), wabernde Oberflaeche und langsames Flimmern – wirkt wie eine Seele statt einer Kapsel.
// Additiv, damit der Schleier den Glow/Bloom der Umgebung anstoesst.
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float intensity = 1.0;
// Staerke und Tempo des Waberns (m, 1/s).
uniform float wobble = 0.08;
uniform float wobble_speed = 2.5;
// Unten (lokales y < fade_bottom) laeuft der Schleier in einen Schweif aus.
uniform float fade_bottom = -1.2;

varying float v_height;

void vertex() {
	float w = sin(VERTEX.y * 3.0 + TIME * wobble_speed) + sin(VERTEX.x * 4.0 - TIME * wobble_speed * 1.3);
	VERTEX += NORMAL * w * wobble;
	v_height = VERTEX.y;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float flicker = 0.85 + 0.15 * sin(TIME * 7.0 + v_height * 5.0);
	float tail = smoothstep(fade_bottom, fade_bottom + 1.0, v_height);
	ALBEDO = mix(color.rgb, vec3(1.0), rim * 0.15) * intensity * flicker;
	ALPHA = clamp(rim * tail, 0.0, 1.0);
}
