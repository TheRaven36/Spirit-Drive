class_name TargetIcon
extends Control
## Kleines Symbol neben dem Fadenkreuz: was wuerde Seil/Angriff gerade greifen?
##   NONE ..... Struktur / Vorsprung / nichts -> kein Symbol
##   PASSIVE .. harmloses Lebewesen (Gruppe "passive") -> gruenes Blatt
##   HOSTILE .. Gegner (Gruppe "hostile") -> rote Zacken-Raute
## Gezeichnet statt Schrift-Glyph (die Standard-Schrift hat keine Symbole).

enum Kind { NONE, PASSIVE, HOSTILE }

const SIZE := 16.0
const COL_PASSIVE := Color(0.45, 1.0, 0.55, 0.95)
const COL_HOSTILE := Color(1.0, 0.25, 0.15, 0.95)

var kind := Kind.NONE:
	set(v):
		if v != kind:
			kind = v
			queue_redraw()


## Art eines Ziels ueber den Empfaenger seiner Treffer (Lock-Punkt -> Riese).
static func kind_of(target: Node) -> Kind:
	var rc := GuardianController.hit_receiver_of(target) if target else null
	if rc == null:
		return Kind.NONE
	if rc.is_in_group("hostile"):
		return Kind.HOSTILE
	if rc.is_in_group("passive"):
		return Kind.PASSIVE
	return Kind.NONE


func _ready() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := Vector2(SIZE, SIZE) * 0.5
	var r := SIZE * 0.5
	match kind:
		Kind.PASSIVE:  # Blatt: zwei Boegen + Mittelrippe
			var leaf := PackedVector2Array()
			for i in 9:
				var t := float(i) / 8.0
				leaf.append(c + Vector2(sin(t * PI) * r * 0.55, lerpf(r, -r, t)))
			for i in 9:
				var t := float(i) / 8.0
				leaf.append(c + Vector2(-sin(t * PI) * r * 0.55, lerpf(-r, r, t)))
			draw_colored_polygon(leaf, COL_PASSIVE * Color(1, 1, 1, 0.5))
			draw_polyline(leaf, COL_PASSIVE, 1.5)
			draw_line(c + Vector2(0, r), c + Vector2(0, -r * 0.6), COL_PASSIVE, 1.5)
		Kind.HOSTILE:  # Raute mit Zacken nach aussen
			var pts := PackedVector2Array()
			for i in 8:
				var a := TAU * i / 8.0 - PI * 0.5
				pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
			draw_colored_polygon(pts, COL_HOSTILE * Color(1, 1, 1, 0.45))
			pts.append(pts[0])
			draw_polyline(pts, COL_HOSTILE, 1.5)
