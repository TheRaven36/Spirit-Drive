class_name DayClock
extends Control
## HUD-Uhr: Halbkreis-Himmel, auf dem tagsueber die Sonne und nachts der Mond von links nach rechts
## wandert; in der Daemmerung blenden beide ueber (Sonne sinkt rechts, Mond steigt links auf).
## Darunter "Tag n · hh:mm · Wetter". Liest nur den DayNightCycle.

const SIZE := Vector2(170, 96)
const RADIUS := 58.0
const BODY_RADIUS := 8.0
const SUN_COLOR := Color(1.0, 0.85, 0.35)
const MOON_COLOR := Color(0.8, 0.86, 1.0)
const DAY_BG := Color(0.35, 0.55, 0.85, 0.45)
const NIGHT_BG := Color(0.05, 0.07, 0.18, 0.55)
const FONT_SIZE := 14
const ARC_STEPS := 24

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
	var center := Vector2(SIZE.x * 0.5, RADIUS + 4.0)
	var light := cycle.daylight()
	draw_colored_polygon(_half_disc(center), NIGHT_BG.lerp(DAY_BG, light))
	draw_line(center - Vector2(RADIUS + 6, 0), center + Vector2(RADIUS + 6, 0), Color(1, 1, 1, 0.6), 2.0)
	_draw_body(center, arc_t(cycle.hour(), 6.0), SUN_COLOR, light)
	_draw_body(center, arc_t(cycle.hour(), 18.0), MOON_COLOR, 1.0 - light)
	var font := ThemeDB.fallback_font
	var text := cycle.time_text()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	draw_string(font, Vector2((SIZE.x - w) * 0.5, center.y + 20), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE)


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
	var pos := center + Vector2(cos(a), -sin(a)) * (RADIUS - BODY_RADIUS - 2.0)
	draw_circle(pos, BODY_RADIUS, Color(col, alpha))
