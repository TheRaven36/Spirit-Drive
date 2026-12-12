class_name DayClock
extends Control
## Kompakte HUD-Uhr (oben rechts): kleiner Horizont-Bogen, auf dem tagsueber die Sonne und nachts der
## Mond von links nach rechts wandert (in der Daemmerung blenden beide ueber), daneben
## "Tag n · hh:mm · Wetter". Liest nur den DayNightCycle.

const SIZE := Vector2(210, 30)
const RADIUS := 10.0
const BODY_RADIUS := 3.2
const SUN_COLOR := Color(1.0, 0.85, 0.35)
const MOON_COLOR := Color(0.8, 0.86, 1.0)
const DAY_BG := Color(0.35, 0.55, 0.85, 0.7)
const NIGHT_BG := Color(0.12, 0.14, 0.3, 0.8)
const PANEL := Color(0.0, 0.0, 0.0, 0.35)
const FONT_SIZE := 13
const ARC_STEPS := 12

var cycle: DayNightCycle


func _ready() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


## Bahn-Anteil 0..1 (links -> rechts) eines Himmelskoerpers, der ab rise_hour 12 h sichtbar ist.
static func arc_t(hour: float, rise_hour: float) -> float:
	return fposmod(hour - rise_hour, 24.0) / 12.0


func _draw() -> void:
	if cycle == null:
		return
	draw_rect(Rect2(Vector2.ZERO, SIZE), PANEL)
	draw_rect(Rect2(Vector2(SIZE.x - 2.0, 0), Vector2(2.0, SIZE.y)), Color(0.55, 0.9, 1.0, 0.8))
	var center := Vector2(8.0 + RADIUS, SIZE.y * 0.5 + RADIUS * 0.45)
	var light := cycle.daylight()
	draw_colored_polygon(_half_disc(center), NIGHT_BG.lerp(DAY_BG, light))
	draw_line(center - Vector2(RADIUS + 2, 0), center + Vector2(RADIUS + 2, 0), Color(1, 1, 1, 0.7), 1.0)
	_draw_body(center, arc_t(cycle.hour(), 6.0), SUN_COLOR, light)
	_draw_body(center, arc_t(cycle.hour(), 18.0), MOON_COLOR, 1.0 - light)
	var font := ThemeDB.fallback_font
	var text := cycle.time_text()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	draw_string(font, Vector2(SIZE.x - w - 10.0, SIZE.y * 0.5 + FONT_SIZE * 0.36), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(1, 1, 1, 0.92))


func _half_disc(center: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in ARC_STEPS + 1:
		var a := PI * float(i) / ARC_STEPS
		pts.append(center + Vector2(cos(a), -sin(a)) * RADIUS)
	return pts


func _draw_body(center: Vector2, t: float, col: Color, alpha: float) -> void:
	if t > 1.0 or alpha <= 0.01:
		return  # unter dem Horizont
	var a := PI * (1.0 - t)
	var pos := center + Vector2(cos(a), -sin(a)) * (RADIUS - BODY_RADIUS - 0.5)
	draw_circle(pos, BODY_RADIUS, Color(col, alpha))
