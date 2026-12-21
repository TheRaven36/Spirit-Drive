class_name SkyIsland
extends Node3D
## Schwebende Felsen und die Himmelsinsel ueber dem Schneegipfel (Platz fuer die zweite Basis).
## - Felsen um den Gipfel: aus der Flanke gerissene Brocken, die in losen Gruppen spiralfoermig um den
##   Gipfel aufsteigen. In einer Gruppe liegen sie in Haken-Reichweite; zwischen den Gruppen klafft eine
##   Luecke (bis ~110 Grad), dort geht es an der Flanke weiter. Wo sie herausgerissen wurden, bleiben Narben
##   in der Flanke (scar_depth, im Gelaende gebacken).
## - Truemmerschweif: vom Gipfel unregelmaessig hinauf bis neben den Rand der Himmelsinsel.
## - Himmelsinsel: flache, ovale Felsplatte mit Felskegel darunter; am Nordrand stuerzt ein Wasserfall,
##   der sich auf halber Hoehe im Wind aufloest (Band blendet aus, Gischt-Wolken).
## - Himmelsbasis (Optik der zweiten Basis, steht immer – das Lager-Prefab der Zone "sky" kommt dazu):
##   begruente Platte, Plattenplatz unter dem Lager, Steinkreis der Vorfahren (Pfeiler, teils mit Sturz,
##   teils gebrochen = Haken-Punkte), Feuerschalen und ein Quellbecken, dessen Rinne den Wasserfall speist.
## Wenige Felsformen (VARIANTS) als je ein MultiMesh; alle Kollisionen in EINEM StaticBody3D.

## Himmelsinsel: Mitte der Oberseite (x, Hoehe, z), Halbachsen (m), Plattendicke, Kegeltiefe (m).
const ISLAND := Vector3(0, 1350, 2150)
const HALF := Vector2(280.0, 210.0)
const THICK := 40.0
const CONE := 230.0
## Wurzel: Ringe, Neigung zur Spitze hin (m); haengende Zapfen (Anzahl, Laenge m).
const ROOT_RINGS := 14
const ROOT_LEAN := 40.0
## Rauheit der Wurzel (Anteil des Radius; die Form ist riesig, das Rauschen fein).
const ROOT_ROUGH := 0.025
const SPIKES := 8
const SPIKE_LEN := Vector2(40.0, 95.0)
## Felsen am Gipfel: erste Gruppe (Winkel Grad, Hoehe m); Felsen je Gruppe; Abstand in der Gruppe (m, 3D)
## und Anstieg je Fels (m); Winkel-Luecke zwischen den Gruppen (Grad); Abstand zur Flanke (m, ausserhalb der
## Grate); Felsradius (m); Spirale endet unter dem Gipfel (m).
const PATH_START := Vector2(200.0, 390.0)
const GROUP_SIZE := Vector2i(4, 6)
const ROCK_STEP := Vector2(40.0, 52.0)
const ROCK_RISE := Vector2(12.0, 22.0)
const GROUP_GAP := Vector2(40.0, 112.0)
const FLANK_GAP := Vector2(40.0, 55.0)
const ROCK_R := Vector2(7.0, 15.0)
const SPIRAL_END := 40.0
## Truemmerschweif: Anstieg je Fels (m), Schrittweite (m), Abstand aussen am Inselrand (m), Ende ueber der
## Oberseite (m), seitliche Streuung (m).
const TAIL_RISE := Vector2(22.0, 34.0)
const TAIL_STEP := 52.0
const TAIL_EDGE := 60.0
const TAIL_TOP := 12.0
const TAIL_SCATTER := 22.0
## Narben in der Flanke: Radius, Tiefe (m), unter der Gruppe (m).
const SCAR := Vector3(40.0, 16.0, 50.0)
## Wasserfall am Nordrand: Versatz x (m), Fallhoehe (m), Drift im Wind (x, z m), halbe Breite oben/unten,
## Anteil der Laenge, ueber den er sich aufloest.
const FALL_X := 40.0
const FALL_DROP := 300.0
const FALL_DRIFT := Vector2(30.0, -35.0)
const FALL_HALF := Vector2(9.0, 32.0)
const FALL_FADE := 0.55
const MIST := Vector2i(36, 10)
const VARIANTS := 4
## Gras: Toenung der Platte (nur nach oben zeigende Flaechen knapp an der Oberseite, nicht die Felsbloecke).
const GRASS := Color(0.62, 1.0, 0.48)
const GRASS_UP := 0.8
## Plattenplatz unter dem Lager: halbe Kantenlaenge, Dicke (m; Oberkante buendig mit der Platte).
const PLAZA := Vector2(23.0, 0.6)
## Steinkreis: Radius, Pfeiler; Pfeiler (Breite, Hoehe), gebrochene (Hoehen-Anteil), Sturz-Dicke (m).
const CIRCLE_R := 36.0
const PILLARS := 12
const PILLAR := Vector2(3.2, 13.0)
const BROKEN := Vector2(0.3, 0.6)
const LINTEL := 2.2
## Feuerschalen innerhalb des Kreises (Anzahl, Radius m).
const BRAZIERS := 4
const BRAZIER_R := 28.0
const BRAZIER := preload("res://scenes/props/brazier_fire.tscn")
## Quellbecken (Mitte relativ zur Oberseite, halbe Kante, Wasserspiegel, Randhoehe, Wandstaerke) und Rinne zum
## Wasserfall (halbe Breite).
const SPRING := Vector3(FALL_X, 0.0, -172.0)
const SPRING_HALF := 11.0
const SPRING_WATER := 1.3
const SPRING_RIM := 1.7
const SPRING_WALL := 1.2
const CHANNEL_HALF := 3.0
const MASONRY := Color(0.95, 0.93, 0.88, 1.0)
const ROCK_COLOR := Color(0.55, 0.52, 0.5)
const TOP_TINT := Color(0.78, 0.82, 0.7)

static var _rocks: Array[Vector4] = []
static var _scars: Array[Vector4] = []
## Anzahl Felsen der Spirale (der Rest ist der Schweif) und Start jeder Gruppe (Index in rocks()).
static var spiral_count := 0
static var group_starts: PackedInt32Array = []


func _ready() -> void:
	var body := StaticBody3D.new()
	body.name = "SkyBody"
	add_child(body)
	var mat := BoxCluster.stone_material(ROCK_COLOR)
	var island := _island_mesh()
	var mi := MeshInstance3D.new()
	mi.name = "Island"
	mi.mesh = _grass(island)
	mi.material_override = mat
	mi.position = ISLAND
	add_child(mi)
	var col := CollisionShape3D.new()
	col.shape = island.create_trimesh_shape()
	col.position = ISLAND
	body.add_child(col)
	_build_rocks(body, mat)
	_build_fall()
	_build_base()


# --- Lage (statisch, auch fuers Backen und Tests) --------------------------------------
## Alle schwebenden Felsen (x, y, z, Radius): erst die Spirale um den Gipfel, dann der Schweif.
static func rocks() -> Array[Vector4]:
	if _rocks.is_empty():
		_generate()
	return _rocks


## Narben in der Flanke (x, z, Radius, Tiefe), je Gruppe eine unter ihrem ersten Fels.
static func scars() -> Array[Vector4]:
	if _rocks.is_empty():
		_generate()
	return _scars


## Wie tief die Narben das Gelaende an x/z eindruecken (m, zum Backen).
static func scar_depth(x: float, z: float) -> float:
	var d := 0.0
	for s in scars():
		var q := Vector2(x - s.x, z - s.y).length() / (s.z * (1.0 + Peninsula._fbm(x, z, 30.0, 91) * 0.4))
		if q < 1.0:
			d = maxf(d, s.w * (1.0 - q * q))
	return d


static func _generate() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 51
	var theta := PATH_START.x
	var y := PATH_START.y
	while y < Highland.SPIRE.y - SPIRAL_END:
		group_starts.append(_rocks.size())
		var flank := _flank_r(y, 0.0)
		var at := _around(theta - 8.0, flank * 0.98)
		_scars.append(Vector4(at.x, at.y, SCAR.x, SCAR.y))
		for k in rng.randi_range(GROUP_SIZE.x, GROUP_SIZE.y):
			var rad := _flank_r(y, Highland.SPIRE_RIDGES.y) + rng.randf_range(FLANK_GAP.x, FLANK_GAP.y)
			var p := _around(theta, rad)
			_rocks.append(Vector4(p.x, y + rng.randf_range(-5.0, 5.0), p.y, rng.randf_range(ROCK_R.x, ROCK_R.y)))
			var rise := rng.randf_range(ROCK_RISE.x, ROCK_RISE.y)
			var step := rng.randf_range(ROCK_STEP.x, ROCK_STEP.y)
			theta += rad_to_deg(sqrt(step * step - rise * rise) / rad)
			y += rise
		theta += rng.randf_range(GROUP_GAP.x, GROUP_GAP.y)
	spiral_count = _rocks.size()
	group_starts.append(spiral_count)  # der Schweif beginnt hinter der letzten Luecke, am Gipfel
	_generate_tail(rng, theta, y)


## Schweif: vom Gipfel spiralfoermig nach aussen und oben bis neben den Inselrand.
static func _generate_tail(rng: RandomNumberGenerator, theta: float, y: float) -> void:
	var start := Vector2(y, _flank_r(y, Highland.SPIRE_RIDGES.y) + FLANK_GAP.x)
	var top := ISLAND.y + TAIL_TOP
	while true:
		var t := clampf((y - start.x) / (top - start.x), 0.0, 1.0)
		var rad := lerpf(start.y, _rim_r(theta) + TAIL_EDGE, t) + rng.randf_range(-TAIL_SCATTER, TAIL_SCATTER) * (1.0 - t)
		var p := _around(theta, rad)
		_rocks.append(Vector4(p.x, y, p.y, rng.randf_range(ROCK_R.x, ROCK_R.y)))
		if y >= top:
			return
		var rise := rng.randf_range(TAIL_RISE.x, TAIL_RISE.y)
		theta += rad_to_deg(sqrt(TAIL_STEP * TAIL_STEP - rise * rise) * rng.randf_range(0.45, 0.85) / rad)
		y = minf(y + rise, top)


## Abstand der Gipfelflanke zur Achse auf Hoehe y (m), mit Grat-Zuschlag ridge.
static func _flank_r(y: float, ridge: float) -> float:
	var f := clampf((y - Highland.BASE) / (Highland.SPIRE.y - Highland.BASE), 0.0, 1.0)
	return (1.0 - pow(f, 1.0 / Highland.SPIRE_SHAPE)) * Highland.SPIRE_FOOT * (1.0 + ridge)


## Abstand des (ovalen) Inselrands zur Achse in Richtung theta (Grad).
static func _rim_r(theta: float) -> float:
	var a := deg_to_rad(theta)
	return 1.0 / Vector2(sin(a) / HALF.x, cos(a) / HALF.y).length()


static func _around(theta: float, rad: float) -> Vector2:
	var a := deg_to_rad(theta)
	return Vector2(Highland.SPIRE.x, Highland.SPIRE.z) + Vector2(sin(a), cos(a)) * rad


# --- Aufbau -------------------------------------------------------------------------
## Felsplatte (flache Oberseite bei y = 0) mit zerkluefteter Wurzel darunter (unregelmaessig verjuengt,
## haengende Zapfen), oval (HALF); auf der Oberseite ein paar Felsbrocken.
static func _island_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 93
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in ROOT_RINGS + 1:
		var t := float(i) / ROOT_RINGS
		var y := -THICK * minf(t * 4.0, 1.0) - CONE * maxf(t - 0.25, 0.0) / 0.75
		var r := (1.02 if i == 1 else 1.0 - pow(maxf(t - 0.25, 0.0) / 0.75, 0.8)) * HALF.x
		# Wurzel neigt sich sanft zur Seite (gleichmaessig: die Ringe stehen quer zur Linie, Spruenge kippen sie)
		var lean := pow(maxf(t - 0.25, 0.0) / 0.75, 2.0) * ROOT_LEAN
		pts.append(Vector3(lean, y, lean * 0.5))
		radii.append(maxf(r * (1.0 + rng.randf_range(-0.06, 0.06) * float(i > 1)), 4.0))
	var parts := [[OrganicMesh.tube(pts, radii, 56, ROOT_ROUGH, 92, ROCK_COLOR, HALF.y / HALF.x), Transform3D()]]
	for i in SPIKES:
		var a := rng.randf() * TAU
		var depth := rng.randf_range(0.2, 0.7)
		var y := -THICK - CONE * depth
		var k := (1.0 - pow(depth, 0.8)) * 0.85  # knapp innerhalb der Wurzel auf dieser Hoehe
		var base := Vector3(sin(a) * HALF.x * k, y, cos(a) * HALF.y * k)
		var length := rng.randf_range(SPIKE_LEN.x, SPIKE_LEN.y)
		var bend := Vector3(rng.randf_range(-6.0, 6.0), -length * 0.5, rng.randf_range(-6.0, 6.0))
		var spike := PackedVector3Array([base, base + bend, base + Vector3(0, -length, 0)])
		var r := rng.randf_range(10.0, 22.0)
		parts.append([OrganicMesh.tube(spike, PackedFloat32Array([r, r * 0.55, 1.5]), 9, 0.2, 100 + i, ROCK_COLOR), Transform3D()])
	for i in 9:
		var a := rng.randf() * TAU
		var p := Vector3(sin(a) * HALF.x, 0, cos(a) * HALF.y) * rng.randf_range(0.55, 0.85)
		parts.append([OrganicMesh.boulder(rng.randf_range(9.0, 22.0), 0.25, 94 + i, TOP_TINT, 9), Transform3D(Basis(), p)])
	return OrganicMesh.merged(parts)


func _build_rocks(body: StaticBody3D, mat: Material) -> void:
	var per: Array = []
	for v in VARIANTS:
		per.append([])
	var all := rocks()
	for i in all.size():
		var r := all[i]
		per[i % VARIANTS].append(Transform3D(Basis(Vector3.UP, i * 2.4).scaled(Vector3.ONE * r.w), Vector3(r.x, r.y, r.z)))
		var shape := CylinderShape3D.new()
		shape.radius = r.w * 0.9
		shape.height = r.w
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = Vector3(r.x, r.y, r.z)
		body.add_child(col)
	for v in VARIANTS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _rock_form(95 + v)
		mm.instance_count = per[v].size()
		for k in per[v].size():
			mm.set_instance_transform(k, per[v][k])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Rocks%d" % v
		mmi.multimesh = mm
		mmi.material_override = mat
		add_child(mmi)


## Schwebender Fels in Einheitsgroesse: flache Oberseite, darunter ein abgerissener Zapfen.
static func _rock_form(seed_value: int) -> ArrayMesh:
	var top := OrganicMesh.boulder(1.0, 0.25, seed_value, ROCK_COLOR, 9)
	var spike := OrganicMesh.tube(PackedVector3Array([Vector3(0, -0.2, 0), Vector3(0.1, -0.9, 0.05), Vector3(0.15, -1.7, 0.1)]),
			PackedFloat32Array([0.8, 0.45, 0.06]), 8, 0.2, seed_value + 50, ROCK_COLOR)
	return OrganicMesh.merged([[top, Transform3D(Basis.from_scale(Vector3(1.0, 0.72, 1.0)), Vector3.ZERO)],
			[spike, Transform3D()]])


## Wasserfall am Nordrand: Band wird nach unten breiter, treibt im Wind ab und blendet aus; Gischt-Wolken.
func _build_fall() -> void:
	var top := ISLAND + Vector3(FALL_X, SPRING_WATER, _rim_z())
	var rows: Array[PackedVector3Array] = []
	var n := 40
	for k in n + 1:
		var t := float(k) / n
		# schiesst erst hinaus, faellt dann fast senkrecht und treibt seitlich ab
		var c := top + Vector3(FALL_DRIFT.x * t, -FALL_DROP * t, FALL_DRIFT.y * sqrt(t))
		var side := Vector3.RIGHT * lerpf(FALL_HALF.x, FALL_HALF.y, t)
		rows.append(PackedVector3Array([c - side, c + side]))
	var fall := Peninsula._water("Fall", Peninsula._strip(rows), Vector2(FALL_HALF.y * 2.0, FALL_DROP), Vector2(0, Peninsula.FALL_FLOW))
	var water := fall.material_override as ShaderMaterial
	water.set_shader_parameter("water_color", Peninsula.RIVER_COLOR)
	water.set_shader_parameter("fade_end", FALL_FADE)
	add_child(fall)
	var t := 1.0 - FALL_FADE * 0.5
	add_child(_mist(top + Vector3(FALL_DRIFT.x * t, -FALL_DROP * t, FALL_DRIFT.y * sqrt(t))))


## Gischt: weiche, weisse Wolken, die langsam absinken und verwehen.
func _mist(at: Vector3) -> CPUParticles3D:
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.gradient = Gradient.new()
	tex.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	var quad := QuadMesh.new()
	quad.material = mat
	var p := CPUParticles3D.new()
	p.name = "Mist"
	p.mesh = quad
	p.amount = MIST.x
	p.lifetime = MIST.y
	p.preprocess = MIST.y
	p.position = at
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(FALL_HALF.y, FALL_DROP * FALL_FADE * 0.4, FALL_HALF.y)
	p.direction = Vector3(0.4, -1.0, -0.3)
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 30.0
	p.scale_amount_max = 60.0
	p.color = Color(0.92, 0.95, 1.0, 0.22)
	p.color_ramp = Gradient.new()
	p.color_ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	p.visibility_aabb = AABB(Vector3(-150, -200, -150), Vector3(300, 400, 300))
	return p


# --- Himmelsbasis -----------------------------------------------------------------------
## Gras auf der Platte: nach oben zeigende Flaechen an der Oberseite gruen getoent (Felsbloecke bleiben Stein).
static func _grass(mesh: ArrayMesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in verts.size():
		if normals[i].y > GRASS_UP and absf(verts[i].y) < 1.0:
			colors[i] = Color(GRASS, 0.0)
	arrays[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## Platz, Steinkreis und Quellbecken als ein Body + MultiMesh; Wasser in Becken und Rinne; Feuerschalen.
func _build_base() -> void:
	var boxes: Array[Dictionary] = [BoxCluster.box(Vector3(0, -PLAZA.y * 0.5 + 0.05, 0), Vector3(PLAZA.x * 2.0, PLAZA.y, PLAZA.x * 2.0), MASONRY)]
	boxes.append_array(_circle_boxes())
	boxes.append_array(_spring_boxes())
	BoxCluster.add(self, "Base", BoxCluster.placed(Transform3D(Basis(), ISLAND), boxes), ROCK_COLOR)
	var basin := Peninsula._water("Spring", Peninsula._plane(Vector2.ONE * SPRING_HALF * 2.0), Vector2.ONE * SPRING_HALF * 2.0, Vector2.ZERO)
	basin.position = ISLAND + SPRING + Vector3.UP * SPRING_WATER
	(basin.material_override as ShaderMaterial).set_shader_parameter("water_color", Peninsula.RIVER_COLOR)
	add_child(basin)
	var a := ISLAND + Vector3(FALL_X, SPRING_WATER, SPRING.z - SPRING_HALF + 1.0)
	var b := Vector3(a.x, a.y, ISLAND.z + _rim_z())
	var side := Vector3.RIGHT * CHANNEL_HALF
	var rows: Array[PackedVector3Array] = [PackedVector3Array([a - side, a + side]), PackedVector3Array([b - side, b + side])]
	var channel := Peninsula._water("Channel", Peninsula._strip(rows), Vector2(CHANNEL_HALF * 2.0, a.distance_to(b)), Vector2(0, Peninsula.FALL_FLOW * 0.5))
	(channel.material_override as ShaderMaterial).set_shader_parameter("water_color", Peninsula.RIVER_COLOR)
	add_child(channel)
	for i in BRAZIERS:
		var fire := BRAZIER.instantiate() as Node3D
		fire.position = ISLAND + Vector3(sin(TAU * (i + 0.5) / BRAZIERS), 0, cos(TAU * (i + 0.5) / BRAZIERS)) * BRAZIER_R
		add_child(fire)


## Steinkreis (lokal zur Oberseite): Pfeiler, jedes zweite Paar mit Sturz, ein paar gebrochen (ohne Sturz).
static func _circle_boxes() -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 97
	var out: Array[Dictionary] = []
	var tops: Array[Vector3] = []
	for i in PILLARS:
		var a := TAU * i / PILLARS
		var broken := rng.randf() < 0.3
		var h := PILLAR.y * (rng.randf_range(BROKEN.x, BROKEN.y) if broken else 1.0)
		var p := Vector3(sin(a), 0, cos(a)) * CIRCLE_R
		out.append(BoxCluster.box(p + Vector3.UP * h * 0.5, Vector3(PILLAR.x, h, PILLAR.x), MASONRY,
				Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, rng.randf_range(-0.04, 0.04))))  # leicht schief
		tops.append(p + Vector3.UP * h if not broken else Vector3.INF)
	for i in range(0, PILLARS, 2):
		var t1 := tops[i]
		var t2 := tops[(i + 1) % PILLARS]
		if t1 != Vector3.INF and t2 != Vector3.INF:
			var up := Vector3.UP * LINTEL * 0.5
			out.append(BoxCluster.beam(t1 + up, t2 + up, LINTEL, MASONRY))
	return out


## Quellbecken mit niedriger Mauer und offener Nordseite; Rinne bis an den Rand (Boden + Waende).
static func _spring_boxes() -> Array[Dictionary]:
	var c := SPRING
	var s := SPRING_HALF
	var w := SPRING_WALL
	var rim := SPRING_RIM
	var floor_y := SPRING_WATER - 0.8
	var length := absf(_rim_z() - (c.z - s))
	var mid_z := (c.z - s + _rim_z()) * 0.5
	var side := s - CHANNEL_HALF
	return [
		BoxCluster.box(c + Vector3(0, floor_y * 0.5, 0), Vector3(s * 2.0, floor_y, s * 2.0), MASONRY),
		BoxCluster.box(c + Vector3(0, rim * 0.5, s), Vector3(s * 2.0 + w, rim, w), MASONRY),
		BoxCluster.box(c + Vector3(-s, rim * 0.5, 0), Vector3(w, rim, s * 2.0), MASONRY),
		BoxCluster.box(c + Vector3(s, rim * 0.5, 0), Vector3(w, rim, s * 2.0), MASONRY),
		BoxCluster.box(c + Vector3(-s + side * 0.5, rim * 0.5, -s), Vector3(side, rim, w), MASONRY),
		BoxCluster.box(c + Vector3(s - side * 0.5, rim * 0.5, -s), Vector3(side, rim, w), MASONRY),
		BoxCluster.box(Vector3(c.x, floor_y * 0.5, mid_z), Vector3(CHANNEL_HALF * 2.0, floor_y, length), MASONRY),
		BoxCluster.box(Vector3(c.x - CHANNEL_HALF - w * 0.5, rim * 0.5, mid_z), Vector3(w, rim, length), MASONRY),
		BoxCluster.box(Vector3(c.x + CHANNEL_HALF + w * 0.5, rim * 0.5, mid_z), Vector3(w, rim, length), MASONRY),
	]


## Nordrand der Platte an der Rinne (relativ zur Inselmitte, knapp innerhalb).
static func _rim_z() -> float:
	return -HALF.y * 0.97
