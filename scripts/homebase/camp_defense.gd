extends Node3D
## Verteidigung des Expeditionslagers (HQ) je Ausbaustufe "defense" (QuestLog):
##   0 Truemmer ...... verkohlte Pfahlstuempfe, umgerissene Pfaehle – die Kreaturen haben das Lager ueberrannt
##   1 Palisade ...... angespitzte Pfaehle rings ums Lager, Riegel innen, Tore zu Hals, Osthang und Nordspitze
##   2 Graben ........ + Spanische Reiter im Graben, Wachplattformen an den Toren
##   3 Steinmauer .... Mauer mit Zinnen und begehbarer Krone statt Palisade, Tortuerme aus Stein
## Der Graben selbst ist ins Gelaende gebacken (Peninsula._ditch). Je Stufe EIN Body + EIN MultiMesh
## (Truemmer nur Optik); beim Ausbau neu gebaut, beim Laden der Zone einen Frame nach dem Lager
## (Budget: 1 Aufbau/Frame). Ohne QuestLog im Baum (Test-Szenen): Stufe 0.

const STAKE := Color(0.5, 0.36, 0.24, 0.3)
const CHAR := Color(0.2, 0.17, 0.15, 0.3)
const WALL := Color(0.66, 0.63, 0.58)
## Palisade/Mauer: halbe Seite + Eckradius des Rings (innerhalb der SafeZone), halbe Torbreite.
const RING := Vector2(72.0, 14.0)
const GATE_HALF := 5.0
const STAKE_STEP := 0.9
const STAKE_H := Vector2(5.5, 6.6)
const PANEL_STEP := 4.0
## Kollision: ein Panel je COLLIDE_STEP (wenige Shapes -> Aufbau im Zonen-Budget).
const COLLIDE_STEP := 8.0
## Truemmer: Abstand, Anteil stehender Stuempfe, Hoehe.
const DEBRIS_STEP := 1.4
const DEBRIS_KEEP := 0.4
const DEBRIS_H := Vector2(0.6, 2.8)
## Spanische Reiter in der Grabenmitte: Abstand, Laenge.
const RIDER_STEP := 9.0
const RIDER_LEN := 5.0
## Steinmauer: Hoehe, Dicke (Krone begehbar), Zinnen.
const WALL_H := 7.0
const WALL_T := 3.0
const MERLON := Vector3(0.8, 1.4, 1.8)
## Tor: Abstand der Tuerme/Plattformen von der Torachse, Hoehe.
const TOWER_SIDE := 8.5
const PLATFORM_H := 5.0
const TOWER := Vector3(6.0, 12.0, 6.0)

var _quests: QuestLog
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_quests = get_tree().get_first_node_in_group("quest_log") as QuestLog
	if _quests != null:
		_quests.infrastructure_changed.connect(_on_infrastructure_changed)
	await get_tree().process_frame
	if is_inside_tree():
		build(level())


func level() -> int:
	return _quests.level("defense") if _quests != null else 0


func _on_infrastructure_changed(infra: String, to_level: int) -> void:
	if infra == "defense":
		build(to_level)


## Baut die Stufe neu (alte Geometrie weg). Panels = Kollision, Boxen = Optik.
func build(lvl: int) -> void:
	for c in get_children():
		c.free()
	_rng.seed = 91
	var boxes: Array[Dictionary] = []
	var shapes: Array[Dictionary] = []
	if lvl == 0:
		add_child(BoxCluster.mesh("DefenseMesh", _debris(), Color.WHITE))
		return
	if lvl < 3:
		boxes = _palisade()
		shapes = _panels(Vector3(0.8, STAKE_H.x, COLLIDE_STEP + 0.2), STAKE, COLLIDE_STEP)
	else:
		boxes = _stone_wall()
		shapes = _panels(Vector3(WALL_T, WALL_H, COLLIDE_STEP + 0.2), WALL, COLLIDE_STEP)
	if lvl >= 2:
		var riders := _riders()
		boxes.append_array(riders[0])
		shapes.append_array(riders[1])
		var gates := _gate_towers() if lvl >= 3 else _gate_platforms()
		boxes.append_array(gates)
		shapes.append_array(gates)
	BoxCluster.add(self, "Defense", boxes, Color.WHITE, shapes)


# --- Ring -----------------------------------------------------------------------
## Punkte entlang des Rings (x, z, Drehung um y mit Laenge entlang z), Torgassen ausgespart.
static func ring(half: float, corner: float, step: float, gate_half: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var side := 2.0 * (half - corner)
	var arc := PI * 0.5 * corner
	var n := maxi(int((side + arc) / step), 1)
	for k in 4:
		for i in n:
			var s := (i + 0.5) * (side + arc) / n
			var p := Vector2(-half + corner + s, half)
			var t := Vector2.RIGHT
			if s > side:
				var a := PI * 0.5 - (s - side) / corner
				p = Vector2(half - corner, half - corner) + Vector2(cos(a), sin(a)) * corner
				t = Vector2(sin(a), -cos(a))
			p = p.rotated(-PI * 0.5 * k)
			t = t.rotated(-PI * 0.5 * k)
			if not Peninsula.in_gate(p, gate_half):
				out.append(Vector3(p.x, p.y, atan2(t.x, t.y)))
	return out


static func _at(r: Vector3, y: float) -> Vector3:
	return Vector3(r.x, y, r.y)


# --- Stufen ---------------------------------------------------------------------
## Verkohlte Stuempfe (Luecken nach Rauschen) und umgerissene Pfaehle, die schraeg im Gras liegen.
func _debris() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in ring(RING.x, RING.y, DEBRIS_STEP, GATE_HALF):
		if _rng.randf() > DEBRIS_KEEP:
			continue
		var h := _rng.randf_range(DEBRIS_H.x, DEBRIS_H.y)
		var tint := CHAR if _rng.randf() < 0.6 else STAKE * 0.8
		if _rng.randf() < 0.2:
			out.append(BoxCluster.box(_at(r, 0.4), Vector3(0.6, 0.6, 5.0), tint,
					Basis.from_euler(Vector3(0.12, r.z + _rng.randf_range(0.6, 1.4), 0))))
		else:
			out.append(BoxCluster.box(_at(r, h * 0.5), Vector3(0.7, h, 0.7), tint,
					Basis.from_euler(Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf() * PI, 0))))
	return out


## Pfaehle mit Spitze (um 45 Grad gekippte Box) + zwei Riegel innen.
func _palisade() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in ring(RING.x, RING.y, STAKE_STEP, GATE_HALF):
		var h := _rng.randf_range(STAKE_H.x, STAKE_H.y)
		var b := Basis(Vector3.UP, r.z)
		# Pfahl steckt 1 m im Boden (Gelaende am Ringrand schwankt leicht).
		out.append(BoxCluster.box(_at(r, (h - 1.0) * 0.5), Vector3(0.75, h + 1.0, 0.75),
				STAKE * _rng.randf_range(0.85, 1.1), b))
		out.append(BoxCluster.box(_at(r, h), Vector3(0.53, 0.53, 0.75), STAKE * 0.8, b * Basis(Vector3.BACK, PI / 4.0)))
	for y in [1.4, 4.2]:
		out.append_array(_panels(Vector3(0.3, 0.35, PANEL_STEP), STAKE * 0.75, PANEL_STEP, y, -0.6))
	return out


## Panels entlang des Rings je step (Kollision von Palisade/Mauer, Riegel), versetzt nach innen.
func _panels(size: Vector3, tint: Color, step: float, y := -1.0, inward := 0.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in ring(RING.x, RING.y, step, GATE_HALF + 0.5):
		var pos := Vector2(r.x, r.y)
		pos += pos.normalized() * inward
		out.append(BoxCluster.box(Vector3(pos.x, y if y >= 0.0 else size.y * 0.5, pos.y), size, tint,
				Basis(Vector3.UP, r.z)))
	return out


## Spanische Reiter: Balken + zwei Paar gekreuzte Spitzen, eine Kollisions-Box je Reiter.
func _riders() -> Array:
	var vis: Array[Dictionary] = []
	var col: Array[Dictionary] = []
	for r in ring(Peninsula.DITCH.x, Peninsula.DITCH.y, RIDER_STEP, Peninsula.GATE_DAM + 3.0):
		var y := -Peninsula.DITCH_DEPTH + 0.8
		var b := Basis(Vector3.UP, r.z)
		vis.append(BoxCluster.box(_at(r, y), Vector3(0.5, 0.5, RIDER_LEN), STAKE * 0.9, b))
		for off in [-1.5, 1.5]:
			for tilt in [0.7, -0.7]:
				var at := _at(r, y) + b * Vector3(0, 0, off)
				vis.append(BoxCluster.box(at, Vector3(0.25, 3.2, 0.25), STAKE, b * Basis(Vector3.BACK, tilt)))
		col.append(BoxCluster.box(_at(r, y + 0.6), Vector3(2.4, 1.8, RIDER_LEN), STAKE, b))
	return [vis, col]


## Steinmauer mit Zinnen auf der Aussenkante; Krone ist begehbar (Wehrgang).
func _stone_wall() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in ring(RING.x, RING.y, PANEL_STEP, GATE_HALF + 1.0):
		var b := Basis(Vector3.UP, r.z)
		var out_dir := Vector2(r.x, r.y).normalized()
		out.append(BoxCluster.box(_at(r, WALL_H * 0.5), Vector3(WALL_T, WALL_H, PANEL_STEP + 0.2),
				WALL * _rng.randf_range(0.94, 1.04), b))
		var m := _at(r, WALL_H + MERLON.y * 0.5) + Vector3(out_dir.x, 0, out_dir.y) * (WALL_T - MERLON.x) * 0.5
		out.append(BoxCluster.box(m, MERLON, WALL, b))
	return out


## Je Tor zwei Wachplattformen aus Holz (vier Pfosten, Boden, Bruestung).
func _gate_platforms() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in _gate_sides():
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			out.append(BoxCluster.box(c + Vector3(corner.x * 1.6, PLATFORM_H * 0.75, corner.y * 1.6),
					Vector3(0.5, PLATFORM_H * 1.5, 0.5), STAKE))
		out.append(BoxCluster.box(c + Vector3.UP * PLATFORM_H, Vector3(4.2, 0.4, 4.2), STAKE * 0.9))
		out.append(BoxCluster.box(c + Vector3.UP * (PLATFORM_H + 1.0), Vector3(4.2, 0.2, 0.2), STAKE * 0.8))
	return out


func _gate_towers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in _gate_sides():
		out.append(BoxCluster.box(c + Vector3.UP * TOWER.y * 0.5, TOWER, WALL * 0.95))
		out.append(BoxCluster.box(c + Vector3.UP * (TOWER.y + 0.7), TOWER * Vector3(1.15, 0, 1.15)
				+ Vector3.UP * 1.4, WALL))
	return out


## Standorte links/rechts jeder Torgasse, knapp innerhalb des Rings.
func _gate_sides() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for g in Peninsula.HQ_GATES:
		var at := g * (RING.x / maxf(absf(g.x), absf(g.y)) - TOWER.x * 0.5 - 0.5)
		var side := Vector2(-g.y, g.x) * TOWER_SIDE
		for s in [-1.0, 1.0]:
			out.append(Vector3(at.x + side.x * s, 0, at.y + side.y * s))
	return out
