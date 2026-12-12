// Lebensbalken ueber Gegnern: Billboard-Quad, immer sichtbar (kein Tiefentest).
// Fuellstand + Nachlauf-Segment pro Instanz (instance uniform) -> ein Material fuer alle.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled;

instance uniform float ratio = 1.0;
instance uniform float lag = 1.0;

uniform vec4 fill_color : source_color = vec4(0.85, 0.12, 0.1, 1.0);
uniform vec4 lag_color : source_color = vec4(1.0, 0.85, 0.45, 1.0);
uniform vec4 empty_color : source_color = vec4(0.15, 0.04, 0.04, 0.85);
uniform vec4 border_color : source_color = vec4(0.0, 0.0, 0.0, 0.9);
// Rahmen in Bildschirm-Pixeln (bleibt in jeder Entfernung gleich dick), bei kleinen/fernen
// Balken hoechstens max_border der Flaeche -> die Fuellung bleibt sichtbar.
uniform float border_px = 1.5;
uniform float max_border = 0.2;

void vertex() {
	// Billboard: Quad immer zur Kamera, Groesse kommt aus dem Mesh.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 b = min(fwidth(UV) * border_px, vec2(max_border));
	vec4 c = border_color;
	if (all(greaterThan(UV, b)) && all(lessThan(UV, 1.0 - b))) {
		float x = (UV.x - b.x) / (1.0 - 2.0 * b.x);
		c = x < ratio ? fill_color : (x < lag ? lag_color : empty_color);
	}
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
