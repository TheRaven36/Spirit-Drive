class_name SeamlessLoadingGate
extends Node3D
## Asynchrones Loading Gate zwischen zwei Sektoren (Seite A = EntryAnchor, B = ExitAnchor).
## Gemeinsame Basis aller Uebergaenge (OrganicTransitionTunnel, RockPassTransition, SlopedCaveShortcut);
## diese liefern nur die Geometrie: _curve_points() = Mittellinie des Durchgangs, _build_geometry().
##
## Ablauf (Fortschritt = naechster Kurven-Offset des Guardians):
##   1. Guardian betritt den Durchgang an Seite X -> Ziel-Szene der anderen Seite wird per
##      ResourceLoader.load_threaded_request im Hintergrund geladen.
##   2. Ab unload_fraction der Laenge (Standard BEND_FRACTION, ausser Sicht) wird das Areal an Seite X entladen (queue_free),
##      Barriere X schliesst (dahinter ist nichts mehr).
##   3. Sobald THREAD_LOAD_LOADED: Szene an der Zielseite andocken, Barriere oeffnet. Ein WhiteboxSector
##      dockt dabei nur als Grob-Stufe an (Boden, Waende, Landmarken); die Detail-Stufe wird erst ab
##      detail_fraction der Laenge (Naeherung, Standard: Mitte) gebaut.
##   Rueckweg symmetrisch. Immer nur das aktive Areal bleibt im Speicher.
##
## Andocken: Hat das Areal einen Marker "Exits/<Sektor der Gegenseite>" (Exits liegt im Ursprung),
##   landet dieser Marker genau auf dem Anker – Marker-+Z zeigt aus dem Sektor in den Uebergang.
##   Ohne Marker landet der Areal-Ursprung auf dem Anker.
## Sperre (block_type != NONE): Ein Hindernis fuellt beide Eingaenge (direkt hinter dem Tor), das Gate
##   laedt nichts. unlock_gate() raeumt es weg (Fels/Gestruepp sacken weg, der Clash-Baum stuerzt um).
## Torrahmen: Die Uebergaenge dichten an beiden Enden die Tor-Luecke der Sektor-Randwand ab
##   (mouth_size/mouth_transform: Platte quer zum Weg, nur der Durchgang bleibt offen) -> keine Ritze
##   zwischen Sektor und Uebergang, durch die man aus der Welt fallen koennte.
## Einbahnstrasse (one_way_from): nur wer von dieser Seite kommt, loest Laden/Entladen aus. Am anderen
##   Eingang liegt Geroell; wer durchkommt, stoesst es weg (open_shortcut) -> danach beidseitig.
## Umkehr: Wer nach dem Entladen der Herkunft umdreht, bekommt sie neu geladen (_turn_back).

signal area_loaded(end: int, area: Node3D)
signal area_unloaded(end: int)
signal gate_unlocked
## Einbahn-Abkuerzung von innen geoeffnet (Geroell weg) – ab jetzt beidseitig begehbar.
signal shortcut_opened

enum End { A, B }

## Areal wird entladen, sobald der Guardian diesen Anteil der Laenge von seiner Seite zurueckgelegt hat.
const BEND_FRACTION := 0.35
## Kehrt der Guardian nach dem Entladen bis auf diesen Anteil zur Herkunft zurueck, wird sie neu geladen
## (kleiner als BEND_FRACTION -> kein Hin-und-her-Laden an der Schwelle).
const RETURN_FRACTION := 0.2
## Weiter als capture * LEAVE_FACTOR vom Weg entfernt = Durchgang verlassen (Reset, Teleport, Absturz).
const LEAVE_FACTOR := 2.0
## Erst so tief im Durchgang zaehlt der Guardian als "drin" (m ab Ende).
const ENTER_MARGIN := 3.0
const WALL := 1.0
const COL_BARRIER := Color(0.3, 0.85, 1.0, 0.35)
const BLOCK_DEPTH := 4.0
## Hindernisse sitzen so weit hinter dem Tor (m ab Ende) – direkt am Eingang, nicht in der Mitte.
const BLOCK_END_OFFSET := 6.0
## Einbahn: so nah am Ausgang (m) stoesst der Guardian das Geroell von innen weg.
const RUBBLE_OPEN_DISTANCE := 20.0
const PILE_SINK_TIME := 0.9
const BLOCK_COLORS := {
	SectorLink.GateBlockType.ROCK_BLOCK: Color(0.45, 0.42, 0.4),
	SectorLink.GateBlockType.BURNABLE_GROWTH: Color(0.25, 0.42, 0.12),
	SectorLink.GateBlockType.CLASH_TREE: Color(0.42, 0.28, 0.16),
}
const TREE_RADIUS := 1.5
const TREE_FALL_TIME := 1.2
## Torrahmen: Rand um die Tor-Luecke, Plattendicke, Lage (m ab Ende, innerhalb der 2 m dicken Randwand).
const FRAME_MARGIN := 4.0
const FRAME_THICKNESS := 1.5
const FRAME_OFFSET := 1.0

@export var scene_a := ""
@export var scene_b := ""
## Sektor-IDs der beiden Seiten (fuer Exit-Marker und WorldMapManager; leer = ohne Marker andocken).
@export var sector_a: StringName
@export var sector_b: StringName
## Bereits geladene Areale beim Start (leer = nicht geladen).
@export var area_a_path: NodePath
@export var area_b_path: NodePath
@export var guardian_path: NodePath
## Innerer Querschnitt (Breite, Hoehe). Die Kurve laeuft mittig, der Boden liegt Hoehe/2 darunter.
@export var cross_section := Vector2(24, 18)
## Energie-Barriere an den Enden (Breite, Hoehe ab Boden).
@export var door_size := Vector2(10, 10)
@export var block_type := SectorLink.GateBlockType.NONE
## Herkunft wird entladen, sobald der Guardian diesen Anteil der Laenge zurueckgelegt hat.
@export var unload_fraction := BEND_FRACTION
## Abstand zur Mittellinie, bis zu dem der Guardian als "drin" zaehlt (0 = aus cross_section).
## Offene Uebergaenge brauchen mehr, sonst faellt man beim Schwingen ueber den Waenden "heraus".
@export var capture_radius := 0.0
## -1 = beide Richtungen, sonst nur von dieser Seite (End.A / End.B).
@export var one_way_from := -1
## Ab diesem Anteil des Wegs (von der Herkunft aus) baut das Ziel seine Detail-Stufe.
@export var detail_fraction := 0.5

var curve: Curve3D
var length := 0.0
## Seite, von der der Guardian gerade durch den Durchgang reist (-1 = nicht drin).
var travel_from := -1
## Dieser Durchgang laedt/entlaedt (false = Einbahnstrasse aus der falschen Richtung betreten).
var _pass_active := false
var _origin_unloaded := false
## Letzter Kurven-Offset des Guardians im Durchgang (0 = Ende A, also "am Ende").
var _last_progress := 0.0
## Tiefster Punkt der Mittellinie (lokal) – einmal berechnet, die Absturz-Rettung fragt jeden Frame.
var _lowest_point := Vector3.ZERO

var _areas: Array[Node3D] = [null, null]
var _loading: Array[bool] = [false, false]
var _barriers: Array[StaticBody3D] = []
## Hindernis je Eingang (Sperre oder Einbahn-Geroell), null = frei.
var _piles: Array[StaticBody3D] = []
var _guardian: Node3D

@onready var _anchors: Array[Marker3D] = [$EntryAnchor, $ExitAnchor]


func _ready() -> void:
	curve = make_curve(_curve_points(), 0.0)
	length = curve.get_baked_length()
	for p in curve.get_baked_points():
		if p.y < _lowest_point.y:
			_lowest_point = p
	_guardian = get_node_or_null(guardian_path) as Node3D
	_areas[End.A] = get_node_or_null(area_a_path) as Node3D
	_areas[End.B] = get_node_or_null(area_b_path) as Node3D
	_build_geometry()
	for e in [End.A, End.B]:
		_barriers.append(_make_barrier(e))
		set_barrier_open(e, _areas[e] != null)
	_make_blocker()


## Mittellinie des Durchgangs (lokal; Start bei A Richtung +Z, Ende bei B Richtung +Z).
func _curve_points() -> Array:
	return [Vector3.ZERO, Vector3(0, 0, 10)]


## Waende/Anker des Durchgangs – von den Uebergaengen ueberschrieben.
func _build_geometry() -> void:
	pass


## Torrahmen (Breite, Hoehe): deckt die Tor-Luecke der Randwand und den ganzen Durchgang ab.
func mouth_size() -> Vector2:
	return Vector2(maxf(WhiteboxSector.GATE_GAP, cross_section.x) + 2 * FRAME_MARGIN,
			maxf(WhiteboxSector.GATE_HEIGHT, cross_section.y) + FRAME_MARGIN)


## Mitte der Rahmen-Platte am Ende end (lokal): quer zum Weg, Unterkante 1 m unter dem Boden.
func mouth_transform(end: int) -> Transform3D:
	var f := curve.sample_baked_with_rotation(FRAME_OFFSET if end == End.A else length - FRAME_OFFSET)
	var y := -cross_section.y * 0.5 - 1.0 + (mouth_size().y + 1.0) * 0.5
	return Transform3D(f.basis, f * Vector3(0, y, 0))


## Torrahmen fuer CSG-Roehren: volle Platten (Union) vor der Innen-Roehre einhaengen -> deren
## Subtraktion schneidet den Durchgang heraus, der Rest der Tor-Luecke bleibt dicht.
func _add_mouth_plates(tube: CSGCombiner3D, inner: CSGShape3D, mat: Material) -> void:
	for end in [End.A, End.B]:
		var plate := CSGBox3D.new()
		plate.name = "Mouth" + ("A" if end == End.A else "B")
		plate.size = Vector3(mouth_size().x, mouth_size().y + 1.0, FRAME_THICKNESS)
		plate.transform = mouth_transform(end)
		plate.material = mat
		tube.add_child(plate)
		tube.move_child(plate, inner.get_index())


## Tiefster Boden des Durchgangs (global) – fuer die Absturz-Rettung des WorldMapManagers.
func lowest_floor_y() -> float:
	return to_global(_lowest_point).y - cross_section.y * 0.5


## Glatte Kurve durch pts (Bezier-Griffe nach Catmull-Rom). ext verlaengert beide Enden.
## Ohne Up-Vektoren: Die gebackenen Up-Vektoren drehen sich in der S-Kurve auf (Tor B war ~60 Grad
## gerollt -> Roehrenboden 2 m unter der Torschwelle = von innen nicht passierbar). Ohne sie bleibt
## der Rahmen aufrecht (Welt-Y).
## Erstes/letztes Segment gerade (Tangente auf die Endrichtung projiziert): sonst taucht die Kurve
## hinter dem Tor unter den Sektor-Boden (Stufe an der Torschwelle).
static func make_curve(points: Array, ext: float) -> Curve3D:
	var pts := points.duplicate()
	pts[0] = (pts[0] as Vector3) - Vector3(0, 0, ext)
	pts[-1] = (pts[-1] as Vector3) + Vector3(0, 0, ext)
	var n := pts.size()
	var c := Curve3D.new()
	c.up_vector_enabled = false
	for i in n:
		var t: Vector3 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]) / 6.0
		if n > 3 and i == 1:
			t = _end_handle(t, pts[1] - pts[0])
		elif n > 3 and i == n - 2:
			t = _end_handle(t, pts[n - 1] - pts[n - 2])
		c.add_point(pts[i], -t, t)
	return c


## Griff am Endstueck: entlang der Endrichtung, hoechstens 3/4 des Endstuecks (sonst laeuft die
## Kurve bei langen Folgesegmenten ueber den Startpunkt zurueck).
static func _end_handle(t: Vector3, end_segment: Vector3) -> Vector3:
	return t.project(end_segment).limit_length(end_segment.length() * 0.75)


# --- Barrieren ---------------------------------------------------------------
## Energie-Barriere direkt hinter dem Ende (Tor-gross, Boden = Durchgangs-Boden).
func _make_barrier(end: int) -> StaticBody3D:
	var off := 1.0 if end == End.A else length - 1.0
	var frame := curve.sample_baked_with_rotation(off)
	var body := StaticBody3D.new()
	body.name = "Barrier" + ("A" if end == End.A else "B")
	var door_center := frame.basis.y * (door_size.y - cross_section.y) * 0.5
	body.transform = Transform3D(frame.basis, frame.origin + door_center)
	var size := Vector3(door_size.x, door_size.y, 0.4)
	body.add_child(_box_shape(size))
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = COL_BARRIER
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size.x, size.y, 0.2)
	body.add_child(_mesh_instance(mesh, mat))
	add_child(body)
	return body


func set_barrier_open(end: int, open: bool) -> void:
	var b := _barriers[end]
	b.visible = not open
	(b.get_child(0) as CollisionShape3D).set_deferred("disabled", open)


func is_barrier_open(end: int) -> bool:
	return not _barriers[end].visible


# --- Sperre (GateBlockType) + Einbahn-Geroell -----------------------------------
## Sperre: an BEIDEN Eingaengen (BLOCK_END_OFFSET hinter dem Tor) – man laeuft nie in eine Sackgasse,
## sondern sieht das Hindernis sofort. Fels/Gestruepp = Haufen aus Brocken, der den ganzen Querschnitt
## fuellt (Collision); Clash-Baum: stehender Stamm am Rand + unsichtbare Sperre (Abbruchkante).
## Einbahnstrasse: Am falschen Eingang liegt Geroell (gleicher Haufen). Wer aus der richtigen Richtung
## kommt, stoesst es von innen weg (open_shortcut) -> die Abkuerzung ist ab dann beidseitig offen.
func _make_blocker() -> void:
	for e in [End.A, End.B]:
		var pile: StaticBody3D = null
		if is_blocked():
			pile = _make_pile(e, block_type)
		elif _is_rubble_end(e):
			pile = _make_pile(e, SectorLink.GateBlockType.ROCK_BLOCK)
			pile.name = "Rubble"
		_piles.append(pile)


func _is_rubble_end(end: int) -> bool:
	return one_way_from != -1 and end != one_way_from


func _make_pile(end: int, type: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Blocker" + ("A" if end == End.A else "B")
	body.transform = curve.sample_baked_with_rotation(BLOCK_END_OFFSET if end == End.A else length - BLOCK_END_OFFSET)
	body.add_child(_box_shape(Vector3(cross_section.x, cross_section.y, BLOCK_DEPTH)))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = BLOCK_COLORS[type]
	mat.roughness = 1.0
	if type == SectorLink.GateBlockType.CLASH_TREE:
		body.add_child(_make_tree(mat))
	else:
		mat.vertex_color_use_as_albedo = true
		body.add_child(_make_boulders(mat, end))
	add_child(body)
	return body


## Haufen aus unregelmaessigen Brocken (ein MultiMesh) – sieht aus wie ein Felssturz, den man spaeter
## wegraeumen/durchbohren muss.
func _make_boulders(mat: Material, seed_value: int) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 + seed_value
	var xfs := _boulder_transforms(rng)
	var mesh := SphereMesh.new()
	mesh.radial_segments = 7
	mesh.rings = 4
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, Color.WHITE * rng.randf_range(0.75, 1.15))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Boulders"
	mmi.multimesh = mm
	mmi.material_override = mat
	return mmi


## Brocken-Reihen ueber den ganzen Querschnitt: unten gross, nach oben kleiner, zufaellig gedreht/gestaucht.
func _boulder_transforms(rng: RandomNumberGenerator) -> Array[Transform3D]:
	var r := clampf(cross_section.x / 7.0, 1.4, 3.2)
	var xfs: Array[Transform3D] = []
	var y := -cross_section.y * 0.5 + r * 0.6
	while y < cross_section.y * 0.5:
		var rr := r * lerpf(1.0, 0.55, (y + cross_section.y * 0.5) / cross_section.y)
		var x := -cross_section.x * 0.5
		while x < cross_section.x * 0.5:
			var sc := Vector3(rng.randf_range(0.9, 1.4), rng.randf_range(0.7, 1.1), rng.randf_range(0.9, 1.3)) * rr
			var basis := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
			var pos := Vector3(x + rng.randf_range(-0.3, 0.3) * rr, y + rng.randf_range(-0.2, 0.2) * rr,
					rng.randf_range(-0.3, 0.3) * BLOCK_DEPTH)
			xfs.append(Transform3D(basis * Basis.from_scale(sc), pos))
			x += rr * 1.5
		y += rr * 1.1
	return xfs


## Stamm-Pivot am Fuss (Boden, rechter Rand) -> Umstuerzen = Drehung um die Laengsachse.
func _make_tree(mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = "Tree"
	pivot.position = Vector3(cross_section.x * 0.4, -cross_section.y * 0.5, 0)
	var mesh := CylinderMesh.new()
	mesh.top_radius = TREE_RADIUS * 0.7
	mesh.bottom_radius = TREE_RADIUS
	mesh.height = cross_section.x * 0.9
	var trunk := _mesh_instance(mesh, mat)
	trunk.position.y = mesh.height * 0.5
	pivot.add_child(trunk)
	return pivot


func is_blocked() -> bool:
	return block_type != SectorLink.GateBlockType.NONE


## Hindernis am Eingang end (Sperre oder Einbahn-Geroell), null = frei.
func pile_at(end: int) -> StaticBody3D:
	return _piles[end] if end < _piles.size() and is_instance_valid(_piles[end]) else null


## Gibt den Durchgang frei (Story-/Monster-Fortschritt): Collision weg, Hindernis weg bzw. Baum faellt.
## Eine Einbahnstrasse behaelt ihr Geroell am falschen Eingang.
func unlock_gate() -> void:
	if not is_blocked():
		return
	var was := block_type
	block_type = SectorLink.GateBlockType.NONE
	for e in [End.A, End.B]:
		if pile_at(e) == null:
			continue
		if _is_rubble_end(e):
			_clear_pile(e)
			_piles[e] = _make_pile(e, SectorLink.GateBlockType.ROCK_BLOCK)
			_piles[e].name = "Rubble"
		elif was == SectorLink.GateBlockType.CLASH_TREE:
			(_piles[e].get_child(0) as CollisionShape3D).set_deferred("disabled", true)
			create_tween().tween_property(_piles[e].get_node("Tree"), "rotation:z", PI * 0.5, TREE_FALL_TIME)
		else:
			_clear_pile(e)
	gate_unlocked.emit()


## Einbahnstrasse aus der richtigen Richtung durchquert: Geroell am Ausgang wegstossen -> beidseitig offen.
func open_shortcut() -> void:
	if one_way_from == -1 or is_blocked():
		return
	var e := _other(one_way_from)
	one_way_from = -1
	_clear_pile(e)
	shortcut_opened.emit()


## Collision sofort weg, die Brocken sacken in den Boden und verschwinden.
func _clear_pile(end: int) -> void:
	var pile := pile_at(end)
	_piles[end] = null
	if pile == null:
		return
	pile.name = "Cleared"
	(pile.get_child(0) as CollisionShape3D).set_deferred("disabled", true)
	var tw := create_tween()
	tw.tween_property(pile, "position", pile.position - pile.basis.y * cross_section.y, PILE_SINK_TIME) \
			.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(pile.queue_free)


# --- Loading Gate ------------------------------------------------------------
## Geladenes Areal der Seite (null, wenn entladen – auch schon im Frame des queue_free).
func area(end: int) -> Node3D:
	var a := _areas[end]
	return a if is_instance_valid(a) and not a.is_queued_for_deletion() else null


func is_loading(end: int) -> bool:
	return _loading[end]


func sector_at(end: int) -> StringName:
	return sector_a if end == End.A else sector_b


## Kurven-Offset des Punkts (m ab Seite A), -1 = nicht im Durchgang.
func progress_of(world_pos: Vector3) -> float:
	var local := to_local(world_pos)
	var off := curve.get_closest_offset(local)
	var inside := local.distance_to(curve.sample_baked(off)) <= _capture() \
			and off > ENTER_MARGIN and off < length - ENTER_MARGIN
	return off if inside else -1.0


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_guardian) or is_blocked():
		return
	_update_details()
	var p := progress_of(_guardian.global_position)
	if p < 0.0:
		# An einem Ende verlassen (oder weit weg, z. B. Reset/Teleport) beendet den Durchgang; wer
		# mitten drin herausschwingt (offene Paesse), setzt ihn beim Wiedereintritt fort.
		if _near_end(_last_progress) or _distance_to_path(_guardian.global_position) > _capture() * LEAVE_FACTOR:
			travel_from = -1
		return
	_last_progress = p
	if travel_from == -1:
		_enter(End.A if p < length * 0.5 else End.B)
	if not _pass_active:
		return
	var travelled := p if travel_from == End.A else length - p
	if one_way_from == travel_from and travelled >= length - RUBBLE_OPEN_DISTANCE:
		open_shortcut()
	if _origin_unloaded and travelled < length * RETURN_FRACTION:
		_turn_back()
	elif travelled >= length * unload_fraction and area(travel_from) != null:
		_unload(travel_from)
		_origin_unloaded = true


func _capture() -> float:
	return capture_radius if capture_radius > 0.0 else maxf(cross_section.x, cross_section.y) * 0.5 + WALL


func _distance_to_path(world_pos: Vector3) -> float:
	var local := to_local(world_pos)
	return local.distance_to(curve.get_closest_point(local))


func _near_end(p: float) -> bool:
	return minf(p, length - p) <= length * RETURN_FRACTION


## Eintritt von side: Gegenseite vorladen – ausser bei einer Einbahnstrasse aus der falschen Richtung.
func _enter(side: int) -> void:
	travel_from = side
	_origin_unloaded = false
	_pass_active = one_way_from == -1 or one_way_from == side
	if _pass_active:
		_request(_other(side))


## Umkehr nach dem Entladen der Herkunft: Herkunft neu laden, die Gegenseite wird zur neuen Herkunft
## (und nach BEND_FRACTION entladen). Sonst stuende man vor der geschlossenen Barriere.
func _turn_back() -> void:
	_request(travel_from)
	travel_from = _other(travel_from)
	_origin_unloaded = false


func _process(_delta: float) -> void:
	for e in [End.A, End.B]:
		if _loading[e]:
			_poll(e)


func _request(end: int) -> void:
	if area(end) != null or _loading[end]:
		return
	ResourceLoader.load_threaded_request(_scene(end))
	_loading[end] = true


func _poll(end: int) -> void:
	var status := ResourceLoader.load_threaded_get_status(_scene(end))
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	_loading[end] = false
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		push_error("LoadingGate: %s konnte nicht geladen werden" % _scene(end))
		return
	var packed := ResourceLoader.load_threaded_get(_scene(end)) as PackedScene
	var node := packed.instantiate() as Node3D
	_prepare_area(node, end)
	# Lage vor add_child setzen -> Physik-Bodies entstehen direkt am Anker.
	node.transform = (get_parent() as Node3D).global_transform.affine_inverse() \
			* _anchors[end].global_transform * _dock_offset(node, end)
	get_parent().add_child(node)
	_areas[end] = node
	set_barrier_open(end, true)
	area_loaded.emit(end, node)


## Vor dem Andocken (vor _ready des Areals): weit entfernte Sektoren zuerst nur grob aufbauen.
func _prepare_area(node: Node3D, end: int) -> void:
	if node is WhiteboxSector and not _in_detail_zone(end):
		(node as WhiteboxSector).build_detail_on_ready = false


func _update_details() -> void:
	for e in [End.A, End.B]:
		var sector := area(e) as WhiteboxSector
		if sector != null and not sector.has_detail() and _in_detail_zone(e):
			sector.build_detail()


## Guardian ist nah genug an Seite end. Kurz herausgeschwungen zaehlt die letzte Position im Weg;
## ganz ausserhalb eines Durchgangs -> volle Details.
func _in_detail_zone(end: int) -> bool:
	if not is_instance_valid(_guardian):
		return true
	var p := progress_of(_guardian.global_position)
	if p < 0.0 and travel_from != -1:
		p = _last_progress
	if p < 0.0:
		return true
	var to_end := p if end == End.A else length - p
	return to_end <= length * (1.0 - detail_fraction)


## Marker "Exits/<Gegenseite>" des Areals auf den Anker legen (siehe Doc oben).
func _dock_offset(node: Node3D, end: int) -> Transform3D:
	var other := sector_at(_other(end))
	if other == &"":
		return Transform3D.IDENTITY
	var marker := node.get_node_or_null("Exits/" + str(other)) as Node3D
	return marker.transform.affine_inverse() if marker != null else Transform3D.IDENTITY


func _unload(end: int) -> void:
	_areas[end].queue_free()
	_areas[end] = null
	set_barrier_open(end, false)
	area_unloaded.emit(end)


func _scene(end: int) -> String:
	return scene_a if end == End.A else scene_b


func _other(end: int) -> int:
	return End.B if end == End.A else End.A


# --- Helfer ------------------------------------------------------------------
func _box_shape(size: Vector3) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	return col


func _mesh_instance(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
