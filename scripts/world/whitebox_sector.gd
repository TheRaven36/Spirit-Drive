class_name WhiteboxSector
extends Node3D
## Whitebox-Sektor des Kleeblatt-Weltgeruests: Boden, Randwaende mit Toren an den Exits und
## Saeulen/Monolithe als Grapple-Anker – alles ein StaticBody3D + ein MultiMesh (Performance-Regel).
## Feste Geometrie, nach seed reproduzierbar (kein Terrain-Backen zur Laufzeit).
##
## Weltgrenze (lueckenlos): Randwaende immer WALL_HEADROOM hoeher als die hoechste Saeule, ueber jeder
##   Tor-Luecke ein Sturz ab GATE_HEIGHT (den Rest der Luecke dichtet der Torrahmen des Uebergangs ab),
##   oben eine unsichtbare Decke ("Boundary", nur BOUNDARY_LAYER: der Guardian prallt ab, der Haken
##   greift nicht) -> kein Herausfliegen, kein Abkuerzen ueber die Wand.
##
## Szenen-Konvention (vom SeamlessLoadingGate / WorldMapManager gelesen):
##   Exits/<Nachbar-ID>  Marker3D am Rand, Boden-Hoehe, +Z zeigt aus dem Sektor in den Uebergang.
##   Retreats/<Name>     optional: Rueckzugs-Ausbuchtung (Kampf-Arena) – Marker am Rand, +Z nach aussen;
##                       angeschlagene Gross-Monster ziehen sich dorthin zurueck (Ecosystem.plan_retreat).
##   Spawn               Ankunftspunkt (Schnellreise).
##   Camp                optional: HomebaseOutpost-Instanz; sichtbar/aktiv erst ab CampUnlockState.TIER_1.
##
## Zwei Stufen: "Geometry" = Grob-Stufe (Boden, Waende, die landmark_count hoechsten Saeulen – von weitem
##   lesbar), "Detail" = uebrige Saeulen/Anker-Cluster. Normal wird beides in _ready gebaut; ein Uebergang
##   (SeamlessLoadingGate) setzt beim Andocken build_detail_on_ready = false und ruft build_detail() erst
##   in der Naeherungszone – vorher existiert die Detail-Geometrie gar nicht (kein Speicher, keine Collision).

## Randwand mindestens so hoch und immer so weit ueber der hoechsten Saeule (kein Drueberschwingen).
const MIN_WALL_HEIGHT := 60.0
const WALL_HEADROOM := 25.0
const WALL_THICKNESS := 2.0
## Luecke in der Randwand um jeden Exit (Breite x Hoehe); darueber schliesst ein Sturz die Wand.
const GATE_GAP := 26.0
const GATE_HEIGHT := 30.0
## Rueckzugs-Ausbuchtung hinter der Randwand (Breite, Tiefe).
const ALCOVE_SIZE := Vector2(22, 16)
## Physik-Layer (Bitwert) der unsichtbaren Weltgrenze: Guardian-Maske ja, Greifhaken-Maske nein.
const BOUNDARY_LAYER := 2
## Saeulen halten so viel Abstand zu Exits, Spawn und Camp.
const CLEAR_RADIUS := 24.0
## Mindestabstand der Saeulen untereinander (Platz zum Schwingen).
const PILLAR_SPACING := 14.0
const EDGE_MARGIN := 10.0
const MAX_TRIES := 400
const COL_PILLAR := Color(1.15, 1.15, 1.2)
const STONE_SHADER := preload("res://assets/shaders/world_stone.gdshader")

@export var size := Vector2(160, 160)
@export var theme_color := Color(0.45, 0.47, 0.5)
@export var pillar_count := 8
## Hoehe (min, max) und Kantenlaenge der Saeulen/Monolithe.
@export var pillar_height := Vector2(14, 40)
@export var pillar_width := 4.0
@export var layout_seed := 1
## So viele der hoechsten Saeulen gehoeren zur Grob-Stufe (Landmarken).
@export var landmark_count := 2

var build_detail_on_ready := true
var _detail_boxes: Array[Dictionary] = []
var _detail_built := false


func _ready() -> void:
	var boxes: Array[Dictionary] = [_box(Vector3(0, -0.5, 0),
			Vector3(size.x + 2 * WALL_THICKNESS, 1, size.y + 2 * WALL_THICKNESS), Color.WHITE)]
	boxes.append_array(_wall_boxes())
	boxes.append_array(_alcove_boxes())
	var pillars := _pillar_boxes()
	pillars.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.size.y > b.size.y)
	boxes.append_array(pillars.slice(0, landmark_count))
	_detail_boxes = pillars.slice(landmark_count)
	add_box_cluster(self, "Geometry", boxes, theme_color)
	add_boundary(self, _ceiling_boxes())
	if build_detail_on_ready:
		build_detail()


## Detail-Stufe bauen (einmalig).
func build_detail() -> void:
	if _detail_built:
		return
	_detail_built = true
	if not _detail_boxes.is_empty():
		add_box_cluster(self, "Detail", _detail_boxes, theme_color)


func has_detail() -> bool:
	return _detail_built


## Box-Beschreibung fuer add_box_cluster (xf ohne Skalierung).
static func _box(pos: Vector3, box_size: Vector3, tint: Color, basis := Basis()) -> Dictionary:
	return {"xf": Transform3D(basis, pos), "size": box_size, "color": tint}


## Viele Boxen als ein StaticBody3D (je eine Shape) + ein MultiMesh (Einheits-Box, skaliert).
## Auch von RockPassTransition genutzt.
static func add_box_cluster(parent: Node3D, cluster_name: String, boxes: Array[Dictionary],
		base_color: Color) -> StaticBody3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = boxes.size()
	for i in boxes.size():
		var xf: Transform3D = boxes[i].xf
		mm.set_instance_transform(i, Transform3D(xf.basis * Basis.from_scale(boxes[i].size), xf.origin))
		mm.set_instance_color(i, boxes[i].color)
	var body := _add_body(parent, cluster_name, boxes)
	var mat := ShaderMaterial.new()
	mat.shader = STONE_SHADER
	mat.set_shader_parameter("base_color", base_color)
	mat.set_shader_parameter("cell_size", 4.0)
	mat.set_shader_parameter("use_instance_tint", true)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = cluster_name + "Mesh"
	mmi.multimesh = mm
	mmi.material_override = mat
	parent.add_child(mmi)
	return body


## Unsichtbare Collision-Boxen nur auf BOUNDARY_LAYER (Weltgrenze, kein Mesh). Auch von den Uebergaengen genutzt.
static func add_boundary(parent: Node3D, boxes: Array[Dictionary]) -> StaticBody3D:
	var body := _add_body(parent, "Boundary", boxes)
	body.collision_layer = BOUNDARY_LAYER
	body.collision_mask = 0
	return body


static func _add_body(parent: Node3D, body_name: String, boxes: Array[Dictionary]) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	parent.add_child(body)
	for b in boxes:
		var shape := BoxShape3D.new()
		shape.size = b.size
		var col := CollisionShape3D.new()
		col.shape = shape
		col.transform = b.xf
		body.add_child(col)
	return body


func exits() -> Array[Marker3D]:
	return _markers("Exits")


func retreats() -> Array[Marker3D]:
	return _markers("Retreats")


func _markers(group_node: String) -> Array[Marker3D]:
	var out: Array[Marker3D] = []
	var node := get_node_or_null(group_node)
	if node != null:
		for c in node.get_children():
			if c is Marker3D:
				out.append(c)
	return out


## Randwand-Hoehe: nie niedriger als MIN_WALL_HEIGHT, immer WALL_HEADROOM ueber der hoechsten Saeule.
func wall_height() -> float:
	return maxf(MIN_WALL_HEIGHT, pillar_height.y + WALL_HEADROOM)


## Ruhepunkte (global) in der Mitte jeder Ausbuchtung – Ziel fuer angeschlagene Gross-Monster.
func retreat_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for m in retreats():
		out.append(m.global_transform * Vector3(0, 0, WALL_THICKNESS + ALCOVE_SIZE.y * 0.5))
	return out


# --- Randwaende --------------------------------------------------------------
## Je Kante: Wandstuecke zwischen den Luecken (Exits + Ausbuchtungen), ueber Exit-Luecken ein Sturz.
func _wall_boxes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var h := wall_height()
	for normal: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.RIGHT, Vector3.LEFT]:
		var tangent := Vector3(absf(normal.z), 0, absf(normal.x))
		var half := (size.x if normal.x != 0 else size.y) * 0.5
		var edge_len := (size.y if normal.x != 0 else size.x) + 2 * WALL_THICKNESS
		var base := normal * (half + WALL_THICKNESS * 0.5)
		var cuts: Array[float] = [-edge_len * 0.5]
		for gap in _gaps_on_edge(normal, half):
			cuts.append_array([gap.x - gap.y * 0.5, gap.x + gap.y * 0.5])
			if gap.y == GATE_GAP:
				out.append(_wall(base + tangent * gap.x, tangent, GATE_GAP, GATE_HEIGHT, h))
		cuts.append(edge_len * 0.5)
		for i in range(0, cuts.size(), 2):
			var seg := cuts[i + 1] - cuts[i]
			if seg > 0.0:
				out.append(_wall(base + tangent * (cuts[i] + seg * 0.5), tangent, seg, 0.0, h))
	return out


## Wandstueck der Laenge wall_len entlang tangent, von Hoehe from_y bis to_y.
func _wall(center: Vector3, tangent: Vector3, wall_len: float, from_y: float, to_y: float) -> Dictionary:
	var thick := Vector3(WALL_THICKNESS, to_y - from_y, WALL_THICKNESS)
	return _box(center + Vector3.UP * (from_y + to_y) * 0.5, thick + tangent * (wall_len - WALL_THICKNESS), Color.WHITE)


## Luecken auf dieser Kante als (Position entlang der Kante, Breite) – sortiert.
func _gaps_on_edge(normal: Vector3, half: float) -> Array[Vector2]:
	var tangent := Vector3(absf(normal.z), 0, absf(normal.x))
	var out: Array[Vector2] = []
	for m in exits():
		if absf(m.position.dot(normal) - half) < 1.0:
			out.append(Vector2(m.position.dot(tangent), GATE_GAP))
	for m in retreats():
		if absf(m.position.dot(normal) - half) < 1.0:
			out.append(Vector2(m.position.dot(tangent), ALCOVE_SIZE.x))
	out.sort()
	return out


## Ausbuchtung hinter der Wand-Luecke: Boden, Seiten- und Rueckwand in voller Wandhoehe.
func _alcove_boxes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var h := wall_height()
	var t := WALL_THICKNESS
	var depth := ALCOVE_SIZE.y + t
	var outer := ALCOVE_SIZE.x + 2 * t
	for m in retreats():
		var xf := m.transform
		out.append(_box(xf * Vector3(0, -0.5, (depth + t) * 0.5), Vector3(outer, 1, depth + t), Color.WHITE, xf.basis))
		out.append(_box(xf * Vector3(0, h * 0.5, depth + t * 0.5), Vector3(outer, h, t), Color.WHITE, xf.basis))
		for side in [-1.0, 1.0]:
			out.append(_box(xf * Vector3(side * (ALCOVE_SIZE.x + t) * 0.5, h * 0.5, depth * 0.5),
					Vector3(t, h, depth), Color.WHITE, xf.basis))
	return out


## Decke ueber Sektor und Ausbuchtungen (unsichtbar, nur Weltgrenze).
func _ceiling_boxes() -> Array[Dictionary]:
	var h := wall_height() + 0.5
	var out: Array[Dictionary] = [_box(Vector3(0, h, 0),
			Vector3(size.x + 2 * WALL_THICKNESS, 1, size.y + 2 * WALL_THICKNESS), Color.WHITE)]
	var depth := ALCOVE_SIZE.y + 2 * WALL_THICKNESS
	for m in retreats():
		out.append(_box(m.transform * Vector3(0, h, depth * 0.5),
				Vector3(ALCOVE_SIZE.x + 2 * WALL_THICKNESS, 1, depth), Color.WHITE, m.transform.basis))
	return out


# --- Saeulen / Monolithe -----------------------------------------------------
func _pillar_boxes() -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed
	var keep_clear := _keep_clear_points()
	var placed: Array[Vector3] = []
	var out: Array[Dictionary] = []
	var tries := 0
	while out.size() < pillar_count and tries < MAX_TRIES:
		tries += 1
		var p := Vector3(rng.randf_range(-0.5, 0.5) * (size.x - 2 * EDGE_MARGIN), 0,
				rng.randf_range(-0.5, 0.5) * (size.y - 2 * EDGE_MARGIN))
		if _near(p, keep_clear, CLEAR_RADIUS) or _near(p, placed, PILLAR_SPACING):
			continue
		var h := rng.randf_range(pillar_height.x, pillar_height.y)
		out.append(_box(p + Vector3.UP * h * 0.5, Vector3(pillar_width, h, pillar_width), COL_PILLAR))
		placed.append(p)
	return out


static func _near(p: Vector3, points: Array[Vector3], radius: float) -> bool:
	return points.any(func(c: Vector3) -> bool: return Vector2(c.x - p.x, c.z - p.z).length() < radius)


func _keep_clear_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for m in exits() + retreats():
		out.append(m.position)
	for n in ["Spawn", "Camp"]:
		var node := get_node_or_null(n) as Node3D
		if node != null:
			out.append(node.position)
	return out
