class_name DebugHUD
extends CanvasLayer
## Combat-HUD: Fadenkreuz + Lock-Rahmen. Die Debug-Werte (Tempo, Zustand, letzter Treffer, Kamera, FPS)
## stehen nicht mehr dauerhaft im Bild, sondern in der Uebersicht (Tab, MinimalHUD) – info_text().
## HP, Haken, Tempo, Spirits zeigt das MinimalHUD (scenes/ui/minimal_hud.tscn).
## Der Auto-Aim arbeitet unsichtbar im Hintergrund – Seil und Trefferpunkt
## sieht der Spieler direkt in der Welt. Das Fadenkreuz zeigt nur dezent den Zustand:
## weiss = nichts, gruen = Seil-Ziel, orange + zum X gedreht = LMB wuerde einen Gegner greifen (Auto-Grab).
## Bei hohem Tempo spreizt es sich leicht.
## Nur bei gewaehltem Ziel (Mausrad-Klick) markiert ein Rahmen (LockReticle,
## ohne Text) exakt den gewaehlten Punkt: farbig = in Grapple-Reichweite,
## grau = ausserhalb. Ab 3x Reichweite verschwindet die Auswahl samt Rahmen.

@export var guardian_path: NodePath

const STATE_NAMES := ["NORMAL", "HOOKED", "WALLRUN"]
const COL_POINT := Color(0.3, 1.0, 0.5, 0.9)
const COL_ENEMY := Color(1.0, 0.55, 0.2, 0.95)
const COL_IDLE := Color(1, 1, 1, 0.6)

var _guardian: GuardianController
var _crosshair: Crosshair
var reticle: LockReticle


func _ready() -> void:
	_guardian = get_node_or_null(guardian_path) as GuardianController
	_crosshair = Crosshair.new()
	_crosshair.name = "Crosshair"
	add_child(_crosshair)
	reticle = LockReticle.new()
	reticle.name = "LockReticle"
	add_child(reticle)


func _process(delta: float) -> void:
	if _guardian == null:
		return
	var g := _guardian
	var col := COL_IDLE
	var grab := g.combat_grab_target() != null and not g.is_hard_locked()
	if grab:
		col = COL_ENEMY
	elif g.aim_kind != GuardianController.AimKind.NONE:
		col = COL_POINT
	_crosshair.update_state(col, grab, clampf(g.velocity.length() / 80.0, 0.0, 1.0), delta)
	_update_reticle(g)


## Live-Werte fuer die Uebersicht (Tab): [[Name, Wert], ...].
static func info_rows(g: GuardianController) -> Array:
	var extra := ""
	if g.is_turbo():
		extra = "  ·  TURBO"
	elif g.is_rope_rigid():
		extra = "  ·  STARR"
	if g.is_dual_locked():
		extra += "  ·  DOPPEL"
	elif g.combat_hook():
		extra += "  ·  ANGRIFF"
	var v := g.velocity
	return [
		["Tempo", "%.1f m/s  (horizontal %.1f)" % [v.length(), Vector2(v.x, v.z).length()]],
		["Zustand", STATE_NAMES[g.state] + extra],
		["Treffer", _hit_text(g.knife.last_hit)],
		["Kamera", "First-Person" if g.first_person else "Third-Person"],
		["FPS", "%d" % Engine.get_frames_per_second()],
	]


## Rahmen exakt auf den Lock-Punkt (Hitbox) projizieren, Groesse aus dem Ziel-Radius.
func _update_reticle(g: GuardianController) -> void:
	if not g.is_hard_locked():
		reticle.visible = false
		return
	var p := g._lock_point_of(g.hard_lock)
	if g.camera.is_position_behind(p):
		reticle.visible = false
		return
	var c := g.camera.unproject_position(p)
	var edge := g.camera.unproject_position(p + g.camera.global_basis.x * g.lock_radius_of(g.hard_lock))
	reticle.show_at(c, c.distance_to(edge), g.hard_lock_in_range())


static func _hit_text(h: Dictionary) -> String:
	if h.is_empty():
		return "-"
	var t := "%d" % h.damage
	if h.get("point", "") != "":
		t += " @ %s" % h.point
	t += "  (Tempo x%.1f" % h.speed_mult
	if h.is_plunge:
		t += ", STURZ x%.1f" % h.plunge_mult
	if h.get("effect_tag", "") != "":
		t += ", %s x%.2f" % [h.effect_tag, h.element_mult]
	return t + ")"


## Gezeichnetes Fadenkreuz: Punkt + vier Striche, die sich mit dem Tempo spreizen
## und sich ueber einem greifbaren Gegner zum X drehen.
class Crosshair:
	extends Control

	const TICK := 7.0
	const GAP := 5.0
	const SPREAD := 7.0
	const WIDTH := 2.0

	var _col := Color.WHITE
	var _spin := 0.0
	var _spread := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func update_state(col: Color, grab: bool, speed01: float, delta: float) -> void:
		_col = _col.lerp(col, 1.0 - exp(-18.0 * delta))
		_spin = lerpf(_spin, PI * 0.25 if grab else 0.0, 1.0 - exp(-16.0 * delta))
		_spread = lerpf(_spread, speed01, 1.0 - exp(-6.0 * delta))
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var gap := GAP + SPREAD * _spread
		var shadow := Color(0, 0, 0, _col.a * 0.5)
		for i in 4:
			var d := Vector2.RIGHT.rotated(_spin + PI * 0.5 * i)
			draw_line(c + d * gap + Vector2(1, 1), c + d * (gap + TICK) + Vector2(1, 1), shadow, WIDTH + 1.0, true)
			draw_line(c + d * gap, c + d * (gap + TICK), _col, WIDTH, true)
		draw_circle(c, 1.6, _col)
