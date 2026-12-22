class_name ZoneProps
extends RefCounted
## Natuerliches Detail einer aktiven Zone statt Kasten-Platzhaltern: Baeume (gebogener Stamm + facettierte
## Krone), tote Baeume (Sumpf), Findlinge (Fels), Saeulenstuempfe mit umgestuerzter Trommel (Kathedralen-
## Bezirk, Hals), Sandsteinnadeln (Wueste, Haken-Anker), Nadelbaeume (Kueste, Hochland, Mischwald: Stamm +
## gestufte Nadel-Kegel mit ausgeschnittenem Rand per Alpha-Scissor-Textur, die einmal erzeugt wird). Je Form EIN MultiMesh, alle Kollisionen in EINEM StaticBody3D (Performance-Regel). Die Form-Meshes werden
## einmal gebaut und von allen Zonen geteilt (warm_up beim Start -> kein Bau-Ruckler beim Aktivieren).
## Baumkronen haben keine Kollision (Laub) – Haken greifen am Stamm.

## Anzahl je Tag; eine Zone bekommt die Summe ihrer Tags (Reihenfolge = Verbrauch der Streupunkte).
const COUNTS := {"forest": 36, "swamp": 14, "rock": 10, "mountain": 6, "ruins": 8, "dunes": 9, "conifer": 16}
## Baum: Stammradius, Hoehe; Krone (Radien); Groessen-Streuung.
const TREE := Vector2(1.4, 22)
const CROWN := Vector3(7, 5.5, 7)
const TREE_SCALE := Vector2(0.75, 1.3)
## Krone aus mehreren Laub-Ballen (x, y, z, Radius im Kronen-Raum): unregelmaessiger Umriss statt Lutscher.
const CROWN_BLOBS: PackedVector4Array = [
	Vector4(0, 0, 0, 0.75), Vector4(0.65, 0.1, 0.2, 0.55), Vector4(-0.6, 0.05, -0.4, 0.6),
	Vector4(0.1, 0.45, -0.55, 0.5), Vector4(-0.25, -0.2, 0.6, 0.5), Vector4(0.25, 0.55, 0.3, 0.45),
]
## Aeste vom Stamm in die seitlichen Ballen (Baum-Raum), Radius am Ansatz.
const BRANCHES := [
	[Vector3(0.4, 13, 0), Vector3(2.5, 17, 0.8), Vector3(4.5, 22, 1.4)],
	[Vector3(-0.2, 15, -0.3), Vector3(-2.5, 18.5, -1.5), Vector3(-4.2, 22, -2.8)],
]
const BRANCH_RADIUS := 0.6
## Toter Baum: Radius, Hoehe.
const DEAD := Vector2(1.0, 13)
## Findling: Radius-Bereich, Einsinken (Anteil), Kollisionsradius (Anteil), Hoehen-Streckung (min, max)
## und Schraeglage (rad) – stehende, kantige Brocken statt flacher Scheiben im Gras.
const BOULDER := Vector2(2.5, 6.5)
const SINK := 0.2
const BOULDER_HIT := 0.8
const BOULDER_STRETCH := Vector2(1.0, 1.7)
const BOULDER_TILT := 0.3
## Ruine: Saeulenradius, Hoehen-Bereich, umgestuerzte Trommel (Laenge).
const RUIN_RADIUS := 1.4
const RUIN_HEIGHT := Vector2(3, 11)
const RUIN_DRUM := 4.0
## Sandsteinnadel: Radius-, Hoehen-Bereich, Schraeglage (rad).
const NEEDLE_RADIUS := Vector2(3.0, 6.0)
const NEEDLE_HEIGHT := Vector2(18.0, 42.0)
const NEEDLE_TILT := 0.12
## Nadelbaum: Stammradius, Hoehe; Kegel-Stufen (Anzahl, Hoehe je Stufe als Anteil der Baumhoehe), unterster
## und oberster Stufen-Radius, Ansatz der untersten Stufe (Anteil), Kegel-Seiten; Groessen-Streuung.
const CONIFER := Vector2(0.7, 26.0)
const CONIFER_TIERS := 6
const TIER_HEIGHT := 0.3
const TIER_RADIUS := Vector2(6.0, 1.4)
const TIER_START := 0.22
const TIER_SIDES := 9
const CONIFER_SCALE := Vector2(0.7, 1.35)
## Nadel-Textur: Kantenlaenge (px), Laenge der Fransen am Stufenrand (Anteil), Wiederholung rundum.
const NEEDLE_TEX := 64
const FRINGE := 0.3
const NEEDLE_REPEAT := 3.0
const NEEDLES := Color(0.13, 0.2, 0.13)
const SANDSTONE := Color(0.95, 0.74, 0.5)
const WOOD := Color(0.62, 0.48, 0.36)
const DEAD_WOOD := Color(0.4, 0.36, 0.32)
const ROCK := Color(0.82, 0.8, 0.76)
const RUIN := Color(0.74, 0.71, 0.67)
const LEAVES := Color(0.12, 0.18, 0.11)
const STONE_BASE := Color(0.46, 0.44, 0.42)

static var _meshes := {}
## Nadel-Material einmal fuer alle Zonen (Textur erzeugen + Shader kompilieren nicht bei jedem Aufbau).
static var _needle_material: StandardMaterial3D

var _zone: Node3D
var _body: StaticBody3D
var _rng := RandomNumberGenerator.new()
var _placed := {}  # Mesh-Schluessel -> Array[Transform3D]


## Wie viele Streupunkte die Zone fuer ihr Detail braucht.
static func count(data: WorldSectorData) -> int:
	var n := 0
	for t in data.tags:
		n += COUNTS.get(t, 0)
	return n


## Form-Meshes vorab bauen (einmal pro Spielstart).
static func warm_up() -> void:
	for key in ["trunk", "dead", "crown", "boulder", "column", "needle", "fir", "fir_crown"]:
		_mesh(key)
	_needles()


## Detail an spots (Welt-Bodenpunkte, count(data) Stueck) unter zone aufbauen.
static func build(zone: Node3D, data: WorldSectorData, spots: Array[Vector3]) -> void:
	var props := ZoneProps.new()
	props._zone = zone
	props._rng.seed = hash(data.id)
	props._body = StaticBody3D.new()
	props._body.name = "Props"
	zone.add_child(props._body)
	var i := 0
	for tag in data.tags:
		for k in COUNTS.get(tag, 0):
			if i < spots.size():
				props._place(tag, spots[i] - zone.position)
			i += 1
	props._finish()


func _place(tag: String, p: Vector3) -> void:
	var yaw := Basis(Vector3.UP, _rng.randf() * TAU)
	match tag:
		"forest":
			var s := _rng.randf_range(TREE_SCALE.x, TREE_SCALE.y)
			var xf := Transform3D(yaw.scaled(Vector3.ONE * s), p)
			_add("trunk", xf)
			_add("crown", xf * Transform3D(Basis.from_scale(CROWN), Vector3.UP * TREE.y))
			_capsule(p, TREE.x * s, TREE.y * s)
		"conifer":
			var s := _rng.randf_range(CONIFER_SCALE.x, CONIFER_SCALE.y)
			var xf := Transform3D(yaw.scaled(Vector3.ONE * s), p)
			_add("fir", xf)
			_add("fir_crown", xf)
			_capsule(p, CONIFER.x * 1.4 * s, CONIFER.y * s)
		"swamp":
			_add("dead", Transform3D(yaw, p))
			_capsule(p, DEAD.x, DEAD.y)
		"rock", "mountain":
			var r := _rng.randf_range(BOULDER.x, BOULDER.y)
			var c := p - Vector3.UP * r * SINK
			var tilt := yaw * Basis(Vector3.RIGHT, _rng.randf_range(-BOULDER_TILT, BOULDER_TILT))
			var stretch := Vector3(r, r * _rng.randf_range(BOULDER_STRETCH.x, BOULDER_STRETCH.y), r * _rng.randf_range(0.7, 1.0))
			_add("boulder", Transform3D(tilt * Basis.from_scale(stretch), c))
			_sphere(c, r * BOULDER_HIT)
		"ruins":
			_ruin(p, yaw)
		"dunes":
			var r := _rng.randf_range(NEEDLE_RADIUS.x, NEEDLE_RADIUS.y)
			var h := _rng.randf_range(NEEDLE_HEIGHT.x, NEEDLE_HEIGHT.y)
			var tilt := yaw * Basis(Vector3.RIGHT, _rng.randf_range(-NEEDLE_TILT, NEEDLE_TILT))
			var foot := p - Vector3.UP * 2.0
			_add("needle", Transform3D(tilt.scaled(Vector3(r, h, r)), foot))
			var shape := CylinderShape3D.new()
			shape.radius = r * 0.75
			shape.height = h
			_collider(shape, foot + tilt * Vector3.UP * h * 0.5, tilt)


## Gebrochener Saeulenstumpf (leicht schief) + umgestuerzte Trommel daneben.
func _ruin(p: Vector3, yaw: Basis) -> void:
	var h := _rng.randf_range(RUIN_HEIGHT.x, RUIN_HEIGHT.y)
	var tilt := yaw * Basis(Vector3.RIGHT, _rng.randf_range(-0.12, 0.12))
	var foot := p - Vector3.UP * 0.5
	_add("column", Transform3D(tilt.scaled(Vector3(RUIN_RADIUS, h, RUIN_RADIUS)), foot))
	_cylinder(Transform3D(tilt, foot + tilt * Vector3.UP * h * 0.5), h)
	var lying := yaw * Basis(Vector3.BACK, PI * 0.5)
	var drum := p + yaw * Vector3(RUIN_RADIUS * 2.5, RUIN_RADIUS * 0.8, 0)
	_add("column", Transform3D(lying.scaled(Vector3(RUIN_RADIUS, RUIN_DRUM, RUIN_RADIUS)), drum + lying * Vector3.DOWN * RUIN_DRUM * 0.5))
	_cylinder(Transform3D(lying, drum), RUIN_DRUM)


func _add(key: String, xf: Transform3D) -> void:
	if not _placed.has(key):
		_placed[key] = []
	_placed[key].append(xf)


func _capsule(p: Vector3, r: float, h: float) -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = r
	shape.height = h
	_collider(shape, p + Vector3.UP * h * 0.5)


func _sphere(p: Vector3, r: float) -> void:
	var shape := SphereShape3D.new()
	shape.radius = r
	_collider(shape, p)


func _cylinder(xf: Transform3D, h: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = RUIN_RADIUS
	shape.height = h
	_collider(shape, xf.origin, xf.basis)


func _collider(shape: Shape3D, p: Vector3, basis := Basis()) -> void:
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = Transform3D(basis, p)
	_body.add_child(col)


## Ein MultiMesh je Form.
func _finish() -> void:
	for key: String in _placed:
		var xfs: Array = _placed[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _mesh(key)
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = key.capitalize()
		mmi.multimesh = mm
		mmi.material_override = _material(key)
		_zone.add_child(mmi)


static func _mesh(key: String) -> ArrayMesh:
	if not _meshes.has(key):
		match key:
			"trunk":
				_meshes[key] = _tree_wood()
			"dead":
				_meshes[key] = _trunk(PackedVector3Array([Vector3(0, -1, 0), Vector3(1.2, 6, 0),
						Vector3(3.2, 11, 0.8), Vector3(5.0, DEAD.y, 1.5)]), DEAD.x, DEAD_WOOD, 2)
			"crown":
				_meshes[key] = _crown()
			"boulder":
				_meshes[key] = OrganicMesh.boulder(1.0, 0.45, 4, ROCK, 8)
			"needle":
				_meshes[key] = OrganicMesh.tube(PackedVector3Array([Vector3.ZERO, Vector3(0.15, 0.45, 0),
						Vector3(-0.1, 0.8, 0.1), Vector3.UP]), PackedFloat32Array([1.1, 0.85, 0.6, 0.3]), 7, 0.25, 8, SANDSTONE)
			"fir":
				_meshes[key] = _trunk(PackedVector3Array([Vector3(0, -1, 0), Vector3(0.2, CONIFER.y * 0.5, 0.1),
						Vector3(0, CONIFER.y, 0)]), CONIFER.x, WOOD, 9)
			"fir_crown":
				_meshes[key] = _fir_crown()
			"column":
				_meshes[key] = OrganicMesh.tube(PackedVector3Array([Vector3.ZERO, Vector3.UP * 0.5, Vector3.UP]),
						PackedFloat32Array([1.05, 1.0, 0.95]), 8, 0.06, 5, RUIN)
	return _meshes[key]


## Stamm mit zwei Aesten in die seitlichen Laub-Ballen (ein Mesh).
static func _tree_wood() -> ArrayMesh:
	var parts := [[_trunk(PackedVector3Array([Vector3(0, -1, 0), Vector3(0.6, 8, 0.3),
			Vector3(-0.4, 16, -0.5), Vector3(0.3, TREE.y + 1.0, 0.2)]), TREE.x, WOOD, 1), Transform3D()]]
	for i in BRANCHES.size():
		parts.append([_trunk(PackedVector3Array(BRANCHES[i]), BRANCH_RADIUS, WOOD, 6 + i), Transform3D()])
	return OrganicMesh.merged(parts)


## Krone: Laub-Ballen verschiedener Groesse zu einem Mesh verschmolzen.
static func _crown() -> ArrayMesh:
	var parts := []
	for i in CROWN_BLOBS.size():
		var b := CROWN_BLOBS[i]
		parts.append([OrganicMesh.boulder(b.w, 0.35, 3 + i, Color.WHITE, 9), Transform3D(Basis(), Vector3(b.x, b.y, b.z))])
	return OrganicMesh.merged(parts)


## Stamm: Roehre durch die Punkte, verjuengt auf 40 %.
static func _trunk(points: PackedVector3Array, radius: float, tint: Color, seed_value: int) -> ArrayMesh:
	var pts := OrganicMesh.sample(OrganicMesh.smooth_curve(points), 2.0)
	var radii := PackedFloat32Array()
	for i in pts.size():
		radii.append(lerpf(radius * 1.3, radius * 0.4, float(i) / (pts.size() - 1)))
	return OrganicMesh.tube(pts, radii, 7, 0.15, seed_value, tint)


static func _material(key: String) -> Material:
	match key:
		"crown":
			return _leaves()
		"fir_crown":
			return _needles()
	return BoxCluster.stone_material(STONE_BASE)


## Nadel-Kegel uebereinander (unten breit, oben schmal), jede Stufe leicht haengend; UV.y = 0 an der
## Spitze, 1 am Rand (dort fransen die Nadeln aus).
static func _fir_crown() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in CONIFER_TIERS:
		var f := float(k) / (CONIFER_TIERS - 1)
		var base := CONIFER.y * lerpf(TIER_START, 1.0 - TIER_HEIGHT, f)
		var r := lerpf(TIER_RADIUS.x, TIER_RADIUS.y, f)
		var tip := Vector3(0, base + CONIFER.y * TIER_HEIGHT, 0)
		for j in TIER_SIDES:
			var a0 := TAU * j / TIER_SIDES + k * 0.4
			var a1 := TAU * (j + 1) / TIER_SIDES + k * 0.4
			var u := Vector2(j, j + 1) / TIER_SIDES * NEEDLE_REPEAT
			st.set_uv(Vector2((u.x + u.y) * 0.5, 0.0))
			st.add_vertex(tip)
			st.set_uv(Vector2(u.y, 1.0))
			st.add_vertex(Vector3(sin(a1) * r, base, cos(a1) * r))
			st.set_uv(Vector2(u.x, 1.0))
			st.add_vertex(Vector3(sin(a0) * r, base, cos(a0) * r))
	st.generate_normals()
	return st.commit()


## Nadeln: Alpha-Scissor (ausgefranster Rand, ein paar Luecken), beidseitig, dunkles Gruen mit Streifen.
static func _needles() -> StandardMaterial3D:
	if _needle_material != null:
		return _needle_material
	var mat := StandardMaterial3D.new()
	mat.albedo_color = NEEDLES
	mat.albedo_texture = _needle_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	mat.rim_enabled = true
	mat.rim = 0.25
	_needle_material = mat
	return mat


## Graustufen-Streifen (Nadelbuendel) mit Alpha: je Spalte eine zufaellige Franse am unteren Rand.
static func _needle_texture() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var img := Image.create(NEEDLE_TEX, NEEDLE_TEX, false, Image.FORMAT_RGBA8)
	for x in NEEDLE_TEX:
		var fringe := rng.randf() * FRINGE
		var shade := rng.randf_range(0.75, 1.15)
		for y in NEEDLE_TEX:
			var v := float(y) / (NEEDLE_TEX - 1)
			var cut := v > 1.0 - fringe or (v > 0.55 and rng.randf() < 0.06)
			var g := shade * lerpf(1.1, 0.7, v)
			img.set_pixel(x, y, Color(g, g, g, 0.0 if cut else 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _leaves() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = LEAVES
	mat.roughness = 1.0
	mat.rim_enabled = true
	mat.rim = 0.3
	return mat
