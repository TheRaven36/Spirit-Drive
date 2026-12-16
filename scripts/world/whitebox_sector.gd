class_name WhiteboxSector
extends Node3D
## Whitebox-Areal der Kathedralen-Karte: Boden, Randwaende mit Toren an den Exits und ein Grundriss
## (layout) passend zum Ort – Kirchenschiff, Vorhof, Friedhof, Wald, Kueste, Fluss, Felsspirale, Hand, Dach
## oder freie Saeulen. Alles ein StaticBody3D + ein MultiMesh je Stufe (Performance-Regel).
## Feste Geometrie, nach seed reproduzierbar (kein Terrain-Backen zur Laufzeit).
## Grapple-Punkte bewusst verteilt statt flaechendeckend: Saeulen, Balken, Aeste, Wurzeln, Felsbaender.
## Nur Optik: Wasserflaeche (water_rect) und die ferne Silhouette von Kathedrale + Felsbogen
##   (backdrop_direction) ueber der Randwand – Orientierung und Groessenverhaeltnis. Im Vorhof ragt die
##   Fassade mit Tuermen und Fensterrose direkt hinter der Nordwand auf; im Kirchenschiff leuchten
##   Lanzettfenster und eine Fensterrose, durch die Lichtkegel (Volumen-Nebel) ins Schiff fallen.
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
const COL_BEAM := Color(0.95, 0.9, 0.85)
## Alpha 0 = Naturstein/Holz ohne Fugen (world_stone-Shader), sonst Mauerwerk.
const NATURAL := Color(1, 1, 1, 0)
const COL_WOOD := Color(1.05, 0.8, 0.6, 0)
const COL_ROCK := Color(0.85, 0.85, 0.82, 0)
const COL_CHARRED := Color(0.5, 0.45, 0.42)
const STONE_SHADER := preload("res://assets/shaders/world_stone.gdshader")
## Kirchenschiff: Saeulenreihen bei +-NAVE_ROW * Breite, Abstand, frei bleibende Enden, Anteil eingestuerzter Saeulen.
const NAVE_ROW := 0.3
const NAVE_SPACING := 30.0
const NAVE_END := 34.0
const BROKEN_SHARE := 0.3
const BEAM := 3.0
## Gotischer Spitzbogen zwischen zwei Saeulen: Kaempfer (Anteil Saeulenhoehe), Stich (Anteil Spannweite).
const ARCH_SPRING := 0.55
const ARCH_RISE := 0.6
## Fenster im Kirchenschiff: Lanzette (Breite, Hoehe) ab LANCET_Y * Wandhoehe; Fensterrose (Radius,
## Mitte als Anteil der Wandhoehe), Masswerk (Speichen ueber den Durchmesser, Rahmen-Steine).
const LANCET := Vector2(5, 34)
const LANCET_Y := 0.45
const ROSE_RADIUS := 16.0
const ROSE_Y := 0.68
const ROSE_SPOKES := 4
const ROSE_RIM := 12
## Glas: warmes Seitenlicht, kuehle Rose (Kontrast statt Stilbruch); Leuchtkraft.
const LANCET_GLASS := Color(1.0, 0.8, 0.5)
const ROSE_GLASS := Color(0.55, 0.6, 1.0)
const GLASS_ENERGY := 5.0
## Lichtkegel durch jedes SHAFT_EVERY-te Fenster: Oeffnungswinkel, Licht- und Nebel-Staerke (sichtbarer
## Kegel), Abfall mit der Entfernung (klein = Strahl reicht bis zum Boden).
const SHAFT_EVERY := 3
const SHAFT_ANGLE := 9.0
const SHAFT_ENERGY := 6.0
const SHAFT_FOG := 6.0
const SHAFT_FALLOFF := 0.25
## Vorhof: Umfassungsmauer (5 m) bei FORECOURT_RING * Groesse, Abschnittslaenge, Anteil eingestuerzt.
const FORECOURT_RING := 0.36
const RING_HEIGHT := 5.0
const RING_SEGMENT := 14.0
const RING_COLLAPSE := 0.3
## Friedhof: Raster der Grabsteine (x, z) und Belegung.
const GRAVE_STEP := Vector2(6, 9)
const GRAVE_SHARE := 0.6
## Felsspirale: Kern-Kantenlaenge, Anzahl Felsbaender, Drehung je Band (rad).
const SPIRAL_CORE := 34.0
const SPIRAL_STEPS := 11
const SPIRAL_TURN := 0.75
## Dach: halbe Breite (Anteil der Sektorbreite), Neigung, Segmentlaenge, Anteil abgebrannter Segmente.
const ROOF_HALF := 0.28
const ROOF_PITCH := 0.55
const ROOF_SEGMENT := 20.0
const ROOF_BURNED := 0.25
## Dach-Tuerme: Galerie (Anteil Turmhoehe), Fiale (Hoehe, Kante) – bleibt unter der Decke.
const TOWER_GALLERY := 0.7
const PINNACLE := Vector2(14, 5)
## Wasser (nur Optik): Hoehe ueber dem Boden – knoecheltief, man watet hindurch.
const WATER_Y := 0.4
const WATER_COLOR := Color(0.06, 0.14, 0.17, 0.82)
## Ferne Silhouette: Abstand hinter der Randwand, Farbe, Bloecke des Felsbogens. Die Silhouette nimmt keinen
## Nebel an (im Volumen-Nebel waere sie unsichtbar): dunkler, beleuchteter Umriss – Silhouette vor Detail.
const BACKDROP_DISTANCE := 420.0
const BACKDROP_COLOR := Color(0.3, 0.31, 0.36)
## Fensterrose der Silhouette: Anteil der Leuchtkraft (ohne Nebel waere sie sonst grell).
const SILHOUETTE_GLOW := 0.3
const BACKDROP_ARC_BLOCKS := 14
## Kathedrale (Silhouette): Schiff (Breite, Hoehe, Laenge), Strebepfeiler je Seite, Fassade (Breite, Hoehe,
## Tiefe), Turm-Stufen (Hoehe, Kante) nach oben schmaler, Turmspitze (Hoehe, Kante), Fensterrose (Radius, Hoehe).
const NAVE_HULL := Vector3(90, 120, 260)
const BUTTRESSES := 5
const FACADE := Vector3(110, 170, 12)
const TOWER_TIERS: Array[Vector2] = [Vector2(140, 36), Vector2(70, 28), Vector2(45, 20)]
const SPIRE := Vector2(90, 10)
const FACADE_ROSE := Vector2(26, 115)
## Vorhof: Fassade so weit hinter der Nordwand; Unterkante so weit unter der Wandkrone (von innen
## verdeckt, liegt ueber den Uebergaengen nach Norden).
const FACADE_GAP := 20.0
const FACADE_SINK := 20.0

## Grundriss der Geometrie im Inneren (statt freier Saeulen).
enum Layout { PILLARS, NAVE, FORECOURT, GRAVEYARD, FOREST, COAST, RIVER, ROCK_SPIRAL, HAND, ROOF }

@export var size := Vector2(160, 160)
@export var theme_color := Color(0.45, 0.47, 0.5)
@export var pillar_count := 8
## Hoehe (min, max) und Kantenlaenge der Saeulen/Monolithe.
@export var pillar_height := Vector2(14, 40)
@export var pillar_width := 4.0
@export var layout_seed := 1
## So viele der hoechsten Saeulen gehoeren zur Grob-Stufe (Landmarken).
@export var landmark_count := 2
@export var layout := Layout.PILLARS
## Boden und Randwaende als Naturstein (Wald, Fels, Kueste) statt Mauerwerk (Kathedrale, Ruinen).
@export var natural_ground := false
## Wasserflaeche (Meer, Fluss, Sumpf) als Rechteck im Grundriss (x/z); leer = kein Wasser.
@export var water_rect := Rect2()
## Richtung (x/z) zur Kathedrale: dort ragt ihre Silhouette samt Felsbogen hinter der Randwand auf. Null = keine.
@export var backdrop_direction := Vector2.ZERO

var build_detail_on_ready := true
var _detail_boxes: Array[Dictionary] = []
var _detail_built := false


func _ready() -> void:
	var boxes: Array[Dictionary] = [_box(Vector3(0, -0.5, 0),
			Vector3(size.x + 2 * WALL_THICKNESS, 1, size.y + 2 * WALL_THICKNESS), _ground_tint())]
	boxes.append_array(_wall_boxes())
	boxes.append_array(_alcove_boxes())
	var pillars := _feature_boxes()
	pillars.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.size.y > b.size.y)
	boxes.append_array(pillars.slice(0, landmark_count))
	_detail_boxes = pillars.slice(landmark_count)
	add_box_cluster(self, "Geometry", boxes, theme_color)
	add_boundary(self, _ceiling_boxes())
	_build_water()
	_build_backdrop()
	if layout == Layout.NAVE:
		_build_nave_windows()
	elif layout == Layout.FORECOURT:
		_build_facade()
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


## Balken von a nach b (Aeste, Wurzeln, Streben, Treibholz) mit quadratischem Querschnitt thick.
static func _beam(a: Vector3, b: Vector3, thick: float, tint: Color) -> Dictionary:
	var dir := (b - a).normalized()
	var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
	return _box((a + b) * 0.5, Vector3(thick, thick, a.distance_to(b)), tint, Basis.looking_at(dir, up))


## Viele Boxen als ein StaticBody3D (je eine Shape) + ein MultiMesh (Einheits-Box, skaliert).
## Auch von RockPassTransition genutzt.
static func add_box_cluster(parent: Node3D, cluster_name: String, boxes: Array[Dictionary],
		base_color: Color) -> StaticBody3D:
	var body := _add_body(parent, cluster_name, boxes)
	parent.add_child(_box_mesh(cluster_name + "Mesh", boxes, base_color))
	return body


## Ein MultiMesh (1 Draw Call) aus Einheits-Boxen im Welt-Stein-Material.
static func _box_mesh(mesh_name: String, boxes: Array[Dictionary], base_color: Color) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = boxes.size()
	for i in boxes.size():
		var xf: Transform3D = boxes[i].xf
		mm.set_instance_transform(i, Transform3D(xf.basis * Basis.from_scale(boxes[i].size), xf.origin))
		mm.set_instance_color(i, boxes[i].color)
	var mat := ShaderMaterial.new()
	mat.shader = STONE_SHADER
	mat.set_shader_parameter("base_color", base_color)
	mat.set_shader_parameter("cell_size", 4.0)
	mat.set_shader_parameter("use_instance_tint", true)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = mesh_name
	mmi.multimesh = mm
	mmi.material_override = mat
	return mmi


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
	return _box(center + Vector3.UP * (from_y + to_y) * 0.5, thick + tangent * (wall_len - WALL_THICKNESS), _ground_tint())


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
		out.append(_box(xf * Vector3(0, -0.5, (depth + t) * 0.5), Vector3(outer, 1, depth + t), _ground_tint(), xf.basis))
		out.append(_box(xf * Vector3(0, h * 0.5, depth + t * 0.5), Vector3(outer, h, t), _ground_tint(), xf.basis))
		for side in [-1.0, 1.0]:
			out.append(_box(xf * Vector3(side * (ALCOVE_SIZE.x + t) * 0.5, h * 0.5, depth * 0.5),
					Vector3(t, h, depth), _ground_tint(), xf.basis))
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


# --- Grundrisse ------------------------------------------------------------------
func _feature_boxes() -> Array[Dictionary]:
	match layout:
		Layout.NAVE:
			return _nave_boxes()
		Layout.FORECOURT:
			return _forecourt_boxes()
		Layout.GRAVEYARD:
			return _graveyard_boxes()
		Layout.FOREST:
			return _forest_boxes()
		Layout.COAST:
			return _coast_boxes()
		Layout.RIVER:
			return _river_boxes()
		Layout.ROCK_SPIRAL:
			return _spiral_boxes()
		Layout.HAND:
			var out := _spiral_boxes()
			out.append_array(_hand_boxes())
			return out
		Layout.ROOF:
			return _roof_boxes()
	return _pillar_boxes()


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed
	return rng


## Bis zu count freie Bodenpunkte (Abstand zu Exits/Spawn/Camp und untereinander) in area (leer = ganzer Boden).
func _scatter(rng: RandomNumberGenerator, count: int, spacing: float, area := Rect2()) -> Array[Vector3]:
	if area.size == Vector2.ZERO:
		area = Rect2(-size * 0.5 + Vector2.ONE * EDGE_MARGIN, size - Vector2.ONE * 2.0 * EDGE_MARGIN)
	var keep_clear := _keep_clear_points()
	var out: Array[Vector3] = []
	for i in MAX_TRIES:
		if out.size() >= count:
			break
		var p := Vector3(rng.randf_range(area.position.x, area.end.x), 0, rng.randf_range(area.position.y, area.end.y))
		if not _near(p, keep_clear, CLEAR_RADIUS) and not _near(p, out, spacing):
			out.append(p)
	return out


func _ground_tint() -> Color:
	return NATURAL if natural_ground else Color.WHITE


## Freie Saeulen (Ruinen) bzw. Felsnadeln (natural_ground).
func _pillar_boxes() -> Array[Dictionary]:
	var rng := _rng()
	var out: Array[Dictionary] = []
	var tint := COL_ROCK if natural_ground else COL_PILLAR
	for p in _scatter(rng, pillar_count, PILLAR_SPACING):
		var h := rng.randf_range(pillar_height.x, pillar_height.y)
		out.append(_box(p + Vector3.UP * h * 0.5, Vector3(pillar_width, h, pillar_width), tint))
	return out


## Kirchenschiff: zwei Reihen riesiger Saeulen (ein Teil eingestuerzt und verkohlt), Querbalken und
## Spitzboegen zwischen intakten Saeulen zum Schwingen und Entlanghangeln, umgestuerzte Saeulentrommeln.
func _nave_boxes() -> Array[Dictionary]:
	var rng := _rng()
	var out: Array[Dictionary] = []
	var keep_clear := _keep_clear_points()
	var x := size.x * NAVE_ROW
	var n := int((size.y - 2.0 * NAVE_END) / NAVE_SPACING) + 1
	var tops := {}  # Vector2i(Seite, Index) -> Hoehe der Saeule
	for i in n:
		var z := -size.y * 0.5 + NAVE_END + i * NAVE_SPACING
		for side in [-1, 1]:
			var h := rng.randf_range(pillar_height.x, pillar_height.y)
			var tint := COL_PILLAR
			if rng.randf() < BROKEN_SHARE:
				h *= rng.randf_range(0.25, 0.55)
				tint = COL_CHARRED
			if _near(Vector3(side * x, 0, z), keep_clear, CLEAR_RADIUS):
				continue
			tops[Vector2i(side, i)] = h
			out.append(_box(Vector3(side * x, h * 0.5, z), Vector3(pillar_width, h, pillar_width), tint))
	var intact := pillar_height.x * 0.8
	for key: Vector2i in tops:
		var h: float = tops[key]
		var z := -size.y * 0.5 + NAVE_END + key.y * NAVE_SPACING
		var other: float = tops.get(Vector2i(-key.x, key.y), 0.0)
		if key.x == -1 and minf(h, other) >= intact:
			out.append(_box(Vector3(0, minf(h, other) - BEAM, z), Vector3(2.0 * x, BEAM, BEAM), COL_BEAM))
		var next: float = tops.get(Vector2i(key.x, key.y + 1), 0.0)
		if minf(h, next) >= intact:
			out.append_array(_pointed_arch(Vector3(key.x * x, minf(h, next) * ARCH_SPRING, z), NAVE_SPACING))
	for p in _scatter(rng, pillar_count, PILLAR_SPACING):
		var d := pillar_width * 0.8
		out.append(_box(p + Vector3.UP * d * 0.5, Vector3(d, d, rng.randf_range(10, 18)), COL_PILLAR,
				Basis(Vector3.UP, rng.randf() * TAU)))
	return out


## Spitzbogen von a in +Z ueber span: zwei Balken bis zum Scheitel (Hangel- und Grapple-Kanten).
static func _pointed_arch(a: Vector3, span: float) -> Array[Dictionary]:
	var apex := a + Vector3(0, span * ARCH_RISE, span * 0.5)
	var out: Array[Dictionary] = [_beam(a, apex, BEAM, COL_BEAM), _beam(apex, a + Vector3(0, 0, span), BEAM, COL_BEAM)]
	return out


## Vorhof: 5 m hohe Umfassungsmauer (Abschnitte, teils eingestuerzt, offen vor jedem Tor), Torboegen
## und Mauerreste im Hof, vier Obelisken als Landmarken.
func _forecourt_boxes() -> Array[Dictionary]:
	var rng := _rng()
	var out: Array[Dictionary] = []
	var keep_clear := _keep_clear_points()
	var ring := size * FORECOURT_RING
	for normal: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.RIGHT, Vector3.LEFT]:
		var tangent := Vector3(absf(normal.z), 0, absf(normal.x))
		var r := ring.x if normal.x != 0 else ring.y
		var reach := ring.y if normal.x != 0 else ring.x
		var t := -reach
		while t < reach:
			var c := normal * r + tangent * (t + RING_SEGMENT * 0.5)
			t += RING_SEGMENT
			if rng.randf() < RING_COLLAPSE or _near(c, keep_clear, CLEAR_RADIUS) or _faces_exit(c, normal, tangent):
				continue
			out.append(_box(c + Vector3.UP * RING_HEIGHT * 0.5, Vector3(1.5, RING_HEIGHT, 1.5)
					+ tangent * (RING_SEGMENT - 1.5), COL_PILLAR))
	for corner: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
		var p := corner * Vector3(ring.x, 0, ring.y) * 0.75
		out.append(_box(p + Vector3.UP * pillar_height.y * 0.5, Vector3(5, pillar_height.y, 5), COL_PILLAR))
	for p in _scatter(rng, pillar_count, PILLAR_SPACING * 2.0, Rect2(-ring * 0.6, ring * 1.2)):
		out.append_array(_arch(p, rng.randf() * PI, rng.randf_range(pillar_height.x * 0.5, pillar_height.x)))
	return out


## Liegt das Mauerstueck vor einem Tor derselben Seite? (Dann bleibt dort ein Durchgang.)
func _faces_exit(c: Vector3, normal: Vector3, tangent: Vector3) -> bool:
	return exits().any(func(m: Marker3D) -> bool:
		return m.position.dot(normal) > 0.0 and absf(m.position.dot(tangent) - c.dot(tangent)) < GATE_GAP)


## Torbogen: zwei Pfosten + Sturz, um yaw gedreht.
func _arch(p: Vector3, yaw: float, h: float) -> Array[Dictionary]:
	var b := Basis(Vector3.UP, yaw)
	var w := 12.0
	var out: Array[Dictionary] = [
		_box(p + b.x * w * 0.5 + Vector3.UP * h * 0.5, Vector3(2.5, h, 2.5), COL_PILLAR, b),
		_box(p - b.x * w * 0.5 + Vector3.UP * h * 0.5, Vector3(2.5, h, 2.5), COL_PILLAR, b),
		_box(p + Vector3.UP * (h + 1.25), Vector3(w + 2.5, 2.5, 2.5), COL_BEAM, b),
	]
	return out


## Friedhof: Reihen schiefer Grabsteine, Gruefte, Mausoleums-Tuerme (Landmarken), tote Baeume.
func _graveyard_boxes() -> Array[Dictionary]:
	var rng := _rng()
	var out: Array[Dictionary] = []
	var keep_clear := _keep_clear_points()
	var half := size * 0.5 - Vector2.ONE * 2.0 * EDGE_MARGIN
	var x := -half.x
	while x < half.x:
		var z := -half.y
		while z < half.y:
			var p := Vector3(x, 0, z)
			z += GRAVE_STEP.y
			if rng.randf() > GRAVE_SHARE or _near(p, keep_clear, CLEAR_RADIUS * 0.5):
				continue
			var h := rng.randf_range(1.2, 2.2)
			var tilt := Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25)) * Basis(Vector3.FORWARD, rng.randf_range(-0.2, 0.2))
			out.append(_box(p + Vector3.UP * h * 0.5, Vector3(1.0, h, 0.35), COL_PILLAR, tilt))
		x += GRAVE_STEP.x
	var crypts := _scatter(rng, pillar_count, PILLAR_SPACING * 2.0)
	for i in crypts.size():
		var p := crypts[i]
		out.append(_box(p + Vector3.UP * 3.0, Vector3(8, 6, 11), COL_PILLAR, Basis(Vector3.UP, rng.randf() * PI)))
		if i % 2 == 0:
			var h := rng.randf_range(pillar_height.x, pillar_height.y)
			out.append(_box(p + Vector3.UP * h * 0.5, Vector3(3, h, 3), COL_PILLAR))
		else:
			out.append_array(_dead_tree(p + Vector3(9, 0, 0), rng))
	return out


func _dead_tree(p: Vector3, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var h := rng.randf_range(10, 16)
	var out: Array[Dictionary] = [_box(p + Vector3.UP * h * 0.5, Vector3(1.4, h, 1.4), COL_WOOD)]
	for i in 2:
		var yaw := rng.randf() * TAU
		var from := p + Vector3.UP * h * rng.randf_range(0.55, 0.9)
		out.append(_beam(from, from + Vector3(cos(yaw), 0.6, sin(yaw)) * 6.0, 0.8, COL_WOOD))
	return out


## Wald: dicke Staemme mit weit ausladenden Aesten und Bogen-Wurzeln (natuerliche Grapple-/Hangel-Punkte).
func _forest_boxes() -> Array[Dictionary]:
	var rng := _rng()
	var out: Array[Dictionary] = []
	for p in _scatter(rng, pillar_count, PILLAR_SPACING * 1.5):
		var h := rng.randf_range(pillar_height.x, pillar_height.y)
		out.append(_box(p + Vector3.UP * h * 0.5, Vector3(pillar_width, h, pillar_width), COL_WOOD))
		for i in 3:
			var yaw := rng.randf() * TAU
			var dir := Vector3(cos(yaw), 0, sin(yaw))
			var from := p + Vector3.UP * h * rng.randf_range(0.45, 0.85)
			out.append(_beam(from, from + dir * rng.randf_range(9, 15) + Vector3.UP * 4.0, 1.4, COL_WOOD))
		var root_yaw := rng.randf() * TAU
		var root_dir := Vector3(cos(root_yaw), 0, sin(root_yaw))
		var apex := p + root_dir * 7.0 + Vector3.UP * 6.0
		out.append(_beam(p + root_dir * 2.0 + Vector3.UP * 2.0, apex, 2.0, COL_WOOD))
		out.append(_beam(apex, p + root_dir * 13.0 - Vector3.UP * 0.5, 2.0, COL_WOOD))
	return out


## Kueste: Brandungsfelsen im Wasser (Landmarken), Findlinge am Ufer, Treibholz, Felsvorspruenge an der Landwand.
func _coast_boxes() -> Array[Dictionary]:
	var rng := _rng()
	var out: Array[Dictionary] = []
	for p in _scatter(rng, ceili(pillar_count * 0.5), PILLAR_SPACING * 2.0, water_rect.grow(-EDGE_MARGIN)):
		var h := rng.randf_range(pillar_height.x, pillar_height.y)
		var w := rng.randf_range(pillar_width, pillar_width * 1.8)
		out.append(_box(p + Vector3.UP * h * 0.5, Vector3(w, h, w * 0.8), COL_ROCK, Basis(Vector3.UP, rng.randf() * PI)))
	for p in _scatter(rng, pillar_count, PILLAR_SPACING):
		if water_rect.has_point(Vector2(p.x, p.z)):
			continue
		var s := rng.randf_range(3, 8)
		out.append(_box(p + Vector3.UP * s * 0.3, Vector3(s, s * 0.8, s * 1.2), COL_ROCK,
				Basis(Vector3.UP, rng.randf() * PI) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3))))
		var yaw := rng.randf() * TAU
		out.append(_beam(p + Vector3(6, 0.5, 0), p + Vector3(6, 0.5, 0) + Vector3(cos(yaw), 0, sin(yaw)) * 10.0, 0.9, COL_WOOD))
	out.append_array(_wall_ledges(rng, -_water_side()))
	return out


## Fluss: Wasserlauf (water_rect), quer liegende Baumstaemme als Bruecken, Felsvorspruenge ueber dem Wasser,
## Uferfelsen als Landmarken.
func _river_boxes() -> Array[Dictionary]:
	var rng := _rng()
	var out: Array[Dictionary] = []
	var keep_clear := _keep_clear_points()
	var bank := water_rect.size.x * 0.5 + 4.0
	var cx := water_rect.get_center().x
	var z := -size.y * 0.5 + 30.0
	while z < size.y * 0.5 - 30.0:
		var y := rng.randf_range(1.0, 3.0)
		if not _near(Vector3(cx, 0, z), keep_clear, CLEAR_RADIUS):
			out.append(_beam(Vector3(cx - bank - 3.0, y, z), Vector3(cx + bank + 3.0, y + rng.randf_range(-1, 1), z), 1.6, COL_WOOD))
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var ledge_y := rng.randf_range(pillar_height.x * 0.5, pillar_height.x)
		var post := Vector3(cx + side * (bank + 10.0), 0, z + 12.0)
		z += rng.randf_range(28, 40)
		if _near(post, keep_clear, CLEAR_RADIUS):
			continue
		out.append(_box(Vector3(cx + side * (bank + 2.0), ledge_y, post.z), Vector3(14, 3, 9), COL_ROCK))
		out.append(_box(post + Vector3.UP * ledge_y * 0.5, Vector3(5, ledge_y, 5), COL_ROCK))
	for p in _scatter(rng, pillar_count, PILLAR_SPACING):
		if absf(p.x - cx) < bank + 14.0:
			continue
		var h := rng.randf_range(pillar_height.x, pillar_height.y)
		out.append(_box(p + Vector3.UP * h * 0.5, Vector3(pillar_width, h, pillar_width * 1.4), COL_ROCK,
				Basis(Vector3.UP, rng.randf() * PI)))
	return out


## Felsbogen: massiver Felskern in der Mitte, um den sich Felsbaender spiralfoermig nach oben winden
## (Aufstieg + Absprungkanten), dazu Felszacken am Rand.
func _spiral_boxes() -> Array[Dictionary]:
	var rng := _rng()
	var top := pillar_height.y
	var out: Array[Dictionary] = [_box(Vector3.UP * top * 0.5, Vector3(SPIRAL_CORE, top, SPIRAL_CORE), COL_ROCK,
			Basis(Vector3.UP, 0.5))]
	for i in SPIRAL_STEPS:
		var a := i * SPIRAL_TURN
		var dir := Vector3(cos(a), 0, sin(a))
		var y := lerpf(4.0, top - 6.0, float(i) / (SPIRAL_STEPS - 1))
		out.append(_box(dir * (SPIRAL_CORE * 0.5 + 7.0) + Vector3.UP * y, Vector3(10, 2.5, 18), COL_ROCK,
				Basis(Vector3.UP, -a)))
	var outer := Rect2(-size * 0.5 + Vector2.ONE * EDGE_MARGIN, size - Vector2.ONE * 2.0 * EDGE_MARGIN)
	for p in _scatter(rng, pillar_count, PILLAR_SPACING):
		if Vector2(p.x, p.z).length() < SPIRAL_CORE + 16.0 or not outer.has_point(Vector2(p.x, p.z)):
			continue
		var h := rng.randf_range(pillar_height.x * 0.4, pillar_height.x)
		out.append(_box(p + Vector3.UP * h * 0.5, Vector3(pillar_width, h, pillar_width * 1.3), COL_ROCK,
				Basis(Vector3.UP, rng.randf() * PI)))
	return out


## Die "schuetzende Hand": aus der Nordwand waechst ein Felsarm hoch und ragt als Felsplatte mit
## Fingern weit ueber das Areal – fest im Fels verankert, kein freies Schweben.
func _hand_boxes() -> Array[Dictionary]:
	var top := pillar_height.y
	var wrist := Vector3(0, top * 0.5, -size.y * 0.5 + 14.0)
	var palm := Vector3(0, top * 0.85, -size.y * 0.5 + 44.0)
	var out: Array[Dictionary] = [
		_box(wrist, Vector3(30, top, 24), COL_ROCK),
		_box(palm, Vector3(46, 8, 52), COL_ROCK, Basis(Vector3.RIGHT, -0.08)),
	]
	for i in 4:
		var x := (i - 1.5) * 11.0
		var root := palm + Vector3(x, -2.0, 24.0)
		out.append(_beam(root, root + Vector3(x * 0.3, -9.0, 26.0), 5.0, COL_ROCK))
	return out


## Kathedraldach: Satteldach in Segmenten (manche abgebrannt -> Loecher), Strebebogen zu aeusseren
## Pfeilern, zwei Tuerme mit Galerie und Fiale als Landmarken.
func _roof_boxes() -> Array[Dictionary]:
	var rng := _rng()
	var out: Array[Dictionary] = []
	var w := size.x * ROOF_HALF
	var ridge := pillar_height.x
	var eave := ridge - w * tan(ROOF_PITCH)
	var slab := Vector3(w / cos(ROOF_PITCH), 1.5, ROOF_SEGMENT)
	var z := -size.y * 0.5 + 40.0
	while z < size.y * 0.5 - 30.0:
		for side in [-1.0, 1.0]:
			if rng.randf() < ROOF_BURNED:
				continue
			out.append(_box(Vector3(side * w * 0.5, (ridge + eave) * 0.5, z), slab, COL_PILLAR,
					Basis(Vector3.FORWARD, side * ROOF_PITCH)))
			var pier := Vector3(side * (w + 16.0), 0, z)
			out.append(_box(pier + Vector3.UP * (eave + 8.0) * 0.5, Vector3(4, eave + 8.0, 4), COL_PILLAR))
			out.append(_beam(pier + Vector3.UP * (eave - 2.0), Vector3(side * w, eave - 4.0, z), 2.0, COL_BEAM))
		z += ROOF_SEGMENT
	for side in [-1.0, 1.0]:
		var tower := Vector3(side * w * 0.6, 0, -size.y * 0.5 + 18.0)
		var top := pillar_height.y
		out.append(_box(tower + Vector3.UP * top * 0.5, Vector3(12, top, 12), COL_PILLAR))
		out.append(_box(tower + Vector3.UP * top * TOWER_GALLERY, Vector3(20, 2, 20), COL_BEAM))
		out.append(_box(tower + Vector3.UP * (top + PINNACLE.x * 0.5), Vector3(PINNACLE.y, PINNACLE.x, PINNACLE.y), COL_PILLAR))
	return out


## Felsvorspruenge entlang der Randwand mit Normale normal (Hangel-/Grapple-Punkte in Hoehe).
func _wall_ledges(rng: RandomNumberGenerator, normal: Vector3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var keep_clear := _keep_clear_points()
	var tangent := Vector3(absf(normal.z), 0, absf(normal.x))
	var half := (size.x if normal.x != 0 else size.y) * 0.5
	var reach := (size.y if normal.x != 0 else size.x) * 0.5 - 20.0
	var t := -reach
	while t < reach:
		var y := rng.randf_range(pillar_height.x * 0.5, pillar_height.x)
		var foot := normal * (half - 4.0) + tangent * t
		t += rng.randf_range(26, 38)
		if not _near(foot, keep_clear, CLEAR_RADIUS):
			out.append(_box(foot + Vector3.UP * y, Vector3(8, 2.5, 8) + tangent * 6.0, COL_ROCK))
	return out


## Achse, auf deren Seite das Wasser liegt (Landwand = Gegenseite).
func _water_side() -> Vector3:
	var c := water_rect.get_center()
	if absf(c.x) > absf(c.y):
		return Vector3(signf(c.x), 0, 0)
	return Vector3(0, 0, signf(c.y) if c.y != 0.0 else 1.0)


# --- Nur Optik: Wasser + ferne Silhouette ----------------------------------------
func _build_water() -> void:
	if water_rect.size == Vector2.ZERO:
		return
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = WATER_COLOR
	mat.roughness = 0.05
	mat.metallic = 0.3
	var plane := PlaneMesh.new()
	plane.size = water_rect.size
	plane.material = mat
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(water_rect.get_center().x, WATER_Y, water_rect.get_center().y)
	add_child(mi)


## Kathedrale (Schiff, Fassade mit Tuermen, Vierungsturm) und der Felsbogen, der sich darueber
## schwingt – weit hinter der Randwand, ohne Collision, als dunkle Silhouette ohne Nebel.
func _build_backdrop() -> void:
	if backdrop_direction == Vector2.ZERO:
		return
	var dir := Vector3(backdrop_direction.x, 0, backdrop_direction.y).normalized()
	var c := dir * (maxf(size.x, size.y) * 0.5 + BACKDROP_DISTANCE)
	var front := c - dir * NAVE_HULL.z * 0.5
	var boxes := _nave_hull_boxes(c, dir)
	boxes.append_array(_facade_boxes(front, dir, 0.0))
	boxes.append_array(_arc_boxes(c, dir))
	_add_silhouette("Backdrop", boxes, front, dir)


## Vorhof: die Fassade ragt direkt hinter der Nordwand auf (erst ab der Wandkrone sichtbar).
func _build_facade() -> void:
	var dir := Vector3.FORWARD
	var front := dir * (size.y * 0.5 + WALL_THICKNESS + FACADE_GAP)
	_add_silhouette("Facade", _facade_boxes(front, dir, wall_height() - FACADE_SINK), front, dir)


## Nur Optik: Silhouette ohne Collision, Schatten und Nebel + leuchtende Fensterrose vor der Fassade.
func _add_silhouette(node_name: String, boxes: Array[Dictionary], front: Vector3, dir: Vector3) -> void:
	var mmi := _box_mesh(node_name, boxes, BACKDROP_COLOR)
	mmi.material_override = _silhouette_material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	var rose := _rose_window(FACADE_ROSE.x, ROSE_GLASS, true)
	rose.transform = Transform3D(Basis.looking_at(dir), front - dir + Vector3.UP * FACADE_ROSE.y)
	add_child(rose)


## Schiff mit Satteldach, Vierungsturm, Strebepfeiler mit Strebeboegen (c = Mitte am Boden).
func _nave_hull_boxes(c: Vector3, dir: Vector3) -> Array[Dictionary]:
	var side := dir.cross(Vector3.UP)
	var face := Basis.looking_at(dir)
	var ridge := NAVE_HULL.x * 0.7
	var out: Array[Dictionary] = [
		_box(c + Vector3.UP * NAVE_HULL.y * 0.5, NAVE_HULL, COL_PILLAR, face),
		_box(c + Vector3.UP * NAVE_HULL.y, Vector3(ridge, ridge, NAVE_HULL.z), COL_PILLAR, face * Basis(Vector3.BACK, PI * 0.25)),
		_box(c + dir * NAVE_HULL.z * 0.15 + Vector3.UP * NAVE_HULL.y * 1.4, Vector3(30, 100, 30), COL_PILLAR, face),
	]
	for k in BUTTRESSES:
		var along := dir * ((k + 0.5) / BUTTRESSES - 0.5) * NAVE_HULL.z * 0.9
		for s: float in [-1.0, 1.0]:
			var pier := c + along + side * s * NAVE_HULL.x * 0.85
			out.append(_box(pier + Vector3.UP * NAVE_HULL.y * 0.375, Vector3(10, NAVE_HULL.y * 0.75, 10), COL_PILLAR, face))
			out.append(_beam(pier + Vector3.UP * NAVE_HULL.y * 0.7, c + along + side * s * NAVE_HULL.x * 0.5
					+ Vector3.UP * NAVE_HULL.y * 0.92, 6.0, COL_PILLAR))
	return out


## Fassade mit Giebel ab Hoehe base, links ein Turm mit Spitze, rechts der abgebrochene (asymmetrisch).
## front = Mitte der Fassade am Boden, dir zeigt ins Schiff.
func _facade_boxes(front: Vector3, dir: Vector3, base: float) -> Array[Dictionary]:
	var side := dir.cross(Vector3.UP)
	var face := Basis.looking_at(dir)
	var wall := front + dir * FACADE.z * 0.5
	var out: Array[Dictionary] = [_span(wall, Vector2(FACADE.x, FACADE.z), base, FACADE.y, face),
			_box(wall + Vector3.UP * FACADE.y, Vector3(FACADE.x * 0.7, FACADE.x * 0.7, FACADE.z), COL_PILLAR,
				face * Basis(Vector3.BACK, PI * 0.25))]
	var tower := TOWER_TIERS[0].y
	for s: float in [-1.0, 1.0]:
		var foot := front + side * s * (FACADE.x + tower) * 0.5 + dir * tower * 0.5
		out.append_array(_tower_boxes(foot, face, base, s > 0.0))
	return out


## Turm in Stufen (nach oben schmaler) mit Spitze; broken: nach der zweiten Stufe abgebrochen, verkohlter Stumpf.
func _tower_boxes(foot: Vector3, face: Basis, base: float, broken: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var y := 0.0
	for tier in TOWER_TIERS.slice(0, 2 if broken else TOWER_TIERS.size()):
		if y + tier.x > base:
			out.append(_span(foot, Vector2(tier.y, tier.y), maxf(y, base), y + tier.x, face))
		y += tier.x
	if broken:
		out.append(_box(foot + Vector3.UP * (y + 8.0), Vector3(14, 26, 10), COL_CHARRED, face * Basis(Vector3.BACK, 0.5)))
	else:
		out.append(_span(foot, Vector2(SPIRE.y, SPIRE.y), y, y + SPIRE.x, face))
	return out


## Box mit Grundflaeche foot (x, z) von Hoehe from_y bis to_y.
static func _span(p: Vector3, foot: Vector2, from_y: float, to_y: float, basis: Basis) -> Dictionary:
	return _box(Vector3(p.x, (from_y + to_y) * 0.5, p.z), Vector3(foot.x, to_y - from_y, foot.y), COL_PILLAR, basis)


## Felsbogen, der sich ueber die Kathedrale schwingt (die "schuetzende Hand").
func _arc_boxes(c: Vector3, dir: Vector3) -> Array[Dictionary]:
	var side := dir.cross(Vector3.UP)
	var out: Array[Dictionary] = []
	for i in BACKDROP_ARC_BLOCKS:
		var t := PI * (i + 0.5) / BACKDROP_ARC_BLOCKS
		var p := c + side * cos(t) * 240.0 + Vector3.UP * sin(t) * 330.0 + dir * (40.0 + 60.0 * sin(t * 0.5))
		out.append(_box(p, Vector3(70, 70, 70), COL_ROCK, Basis(dir, t)))
	return out


# --- Nur Optik: Fenster + Lichtkegel im Kirchenschiff ----------------------------
## Lanzettfenster in beiden Seitenwaenden (zwischen den Saeulen, nicht ueber Luecken), Fensterrose ueber
## dem Nord-Tor; durch jedes SHAFT_EVERY-te Fenster und die Rose faellt ein Lichtkegel schraeg ins Schiff.
func _build_nave_windows() -> void:
	var h := wall_height()
	var glass: Array[Dictionary] = []
	var tip := Basis(Vector3.RIGHT, PI * 0.25)
	for i in int((size.y - 2.0 * NAVE_END) / NAVE_SPACING):
		var z := -size.y * 0.5 + NAVE_END + (i + 0.5) * NAVE_SPACING
		for side: float in [-1.0, 1.0]:
			if _in_wall_gap(Vector3(side, 0, 0), z, LANCET.x):
				continue
			var p := Vector3(side * (size.x * 0.5 - 0.2), h * LANCET_Y + LANCET.y * 0.5, z)
			glass.append(_box(p, Vector3(0.4, LANCET.y, LANCET.x), Color.WHITE))
			glass.append(_box(p + Vector3.UP * LANCET.y * 0.5, Vector3(0.4, LANCET.x * 0.7, LANCET.x * 0.7), Color.WHITE, tip))
			if (i + int(side > 0.0)) % SHAFT_EVERY == 0:
				add_child(_light_shaft(p, Vector3(-side * size.x * 0.12, 0, z + NAVE_SPACING * 0.6), LANCET_GLASS))
	add_child(_glow_mesh("Windows", glass, LANCET_GLASS))
	var rose := _rose_window(ROSE_RADIUS, ROSE_GLASS, false)
	rose.position = Vector3(0, h * ROSE_Y, -size.y * 0.5 + 0.6)
	add_child(rose)
	add_child(_light_shaft(rose.position, Vector3(0, 0, -size.y * 0.15), ROSE_GLASS))


## Liegt t (entlang der Kante) mit der Breite width in einer Luecke der Randwand mit Normale normal?
func _in_wall_gap(normal: Vector3, t: float, width: float) -> bool:
	var half := (size.x if normal.x != 0 else size.y) * 0.5
	return _gaps_on_edge(normal, half).any(func(g: Vector2) -> bool: return absf(t - g.x) < (g.y + width) * 0.5 + 2.0)


## Fensterrose: leuchtende Glasscheibe mit Masswerk (Speichen, Nabe, Rahmen); Flaeche quer zu lokal Z.
## silhouette: Teil der Fern-Silhouette (ohne Nebel wie sie).
func _rose_window(radius: float, glass_color: Color, silhouette: bool) -> Node3D:
	var rose := Node3D.new()
	rose.name = "RoseWindow"
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.4
	var glass := _glass_material(glass_color)
	if silhouette:
		glass.disable_fog = true
		glass.emission_energy_multiplier *= SILHOUETTE_GLOW
	disc.material = glass
	var pane := MeshInstance3D.new()
	pane.mesh = disc
	pane.rotation.x = PI * 0.5
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rose.add_child(pane)
	var tracery: Array[Dictionary] = [_box(Vector3.ZERO, Vector3(radius * 0.3, radius * 0.3, 1.2), COL_PILLAR)]
	for k in ROSE_SPOKES:
		tracery.append(_box(Vector3.ZERO, Vector3(radius * 0.08, radius * 2.0, 1.2), COL_PILLAR, Basis(Vector3.BACK, PI * k / ROSE_SPOKES)))
	for k in ROSE_RIM:
		var a := TAU * k / ROSE_RIM
		tracery.append(_box(Vector3(cos(a), sin(a), 0) * radius, Vector3(radius * 0.56, radius * 0.1, 1.2), COL_PILLAR,
				Basis(Vector3.BACK, a + PI * 0.5)))
	var stone_mesh := _box_mesh("Tracery", tracery, theme_color)
	if silhouette:
		stone_mesh.material_override = _silhouette_material()
	stone_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rose.add_child(stone_mesh)
	return rose


## Leuchtende Glasflaechen (ein MultiMesh, keine Collision, kein Schatten).
static func _glow_mesh(mesh_name: String, boxes: Array[Dictionary], glass_color: Color) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BoxMesh.new()
	mm.instance_count = boxes.size()
	for i in boxes.size():
		var xf: Transform3D = boxes[i].xf
		mm.set_instance_transform(i, Transform3D(xf.basis * Basis.from_scale(boxes[i].size), xf.origin))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = mesh_name
	mmi.multimesh = mm
	mmi.material_override = _glass_material(glass_color)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi


## Dunkler Stein ohne Nebel (Instanz-Farbe als Toenung).
static func _silhouette_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = BACKDROP_COLOR
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.disable_fog = true
	return mat


static func _glass_material(glass_color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.07, 0.06)
	mat.emission_enabled = true
	mat.emission = glass_color
	mat.emission_energy_multiplier = GLASS_ENERGY
	return mat


## Lichtkegel vom Fenster from schraeg zum Boden to (ohne Schatten; im Volumen-Nebel sichtbar).
static func _light_shaft(from: Vector3, to: Vector3, light_color: Color) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.name = "LightShaft"
	light.transform = Transform3D(Basis.looking_at(to - from), from)
	light.spot_range = from.distance_to(to) * 1.25
	light.spot_angle = SHAFT_ANGLE
	light.light_color = light_color.lerp(Color.WHITE, 0.5)
	light.light_energy = SHAFT_ENERGY
	light.light_volumetric_fog_energy = SHAFT_FOG
	light.spot_attenuation = SHAFT_FALLOFF
	light.shadow_enabled = false
	return light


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
