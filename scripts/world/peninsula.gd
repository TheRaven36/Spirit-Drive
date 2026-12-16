class_name Peninsula
extends Node3D
## Die Welt als EINE zusammenhaengende Landzunge (keine Kasten-Areale): Festland im Sueden (Zuflucht,
## Wald, Grenzgebirge), ein Hals als Hoehenruecken hinauf aufs erhoehte Plateau mit der Kathedrale,
## Steilklippen im Westen (Fuss des Felsbogens), im Osten ein langer, natuerlich geneigter Hang hinab zum
## Fluss, der vom Festland ueber einen Wasserfall ins Tal faellt und im Nordosten im Muendungssumpf ins
## Meer laeuft; Strand an der Nordspitze. Ringsum offenes Meer bis zum Horizont.
##
## Alles hat EINE feste Weltposition (CATHEDRAL_SITE, RockArch): Richtung, Abstand und Perspektive zu
## Kathedrale und Felsbogen sind von ueberall dieselben – sie sind immer da (keine Kulissen pro Areal).
##
## Terrain: height_field() (analytisch, Rauschen) wird von tools/build_peninsula.gd nach HEIGHT_PATH
##   gebacken (RES x RES, Float). Zur Laufzeit: ein Mesh (RES x RES Vertices) hebt der terrain-Shader auf
##   die Hoehen an (kein CPU-Mesh-Bau), Kollision = HeightMapShape3D aus demselben Bild -> Start ohne
##   Rechenlast, Sicht und Physik deckungsgleich, Monster haben ueberall Boden.
## Wasser (nur Optik, water-Shader): Meer als riesige Flaeche auf SEA_LEVEL, Fluss als Band entlang
##   RIVER_* (steiles Stueck = Wasserfall, schaeumt).
## Grenzen: oben eine unsichtbare Ebene (WorldBoundaryShape3D auf BoxCluster.BOUNDARY_LAYER); Meer und
##   Grenzgebirge begrenzen seitlich (Rettung bei tiefem Wasser/zu weit draussen: WorldMapManager).

const SIZE := 1600.0
const RES := 513
const HEIGHT_PATH := "res://assets/world/peninsula_height.res"
const SEA_LEVEL := 0.0
const SEA_FLOOR := -30.0
const PLATEAU := 72.0
const MAINLAND := 42.0
## Obergrenze fuer Flug und Schwung (unsichtbare Decke).
const CEILING := 420.0
## Plateau-Kanten (x West/Ost) je z (Norden = -z): dazwischen das Plateau, westlich Steilklippe,
## oestlich der lange Hang zum Fluss; Abstand der Plateau-Spitze im Norden zum Strand.
const EDGE_Z: PackedFloat32Array = [-430, -380, -300, 60, 180, 380, 420]
const EDGE_WEST: PackedFloat32Array = [-60, -160, -240, -230, -90, -85, -85]
const EDGE_EAST: PackedFloat32Array = [40, 120, 165, 165, 95, 85, 85]
const NORTH_TIP := -410.0
const WEST_CLIFF := 35.0
const EAST_SLOPE := 190.0
## Fluss: Mittellinie x und Sohlenhoehe je z – Quelle im Festland, Wasserfall an der Festlandkante
## (z ~ 420), Tal am Osthang, Muendung im Nordosten. Halbe Breite der Rinne, Wasserspiegel unter dem Ufer.
const RIVER_Z: PackedFloat32Array = [-560, -300, -200, -100, 100, 300, 410, 430, 700]
const RIVER_X: PackedFloat32Array = [300, 350, 360, 345, 330, 320, 330, 330, 360]
const RIVER_H: PackedFloat32Array = [-2, 0.6, 1.5, 3, 7, 11, 14, 40, 60]
const RIVER_HALF := 12.0
const RIVER_WATER := 0.6
const RIVER_FLOW := 3.0
## Muendungssumpf (Mitte x/z, Radius), Festlandkante (z).
const MARSH := Vector3(380, -300, 140)
const MAINLAND_EDGE := 400.0
## Ebene Bauplaetze (Kapsel a -> b, Radius, Hoehe; < 0 = Gelaendehoehe der Mitte): Kathedralen-Bezirk mit
## Vorhof, Zuflucht, Aussenlager (Wald, Bogenfuss, Muendung).
const FLATS := [
	[Vector2(0, 60), Vector2(0, -290), 85.0, PLATEAU],
	[Vector2(40, 560), Vector2(40, 560), 70.0, MAINLAND + 2.0],
	[Vector2(-330, 500), Vector2(-330, 500), 26.0, -1.0],
	[Vector2(-185, -110), Vector2(-185, -110), 24.0, PLATEAU],
	[Vector2(420, -230), Vector2(420, -230), 22.0, 1.2],
]
## Kathedrale: feste Weltposition (Mitte des Schiffs am Boden), Portal nach Sueden (+z).
const CATHEDRAL_SITE := Vector3(0, PLATEAU, -150)

## Terrain-Farben (gedaempft): Gras/Moos auf Flaechen, Fels an Haengen, Sand/Schlamm am Wasser.
const TERRAIN_SHADER := preload("res://assets/shaders/terrain.gdshader")
const WATER_SHADER := preload("res://assets/shaders/water.gdshader")
const WATER_COLOR := Color(0.06, 0.14, 0.17, 0.82)
const SEA_SIZE := 16000.0

static var _noise := {}

var _heights := PackedFloat32Array()


func _ready() -> void:
	var img := load(HEIGHT_PATH) as Image
	_heights = img.get_data().to_float32_array()
	_build_terrain(img)
	_build_bounds()
	add_child(_water("Sea", _plane(Vector2.ONE * SEA_SIZE), Vector2.ONE * SEA_SIZE, Vector2.ZERO))
	_build_river()
	var cathedral := Cathedral.new()
	cathedral.name = "Cathedral"
	cathedral.position = CATHEDRAL_SITE
	add_child(cathedral)
	var arch := RockArch.new()
	arch.name = "RockArch"
	add_child(arch)


# --- Hoehen -----------------------------------------------------------------------------
## Liegt p ueber dem Gelaende (x/z innerhalb SIZE)?
func contains(p: Vector3) -> bool:
	return absf(p.x) < SIZE * 0.5 and absf(p.z) < SIZE * 0.5


## Gebackene Hoehe (bilinear, wie die Kollision) an Welt-x/z; ausserhalb Meeresgrund.
func height_at(x: float, z: float) -> float:
	if not contains(Vector3(x, 0, z)):
		return SEA_FLOOR
	var g := (Vector2(x, z) / SIZE + Vector2.ONE * 0.5) * (RES - 1)
	g = g.clamp(Vector2.ZERO, Vector2.ONE * (RES - 1.001))
	var i := Vector2i(g)
	var f := g - Vector2(i)
	var k := i.y * RES + i.x
	var top := lerpf(_heights[k], _heights[k + 1], f.x)
	var bottom := lerpf(_heights[k + RES], _heights[k + RES + 1], f.x)
	return lerpf(top, bottom, f.y)


## Bodenpunkt unter/ueber p (y = Gelaendehoehe).
func ground_point(p: Vector3) -> Vector3:
	return Vector3(p.x, height_at(p.x, p.z), p.z)


## Analytische Hoehe (nur zum Backen): Landzunge, Flusstal, Festland, Flussrinne, Bauplaetze.
static func height_field(x: float, z: float) -> float:
	return _flatten(x, z, _carve_river(x, z, _raw(x, z)))


static func _raw(x: float, z: float) -> float:
	return maxf(maxf(_peninsula(x, z), _valley(x, z)), _mainland(x, z))


static func bake_image() -> Image:
	var img := Image.create_empty(RES, RES, false, Image.FORMAT_RF)
	for j in RES:
		for i in RES:
			var p := (Vector2(i, j) / (RES - 1) - Vector2.ONE * 0.5) * SIZE
			img.set_pixel(i, j, Color(height_field(p.x, p.y), 0, 0))
	return img


## Plateau mit Steilklippe im Westen, langem Hang im Osten; der Hals faellt nach Sueden aufs Festland ab,
## die Nordspitze bricht auf einen Strand.
static func _peninsula(x: float, z: float) -> float:
	var west := _interp(z, EDGE_Z, EDGE_WEST) + _fbm(x, z, 90, 5) * 30.0
	var east := _interp(z, EDGE_Z, EDGE_EAST) + _fbm(x, z, 90, 6) * 24.0
	var top := PLATEAU + _fbm(x, z, 60, 7) * 4.0
	if z > 180.0:
		top = lerpf(top, MAINLAND, smoothstep(180.0, 400.0, z))
	var h := minf(top - (top - SEA_FLOOR) * smoothstep(0.0, WEST_CLIFF, west - x),
			top - (top - SEA_FLOOR) * smoothstep(0.0, EAST_SLOPE, x - east))
	var n := NORTH_TIP - z + _fbm(x, z, 80, 8) * 40.0
	if n <= 0.0:
		return h
	var beach := 1.8 - smoothstep(40.0, 120.0, n) * 1.2
	var north := top - (top - beach) * smoothstep(0.0, 35.0, n)
	if n > 120.0:
		north = beach - (beach - SEA_FLOOR) * smoothstep(120.0, 170.0, n)
	if n > 35.0 and x < west + 40.0:
		north = SEA_FLOOR  # Westkueste: Klippe direkt ins Meer, kein Strand
	return minf(h, north)


## Flusstal oestlich der Landzunge: Talboden, Ruecken zum Meer, Muendungssumpf im Nordosten.
static func _valley(x: float, z: float) -> float:
	if z > 420.0:
		return SEA_FLOOR
	var river := _river_at(z)
	var d := x - river.x
	if d < -170.0:
		return SEA_FLOOR
	var h := river.y + 2.0 + absf(d) * 0.03 + _fbm(x, z, 40, 9) * 1.5
	if d > 40.0:
		var ridge := river.y + (20.0 * smoothstep(50.0, 95.0, d) * (1.0 - smoothstep(130.0, 180.0, d))
				+ _fbm(x, z, 70, 10) * 6.0) * smoothstep(-260.0, -120.0, z)
		h = maxf(h, ridge)
	if d > 150.0:
		h -= (h - SEA_FLOOR) * smoothstep(150.0, 200.0, d)
	var m := 1.0 - smoothstep(MARSH.z * 0.8, MARSH.z * 1.2, Vector2(x - MARSH.x, (z - MARSH.y) * 0.8).length())
	h = lerpf(h, 0.5 + _fbm(x, z, 30, 14) * 1.6, m)
	if z < -380.0:
		h -= (h - SEA_FLOOR) * smoothstep(-420.0, -520.0, z + _fbm(x, z, 60, 15) * 30.0)
	return h


## Festland: huegelig (Wald im Westen hoeher), Grenzgebirge an Sued- und Seitenrand, Kante zum Meer/Tal.
static func _mainland(x: float, z: float) -> float:
	var hills := MAINLAND + _fbm(x, z, 140, 11) * 18.0 + maxf(-x - 150.0, 0.0) * 0.09 * (_fbm(x, z, 90, 12) + 0.5)
	var mountains := maxf(z - 690.0, 0.0) * 2.2 + maxf(absf(x) - 640.0, 0.0) * 1.8
	var edge := smoothstep(MAINLAND_EDGE - 5.0, MAINLAND_EDGE + 40.0, z + _fbm(x, z, 150, 13) * 60.0)
	return SEA_FLOOR + (hills + mountains - SEA_FLOOR) * edge


## Flussrinne: Sohle unter dem Wasserspiegel, flache Boeschung.
static func _carve_river(x: float, z: float, h: float) -> float:
	var river := _river_at(z)
	var d := absf(x - river.x)
	if d > RIVER_HALF or z > 700.0:
		return h
	return minf(h, river.y - 1.5 + d * 0.1)


static func _flatten(x: float, z: float, h: float) -> float:
	for f: Array in FLATS:
		var a: Vector2 = f[0]
		var b: Vector2 = f[1]
		var r: float = f[2]
		var p := Vector2(x, z)
		var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
		var target: float = f[3] if f[3] >= 0.0 else _raw(a.x, a.y)
		h = lerpf(target, h, smoothstep(r, r * 1.4, d))
	return h


## Fluss an z: (x der Mittellinie, Sohlenhoehe).
static func _river_at(z: float) -> Vector2:
	return Vector2(_interp(z, RIVER_Z, RIVER_X), _interp(z, RIVER_Z, RIVER_H))


static func _interp(t: float, keys: PackedFloat32Array, values: PackedFloat32Array) -> float:
	if t <= keys[0]:
		return values[0]
	for i in range(1, keys.size()):
		if t <= keys[i]:
			return lerpf(values[i - 1], values[i], (t - keys[i - 1]) / (keys[i] - keys[i - 1]))
	return values[-1]


## Rauschen in [-0.5, 0.5], Strukturgroesse scale (m), je seed eine Instanz.
static func _fbm(x: float, z: float, scale: float, seed_value: int) -> float:
	var n: FastNoiseLite = _noise.get(seed_value)
	if n == null:
		n = FastNoiseLite.new()
		n.seed = seed_value
		n.frequency = 1.0 / scale
		n.fractal_octaves = 3
		_noise[seed_value] = n
	return n.get_noise_2d(x, z) * 0.5


# --- Aufbau -----------------------------------------------------------------------------
## Ein Mesh mit RES x RES Vertices (Shader hebt sie an) + HeightMapShape3D (Abstand SIZE / (RES - 1)).
func _build_terrain(img: Image) -> void:
	var tex := ImageTexture.create_from_image(img)
	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN_SHADER
	mat.set_shader_parameter("height_map", tex)
	mat.set_shader_parameter("world_size", SIZE)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * SIZE
	plane.subdivide_width = RES - 2
	plane.subdivide_depth = RES - 2
	plane.material = mat
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = plane
	mi.custom_aabb = AABB(Vector3(-SIZE * 0.5, SEA_FLOOR, -SIZE * 0.5), Vector3(SIZE, 700.0, SIZE))
	add_child(mi)
	var shape := HeightMapShape3D.new()
	shape.update_map_data_from_image(img, 0.0, 1.0)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.scale = Vector3(SIZE / (RES - 1), 1.0, SIZE / (RES - 1))
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.add_child(col)
	add_child(body)


## Unsichtbare Decke (nur Guardian, nicht der Haken).
func _build_bounds() -> void:
	var shape := WorldBoundaryShape3D.new()
	shape.plane = Plane(Vector3.DOWN, -CEILING)
	var col := CollisionShape3D.new()
	col.shape = shape
	var body := StaticBody3D.new()
	body.name = "Ceiling"
	body.collision_layer = BoxCluster.BOUNDARY_LAYER
	body.collision_mask = 0
	body.add_child(col)
	add_child(body)


## Fluss-Band von der Quelle bis in die Muendung (UV.y = Anteil der Laenge), Wasserspiegel RIVER_WATER
## unter dem Ufer; das steile Stueck an der Festlandkante ist der Wasserfall (schaeumt im Shader).
func _build_river() -> void:
	var pts: Array[Vector3] = []
	var along: Array[float] = [0.0]
	var z := 700.0
	while z > MARSH.y:
		var r := _river_at(z)
		pts.append(Vector3(r.x, r.y - RIVER_WATER, z))
		if pts.size() > 1:
			along.append(along[-1] + pts[-1].distance_to(pts[-2]))
		z -= 6.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := Vector3(RIVER_HALF, 0, 0)
	for i in pts.size() - 1:
		var quad: Array[Vector3] = [pts[i] - side, pts[i] + side, pts[i + 1] + side, pts[i + 1] - side]
		var v := Vector2(along[i], along[i + 1]) / along[-1]
		var uv: Array[Vector2] = [Vector2(0, v.x), Vector2(1, v.x), Vector2(1, v.y), Vector2(0, v.y)]
		for k: int in [0, 2, 1, 0, 3, 2]:
			st.set_uv(uv[k])
			st.add_vertex(quad[k])
	st.generate_normals()
	add_child(_water("River", st.commit(), Vector2(RIVER_HALF * 2.0, along[-1]), Vector2(0, RIVER_FLOW)))


static func _plane(plane_size: Vector2) -> PlaneMesh:
	var plane := PlaneMesh.new()
	plane.size = plane_size
	return plane


## Wasserflaeche mit water-Shader (size_m = UV-Massstab in m, flow in m/s entlang UV).
static func _water(water_name: String, mesh: Mesh, size_m: Vector2, flow: Vector2) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = WATER_SHADER
	mat.set_shader_parameter("water_color", WATER_COLOR)
	mat.set_shader_parameter("size_m", size_m)
	mat.set_shader_parameter("flow", flow)
	var mi := MeshInstance3D.new()
	mi.name = water_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = SEA_LEVEL if water_name == "Sea" else 0.0
	return mi
