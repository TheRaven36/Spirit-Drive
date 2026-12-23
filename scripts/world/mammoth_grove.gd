class_name MammothGrove
extends Node3D
## Mammutwald im Westen des Insel-Tieflands: ein geschlossener Wald aus Riesenbaeumen so hoch wie die Kathedrale
## (120-160 m) ueber den ganzen Biom-Sektor, vom Steppenkrater bis zum Suedlager (~1.6 km).
## Dicke Staemme ohne Aeste bis weit oben, dann 4-5 dicke Aeste mit je 2-3 Laubballen: ueberall eine Haken-Bahn
## von Baum zu Baum (Abstand < Grapple-Reichweite), oben ein fast geschlossenes Dach, unten ein Wald aus Saeulen.
## Feste Weltposition wie Kathedrale und Steilwand (immer sichtbar, kein Zonen-Streaming).
## Wenige Baum-Formen (VARIANTS), je Form EIN MultiMesh Holz + EIN MultiMesh Laub; alle Kollisionen
## (Stamm-Zylinder, Ast-Kapseln, Laub-Kugeln) in EINEM StaticBody3D. Frei bleiben: Lichtungen an den
## Zonen-Ankern (CLEAR), Wasser, Wueste, Kueste und Massiv (Island.open_ground).

## Wuchsgebiet (x, z, Breite, Tiefe); Raster der Baeume (m) und Verwacklung je Zelle (Anteil): dicht und
## gleichmaessig, ohne Klumpen und ohne grosse Luecken.
const AREA := Island.GROVE_AREA
const CELL := 48.0
const JITTER := 0.3
## Hoechstens so weit (m, Fusspunkte) zum naechsten Baum: unter der Grapple-Reichweite (70 m).
const REACH := 66.0
## Umriss und Lichtungen: Biom-Gewicht (Island.GROVE) plus Rauschen (Strukturgroesse m) ueber der Schwelle ->
## verrauschter Waldrand am Sektor-Rand, innen nur vereinzelte Lichtungen.
const PATCHES := Vector2(260.0, 0.62)
## Lichtungen (x, z, Radius): Zonen-Anker Mammutwald, Kratersteppe, Suedlager.
const CLEAR: Array[Vector3] = [Vector3(-1150, 2750, 45), Vector3(-1150, 2050, 60), Vector3(-400, 3650, 90)]
## Form in Einheitsgroesse (BASE_H), je Baum skaliert auf TREE_H.
const BASE_H := 140.0
const TREE_H := Vector2(120.0, 160.0)
const VARIANTS := 3
## Stamm: Radius Fuss/Spitze, Wurzelanlauf (Faktor am Boden), Einsinken (m).
const TRUNK_R := Vector2(6.0, 2.0)
const FLARE := 1.7
const SINK := 4.0
## Aeste ab diesem Anteil der Hoehe; Laenge, Radius Ansatz/Spitze; Laubballen-Radius.
const BRANCH_FROM := 0.55
const BRANCH_LEN := Vector2(24.0, 34.0)
const BRANCH_R := Vector2(1.9, 0.8)
const CLUMP_R := Vector2(7.5, 11.0)
const BARK := Color(0.5, 0.33, 0.24)
const WOOD_BASE := Color(0.46, 0.4, 0.36)
const LEAVES := Color(0.13, 0.21, 0.12)

static var _spots: Array[Vector3] = []


func _ready() -> void:
	var body := StaticBody3D.new()
	body.name = "GroveBody"
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var placed: Array = []
	for v in VARIANTS:
		placed.append([])
	for p in spots():
		var s := rng.randf_range(TREE_H.x, TREE_H.y) / BASE_H
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p)
		placed[rng.randi() % VARIANTS].append([xf, s])
	for v in VARIANTS:
		var form := _variant(7 + v)
		_add_multimesh("Wood%d" % v, form.wood, placed[v], BoxCluster.stone_material(WOOD_BASE))
		_add_multimesh("Leaves%d" % v, form.leaves, placed[v], _leaves())
		for inst in placed[v]:
			_add_shapes(body, form, inst[0], inst[1])
	add_child(body)  # erst befuellen, dann einhaengen (sonst baut die Physik jede Shape einzeln ein)


## Standorte der Baeume (Fusspunkt am Gelaende), einmal verteilt und geteilt (auch fuer Tests).
static func spots() -> Array[Vector3]:
	if not _spots.is_empty():
		return _spots
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for i in int(AREA.size.x / CELL):
		for k in int(AREA.size.y / CELL):
			var q := AREA.position + (Vector2(i, k) + Vector2(0.5, 0.5)) * CELL
			q += Vector2(rng.randf_range(-JITTER, JITTER), rng.randf_range(-JITTER, JITTER)) * CELL
			if _free(q):
				_spots.append(Vector3(q.x, Peninsula.height_field(q.x, q.y), q.y))
	_drop_loners()
	return _spots


## Einzelgaenger ohne Nachbarn in Hakenreichweite fallen weg (bis keiner mehr uebrig ist): jeder Baum
## gehoert zu einer Haken-Bahn.
static func _drop_loners() -> void:
	var changed := true
	while changed:
		var keep := _spots.filter(func(a: Vector3) -> bool:
				return _spots.any(func(b: Vector3) -> bool: return b != a and a.distance_to(b) <= REACH))
		changed = keep.size() != _spots.size()
		_spots.assign(keep)


static func _free(q: Vector2) -> bool:
	if not Island.open_ground(q.x, q.y) or _patch(q.x, q.y) < PATCHES.y:
		return false
	for c in CLEAR:
		if q.distance_to(Vector2(c.x, c.y)) < c.z:
			return false
	return true


## Waldmass an x/z: Biom-Gewicht + Rauschen -> verrauschter Waldrand, innen nur wenige Lichtungen.
static func _patch(x: float, z: float) -> float:
	return Island._sector(x, z, Island.GROVE) + Peninsula._fbm(x, z, PATCHES.x, 74)


# --- Form -------------------------------------------------------------------------
## Baum-Form in Einheitsgroesse: Holz (Stamm + Aeste), Laub (Ballen) und Kollisions-Teile
## (Segmente [a, b, Radius] fuer Stamm/Aeste, Kugeln [Mitte, Radius] fuer das Laub).
static func _variant(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * BASE_H * 0.03
	var axis := PackedVector3Array()
	for t in [0.0, 0.35, 0.7, 1.0]:
		axis.append(Vector3(0, -SINK + (BASE_H + SINK) * t, 0) + lean * t)
	var wood := [[_tube(axis, func(t: float) -> float: return _trunk_r(t), seed_value), Transform3D()]]
	var form := {"segments": [], "clumps": []}
	for i in 3:
		form.segments.append([axis[i], axis[i + 1], (_trunk_r(i / 3.0) + _trunk_r((i + 1) / 3.0)) * 0.5])
	var n := 4 + rng.randi() % 2
	for i in n:
		var f := lerpf(BRANCH_FROM, 0.9, float(i) / (n - 1)) + rng.randf_range(-0.03, 0.03)
		var a := i * 2.4 + rng.randf() * 0.6
		var base := Vector3(0, BASE_H * f, 0) + lean * f
		var dir := Vector3(cos(a), rng.randf_range(0.25, 0.5), sin(a)).normalized()
		var tip := base + dir * rng.randf_range(BRANCH_LEN.x, BRANCH_LEN.y)
		var pts := PackedVector3Array([base, base.lerp(tip, 0.55) + Vector3.UP * 2.5, tip])
		wood.append([_tube(pts, func(t: float) -> float: return lerpf(BRANCH_R.x, BRANCH_R.y, t), seed_value + i), Transform3D()])
		form.segments.append([base, tip, (BRANCH_R.x + BRANCH_R.y) * 0.5])
		_add_clumps(form, rng, base, tip)
	var top := axis[3]
	form.clumps.append([top + Vector3.UP * 4.0, CLUMP_R.y])
	form.clumps.append([top + Vector3(5, -3, 3), CLUMP_R.x])
	var leaves := []
	for k in form.clumps.size():
		var c: Array = form.clumps[k]
		leaves.append([OrganicMesh.boulder(c[1], 0.35, seed_value * 10 + k, Color.WHITE, 9), Transform3D(Basis(), c[0])])
	form["wood"] = OrganicMesh.merged(wood)
	form["leaves"] = OrganicMesh.merged(leaves)
	return form


## 2-3 Laubballen je Ast: an der Spitze, dazu seitlich/oben entlang des Asts.
static func _add_clumps(form: Dictionary, rng: RandomNumberGenerator, base: Vector3, tip: Vector3) -> void:
	var side := (tip - base).cross(Vector3.UP).normalized()
	form.clumps.append([tip + Vector3.UP * 2.0, rng.randf_range(CLUMP_R.x, CLUMP_R.y)])
	form.clumps.append([base.lerp(tip, 0.62) + Vector3.UP * 5.0 + side * 3.0, rng.randf_range(CLUMP_R.x, CLUMP_R.y) * 0.85])
	if rng.randf() < 0.5:
		form.clumps.append([base.lerp(tip, 0.82) - side * 5.0 + Vector3.UP * 3.0, CLUMP_R.x])


## Stammradius bei Anteil t der Hoehe: kraeftiger Wurzelanlauf unten, verjuengt nach oben.
static func _trunk_r(t: float) -> float:
	return lerpf(TRUNK_R.x, TRUNK_R.y, pow(t, 0.8)) * (1.0 + (FLARE - 1.0) * (1.0 - smoothstep(0.0, 0.1, t)))


## Facettierte Roehre durch points (geglaettet), Radius radius_at(Anteil der Laenge).
static func _tube(points: PackedVector3Array, radius_at: Callable, seed_value: int) -> ArrayMesh:
	var pts := OrganicMesh.sample(OrganicMesh.smooth_curve(points), 5.0)
	var radii := PackedFloat32Array()
	for i in pts.size():
		radii.append(radius_at.call(float(i) / (pts.size() - 1)))
	return OrganicMesh.tube(pts, radii, 10, 0.1, seed_value, BARK)


# --- Aufbau -------------------------------------------------------------------------
func _add_multimesh(mesh_name: String, mesh: ArrayMesh, instances: Array, mat: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = instances.size()
	for i in instances.size():
		var xf: Transform3D = instances[i][0]
		mm.set_instance_transform(i, xf.scaled_local(Vector3.ONE * instances[i][1]))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = mesh_name
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)


## Kollision eines Baums: Zylinder (Stamm), Kapseln (Aeste), Kugeln (Laub) – Groesse eingerechnet statt
## skalierter Shapes.
func _add_shapes(body: StaticBody3D, form: Dictionary, xf: Transform3D, s: float) -> void:
	for seg: Array in form.segments:
		var a: Vector3 = xf * (seg[0] * s)
		var b: Vector3 = xf * (seg[1] * s)
		var shape := CylinderShape3D.new()
		shape.radius = seg[2] * s
		shape.height = a.distance_to(b)
		_add_shape(body, shape, Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5))
	for c: Array in form.clumps:
		var sphere := SphereShape3D.new()
		sphere.radius = c[1] * s * 0.85
		_add_shape(body, sphere, Transform3D(Basis(), xf * (c[0] * s)))


static func _add_shape(body: StaticBody3D, shape: Shape3D, xf: Transform3D) -> void:
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = xf
	body.add_child(col)


static func _leaves() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = LEAVES
	mat.roughness = 1.0
	mat.rim_enabled = true
	mat.rim = 0.3
	return mat
