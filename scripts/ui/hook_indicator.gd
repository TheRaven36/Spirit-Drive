class_name HookIndicator
extends Control
## Haken-Klammer am Fadenkreuz fuer einen Hueft-Werfer (links "(" / rechts ")", ohne Text).
##   bereit ........ helle Klammer, voll
##   Seil haengt ... Klammer in Seil-Farbe (cyan), Combat-Seil orange
##   Cooldown ...... gedimmt, fuellt sich von unten wieder auf; kurzer Aufblitz, sobald bereit
## `ratio` (0..1) und `active`/`combat` setzt das MinimalHUD aus dem GrappleHook.

const COL_BG := Color(1.0, 1.0, 1.0, 0.16)
const COL_FILL := Color(1.0, 1.0, 1.0, 0.85)
const COL_ROPE := Color(0.55, 0.95, 1.0, 0.95)
const COL_COMBAT := Color(1.0, 0.55, 0.2, 1.0)
## Halber Oeffnungswinkel der Klammer (rad) und ihr Radius (px).
const ARC_HALF := 0.75
const ARC_RADIUS := 26.0
const ARC_WIDTH := 3.0

## Spiegelt das Symbol (rechter Werfer zeigt nach rechts).
@export var mirrored := false

var ratio := 1.0:
	set(v):
		v = clampf(v, 0.0, 1.0)
		if v >= 1.0 and ratio < 1.0:
			_flash = 1.0  # kurzer Aufblitz-Puls, sobald wieder bereit
		if v != ratio:
			ratio = v
			queue_redraw()
var active := false:
	set(v):
		if v != active:
			active = v
			queue_redraw()
var combat := false:
	set(v):
		if v != combat:
			combat = v
			queue_redraw()

var _flash := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(18, 36)
	mouse_filter = MOUSE_FILTER_IGNORE


func is_ready() -> bool:
	return ratio >= 1.0 and not active


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta * 4.0, 0.0)
	queue_redraw()  # Mittelpunkt haengt an der Bildmitte (Fenstergroesse)


func _draw() -> void:
	# Kreisbogen-Klammer um das Fadenkreuz: Mittelpunkt = Bildmitte (lokal umgerechnet).
	var sx := -1.0 if mirrored else 1.0
	var c := get_viewport_rect().size * 0.5 - global_position
	var base := 0.0 if mirrored else PI
	var bottom := base - ARC_HALF * sx  # y zeigt nach unten -> unterer Rand der Klammer
	draw_arc(c, ARC_RADIUS, base - ARC_HALF, base + ARC_HALF, 16, COL_BG, ARC_WIDTH, true)
	var col := COL_FILL if ratio >= 1.0 else Color(COL_FILL, 0.4)
	var fill := ratio
	if active:
		col = COL_COMBAT if combat else COL_ROPE
		fill = 1.0
	if fill > 0.0:
		draw_arc(c, ARC_RADIUS, bottom, bottom + 2.0 * ARC_HALF * fill * sx, 16, col, ARC_WIDTH, true)
	if _flash > 0.0:
		draw_arc(c, ARC_RADIUS + 3.0 * _flash, base - ARC_HALF, base + ARC_HALF, 16,
				Color(1, 1, 1, 0.5 * _flash), 2.0, true)
