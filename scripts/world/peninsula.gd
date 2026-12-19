class_name Peninsula
extends Node3D
## Die Welt als EINE zusammenhaengende Landzunge (keine Kasten-Areale): Festland im Sueden (Kathedrale
## unter der Steilwand des Hochlands, Wald, Felsband-Lager, Ostwand), ein Hals als Hoehenruecken hinauf aufs
## erhoehte Plateau der Landzunge mit der Zuflucht, Steilklippen im Westen, im Osten ein langer,
## natuerlich geneigter Hang hinab zum Fluss, der vom Festland ueber einen Wasserfall ins Tal faellt und im
## Nordosten im Muendungssumpf ins Meer laeuft; Strand an der Nordspitze. Ringsum offenes Meer.
##
## Alles hat EINE feste Weltposition (CATHEDRAL_SITE, Mountain): Richtung, Abstand und Perspektive zu
## Kathedrale und Steilwand sind von ueberall dieselben – sie sind immer da (keine Kulissen pro Areal).
##
## Terrain: height_field() (analytisch, Rauschen) wird von tools/build_peninsula.gd nach HEIGHT_PATH
##   gebacken (RES x RES; R = Hoehe, G = nass (Flussufer/Graben/Becken), B = Wueste – fuers Faerben). Zur Laufzeit: ein Mesh (RES x RES Vertices) hebt der terrain-Shader auf
##   die Hoehen an (kein CPU-Mesh-Bau), Kollision = HeightMapShape3D aus demselben Bild -> Start ohne
##   Rechenlast, Sicht und Physik deckungsgleich, Monster haben ueberall Boden.
## Wasser (nur Optik, water-Shader): Meer als riesige Flaeche auf SEA_LEVEL, Fluss als Band entlang
##   RIVER_* mit weich ausgeblendeten Seiten – die Uferlinie formt das Gelaende (Mulde statt Rinne),
##   der Fluss maeandert und wechselt die Breite (steiles Stueck = Wasserfall, schaeumt).
## Festland-Landschaft: Wueste mit Duenen im Osten (desert_mask, gruen am Fluss und an der Oase), Mammutwald
##   im Westen (MammothGrove), zwei Wasserfaelle aus den Klammen der Steilwand (Mountain.FALLS) in Becken (POOLS).
## Felsbrocken: an Klippen und Steilufern liegen Brocken (ein MultiMesh, ein Body) – sie brechen die glatte
##   Kante des Hoehenfelds (Silhouette) und geben Grapple-Punkte.
## Grenzen: oben eine unsichtbare Ebene (WorldBoundaryShape3D auf BoxCluster.BOUNDARY_LAYER); Meer und
##   die Steilwand mit Grenzgebirge (Mountain) begrenzen seitlich (Rettung bei tiefem Wasser/zu weit draussen: WorldMapManager).

const SIZE := 1600.0
const RES := 513
const HEIGHT_PATH := "res://assets/world/peninsula_height.res"
const SEA_LEVEL := 0.0
const SEA_FLOOR := -30.0
const PLATEAU := 72.0
## So hoch ueber dem Gelaende wird geprueft, ob der Berg es bedeckt (m).
const COVER_PROBE := 2.0
const MAINLAND := 42.0
## Obergrenze fuer Flug und Schwung (unsichtbare Decke).
const CEILING := 420.0
## Plateau-Kanten (x West/Ost) je z (Norden = -z): dazwischen das Plateau, westlich Steilklippe,
## oestlich der lange Hang zum Fluss; Abstand der Plateau-Spitze im Norden zum Strand.
const EDGE_Z: PackedFloat32Array = [-430, -380, -300, 60, 180, 380, 420]
const EDGE_WEST: PackedFloat32Array = [-60, -160, -240, -230, -90, -85, -85]
const EDGE_EAST: PackedFloat32Array = [40, 120, 165, 165, 95, 85, 85]
const NORTH_TIP := -410.0
## Rippen und Rinnen in Klippen und Kuestenlinie (Strukturgroesse m, Versatz m): keine glatte Torten-Kante.
const GULLY_SCALE := 22.0
const GULLY_DEPTH := 28.0
## Zacken an der Klippen-Oberkante (Hoehe m, Breite des Rands m): keine gerade Tortenkante.
const RIM_CRAGS := 12.0
const RIM_WIDTH := 40.0
## Zacken in Gruppen (Strukturgroesse m): zerrissene Abschnitte wechseln mit ruhigen, kein Lattenzaun.
const CRAG_GROUPS := 110.0
## Felsbrocken an Klippen: Raster-Abstand (m), Mindest-Steigung, Anteil der Kandidaten, Groesse (m),
## Hoehenbereich (vom Meeresgrund nur die Brandungszone).
const CLIFF_ROCK_STEP := 10.0
const CLIFF_ROCK_SLOPE := 1.1
const CLIFF_ROCK_SHARE := 0.4
const CLIFF_ROCK_SIZE := Vector2(4.0, 14.0)
const CLIFF_ROCK_SEGMENTS := 7
const CLIFF_ROCK_HEIGHT := Vector2(-6.0, PLATEAU + 6.0)
const CLIFF_ROCK_COLOR := Color(0.36, 0.34, 0.32)
const WEST_CLIFF := 35.0
const EAST_SLOPE := 190.0
## Fluss: Mittellinie x und Sohlenhoehe je z – Quelle im Festland, Wasserfall an der Festlandkante
## (z ~ 420), Tal am Osthang, Muendung im Nordosten.
const RIVER_Z: PackedFloat32Array = [-560, -300, -200, -100, 100, 300, 410, 430, 700]
const RIVER_X: PackedFloat32Array = [300, 350, 360, 345, 330, 320, 330, 330, 360]
const RIVER_H: PackedFloat32Array = [-2, 0.6, 1.5, 3, 7, 11, 14, 38, 41]
## Maeander (Strukturgroesse, Ausschlag in m) und Breite: halbe Breite der Mulde, schwankt um RIVER_WIDTH_VAR.
const MEANDER_SCALE := 160.0
const MEANDER_AMP := 60.0
const RIVER_HALF := 22.0
const RIVER_WIDTH_VAR := 0.8
## Mulde: Sohle RIVER_BED unter der Mittellinie, Boeschung steigt quadratisch um RIVER_BANK bis zum Rand.
const RIVER_BED := 1.5
const RIVER_BANK := 3.8
## Wasserspiegel unter der Mittellinie, Band-Breite (Anteil der Mulde, Rand liegt unter dem Ufer), Stroemung.
const RIVER_WATER := 0.6
const RIVER_RIBBON := 0.8
const RIVER_FLOW := 3.0
const RIVER_END := 700.0
## Wasserlinie am Flussufer (m): duenner als am Meer, sonst saeumt sie die flache Mulde wie eine Fahrbahn.
const RIVER_FOAM := 0.08
## Muendungssumpf (Mitte x/z, Radius), Festlandkante (z).
const MARSH := Vector3(380, -300, 140)
const MAINLAND_EDGE := 400.0
## Ebene Bauplaetze (Kapsel a -> b, Radius, Hoehe; < 0 = Gelaendehoehe der Mitte): Vorhof, Kathedrale mit
## Nische (Rand im Fels der Steilwand), Zuflucht auf der Landzunge, Aussenlager (Wald, Felsband, Muendung).
const FLATS := [
	[Vector2(0, 395), Vector2(0, 520), 60.0, MAINLAND + 2.0],
	[Vector2(0, 520), Vector2(0, 790), 125.0, MAINLAND + 2.0],
	[Vector2(0, -150), Vector2(0, -150), 90.0, PLATEAU],
	[Vector2(-300, 490), Vector2(-300, 490), 26.0, -1.0],
	[Vector2(-560, 510), Vector2(-560, 510), 24.0, -1.0],
	[Vector2(420, -230), Vector2(420, -230), 22.0, 1.2],
]
## Kathedrale: feste Weltposition (Mitte des Schiffs am Boden) am Fuss der Steilwand, Portal nach Norden
## zur Landzunge (gedreht), Chor tief in der Felsnische.
const CATHEDRAL_SITE := Vector3(0, MAINLAND + 2.0, 600)
const CATHEDRAL_FACING := PI
## Zuflucht (Expeditionslager): Mitte, Graben als abgerundetes Quadrat (halbe Seite, Eckradius, halbe Breite),
## Tiefe; an den Toren (Richtung ab Mitte: Hals, Osthang, Nordspitze) bleibt ein Erddamm (halbe Breite).
const HQ_CENTER := Vector2(0, -150)
const DITCH := Vector3(84.0, 20.0, 8.0)
const DITCH_DEPTH := 4.0
const HQ_GATES: Array[Vector2] = [Vector2(0, 1), Vector2(0.919, 0.394), Vector2(0, -1)]
const GATE_DAM := 7.0
## Wueste im Osten des Festlands: Mitte x/z, Radius (Rand verrauscht); Duenen (Hoehe, Wellenlaenge m);
## entlang des Flusses bleibt ein gruener Streifen (Sand ab / voll ab Abstand zur Flussmitte, m).
const DESERT := Vector3(530, 560, 175)
const DUNES := Vector2(8.0, 55.0)
const OASIS_STRIP := Vector2(45.0, 100.0)
## Becken am Fuss der Wasserfaelle (Mountain.FALLS): x, z, Radius, Wasserspiegel; Tiefe und Uferhoehe (m).
const POOLS: Array[Vector4] = [Vector4(360, 704, 24, 40.4), Vector4(726, 465, 22, 41.5)]
const POOL_DEPTH := 3.0
const POOL_RIM := 1.5
## Kantenlaenge der Wasserflaeche (Anteil des Radius).
const POOL_PLANE := 1.7
## Wasserfall-Band: halbe Breite (m), Fliessgeschwindigkeit (m/s), Probenabstand entlang des Laufs (m).
const FALL_HALF := 9.0
const FALL_FLOW := 9.0
const FALL_STEP := 8.0

## Terrain-Farben (gedaempft): Gras/Moos auf Flaechen, Fels an Haengen, Sand/Schlamm am Wasser.
const TERRAIN_SHADER := preload("res://assets/shaders/terrain.gdshader")
const WATER_SHADER := preload("res://assets/shaders/water.gdshader")
const WATER_COLOR := Color(0.06, 0.14, 0.17, 0.82)
## Fluss: flacher und klarer als das Meer (Bett und Ufer scheinen durch).
const RIVER_COLOR := Color(0.1, 0.19, 0.19, 0.55)
const SEA_SIZE := 16000.0

static var _noise := {}

var _heights := PackedFloat32Array()


func _ready() -> void:
	var img := load(HEIGHT_PATH) as Image
	var heights := img.duplicate() as Image
	heights.convert(Image.FORMAT_RF)  # nur R: Kollision + height_at
	_heights = heights.get_data().to_float32_array()
	_build_terrain(img, heights)
	_build_bounds()
	add_child(_water("Sea", _plane(Vector2.ONE * SEA_SIZE), Vector2.ONE * SEA_SIZE, Vector2.ZERO))
	_build_river()
	_build_falls()
	_build_cliff_rocks()
	var cathedral := Cathedral.new()
	cathedral.name = "Cathedral"
	cathedral.position = CATHEDRAL_SITE
	cathedral.rotation.y = CATHEDRAL_FACING
	add_child(cathedral)
	var mountain := Mountain.new()
	mountain.name = "Mountain"
	add_child(mountain)
	var grove := MammothGrove.new()
	grove.name = "MammothGrove"
	add_child(grove)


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


## Begehbarer Bodenpunkt an p.x/p.z: Gelaende, wo die Steilwand es bedeckt deren Oberflaeche (Hochland,
## Felsband). In der Nische, unter der Felsstirn und in Tunneln bleibt es das Gelaende (nicht bedeckt).
func ground_point(p: Vector3) -> Vector3:
	var y := height_at(p.x, p.z)
	if Mountain.solid(Vector3(p.x, y + COVER_PROBE, p.z)):
		y = Mountain.floor_at(p.x, p.z, y)  # die Wand bedeckt das Gelaende: auf Hochland bzw. Felsband
	return Vector3(p.x, y, p.z)


## Analytische Hoehe (nur zum Backen): Landzunge, Flusstal, Festland, Flussrinne, Bauplaetze.
static func height_field(x: float, z: float) -> float:
	return _pools(x, z, _ditch(x, z, _flatten(x, z, _carve_river(x, z, _raw(x, z)))))


static func _raw(x: float, z: float) -> float:
	return maxf(maxf(_peninsula(x, z), _valley(x, z)), _mainland(x, z))


static func bake_image() -> Image:
	var img := Image.create_empty(RES, RES, false, Image.FORMAT_RGBF)
	for j in RES:
		for i in RES:
			var p := (Vector2(i, j) / (RES - 1) - Vector2.ONE * 0.5) * SIZE
			var wet := maxf(maxf(river_bank(p.x, p.y), ditch_mask(p.x, p.y)), pool_shore(p.x, p.y))
			img.set_pixel(i, j, Color(height_field(p.x, p.y), wet, desert_mask(p.x, p.y)))
	return img


## Flussbett und Boeschung (1 = Mitte, 0 = ausserhalb der Mulde), nur fuers Faerben.
static func river_bank(x: float, z: float) -> float:
	if z > RIVER_END:
		return 0.0
	return 1.0 - smoothstep(0.5, 1.0, absf(x - _river_at(z).x) / _river_half(z))


## Plateau mit Steilklippe im Westen, langem Hang im Osten; der Hals faellt nach Sueden aufs Festland ab,
## die Nordspitze bricht auf einen Strand.
static func _peninsula(x: float, z: float) -> float:
	# Zwei Groessen von Rinnen, damit die Klippenwand nicht gleichmaessig gerillt wirkt.
	var gully := (_fbm(x, z, GULLY_SCALE, 20) + _fbm(x, z, GULLY_SCALE * 2.7, 25) * 0.8) * GULLY_DEPTH
	var west := _interp(z, EDGE_Z, EDGE_WEST) + _fbm(x, z, 90, 5) * 30.0 + gully
	var east := _interp(z, EDGE_Z, EDGE_EAST) + _fbm(x, z, 90, 6) * 24.0
	var n := NORTH_TIP - z + _fbm(x, z, 80, 8) * 40.0 + gully
	var rim := maxf(1.0 - smoothstep(0.0, RIM_WIDTH, x - west), 1.0 - smoothstep(0.0, RIM_WIDTH, -n))
	var top := PLATEAU + _fbm(x, z, 60, 7) * 4.0 + _rim_crags(x, z) * rim
	if z > 180.0:
		top = lerpf(top, MAINLAND, smoothstep(180.0, 400.0, z))
	var h := minf(top - (top - SEA_FLOOR) * smoothstep(0.0, WEST_CLIFF, west - x),
			top - (top - SEA_FLOOR) * smoothstep(0.0, EAST_SLOPE, x - east))
	if n <= 0.0:
		return h
	var beach := 1.8 - smoothstep(40.0, 120.0, n) * 1.2
	var north := top - (top - beach) * smoothstep(0.0, 35.0, n)
	if n > 120.0:
		north = beach - (beach - SEA_FLOOR) * smoothstep(120.0, 170.0, n)
	# Westkueste: Steilklippe direkt ins Meer statt Strand (weich zum Strand hin uebergeblendet).
	var drop := top - (top - SEA_FLOOR) * smoothstep(35.0, 35.0 + WEST_CLIFF, n)
	north = lerpf(minf(north, drop), north, smoothstep(west + 20.0, west + 60.0, x))
	return minf(h, north)


## Zacken am Klippenrand: einzelne hohe Spitzen (quadriertes Rauschen) + kleine Splitter,
## nur in Abschnitten, die das langwellige Gruppen-Rauschen freigibt.
static func _rim_crags(x: float, z: float) -> float:
	var groups := smoothstep(-0.15, 0.2, _fbm(x, z, CRAG_GROUPS, 23))
	var spire := maxf(_fbm(x, z, 18, 22) * 2.0 + 0.15, 0.0)
	var chips := absf(_fbm(x, z, 7, 24))
	return (spire * spire * 1.6 + chips * 0.5) * groups * RIM_CRAGS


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


## Festland: huegelig (Wald im Westen hoeher), Kante zum Meer/Tal; den Rand bildet die Steilwand (Mountain).
static func _mainland(x: float, z: float) -> float:
	var hills := MAINLAND + _fbm(x, z, 140, 11) * 18.0 + maxf(-x - 150.0, 0.0) * 0.09 * (_fbm(x, z, 90, 12) + 0.5)
	hills += _dunes(x, z) * desert_mask(x, z)
	var edge := smoothstep(MAINLAND_EDGE - 5.0, MAINLAND_EDGE + 40.0, z + _fbm(x, z, 150, 13) * 60.0)
	return SEA_FLOOR + (hills - SEA_FLOOR) * edge


## Wueste 0..1 (Mitte = 1): Duenen im Gelaende, Sand im terrain-Shader (B-Kanal). Am Fluss und um das
## Becken des Ostfalls bleibt es gruen (Oase).
static func desert_mask(x: float, z: float) -> float:
	var d := Vector2(x - DESERT.x, z - DESERT.y).length() + _fbm(x, z, 120, 32) * 80.0
	var m := 1.0 - smoothstep(DESERT.z * 0.65, DESERT.z, d)
	if m <= 0.0:
		return 0.0
	m *= smoothstep(OASIS_STRIP.x, OASIS_STRIP.y, absf(x - _river_at(minf(z, RIVER_END)).x))
	for pool in POOLS:
		m *= smoothstep(pool.z * 1.5, pool.z * 4.0, Vector2(x - pool.x, z - pool.y).length())
	return m


## Duenen: lange, schraeg liegende Kaemme (Wellenlaenge DUNES.y), verbogen und unterbrochen vom Rauschen.
static func _dunes(x: float, z: float) -> float:
	var u := (x * 0.8 + z * 0.6) / DUNES.y + _fbm(x, z, 140, 30) * 2.0
	return pow(sin(u * PI), 2.0) * DUNES.x + _fbm(x, z, 45, 31) * 3.0


## Becken unter den Wasserfaellen: runde Mulde unter dem Wasserspiegel, Ufer steigt sanft an.
static func _pools(x: float, z: float, h: float) -> float:
	for pool in POOLS:
		var d := Vector2(x - pool.x, z - pool.y).length() / pool.z
		if d < 2.0:
			h = minf(h, pool.w - POOL_DEPTH + (POOL_DEPTH + POOL_RIM) * d * d)
	return h


## Nasses Ufer um die Becken (0..1, fuers Faerben).
static func pool_shore(x: float, z: float) -> float:
	var w := 0.0
	for pool in POOLS:
		w = maxf(w, 1.0 - smoothstep(0.8, 1.3, Vector2(x - pool.x, z - pool.y).length() / pool.z))
	return w


## Flussmulde: Sohle unter dem Wasserspiegel, Boeschung steigt quadratisch -> die Uferlinie folgt dem
## Gelaende (keine senkrechte Kante, kein gerader Saum).
static func _carve_river(x: float, z: float, h: float) -> float:
	if z > RIVER_END:
		return h
	var river := _river_at(z)
	var d := absf(x - river.x) / _river_half(z)
	if d > 2.0:
		return h
	return minf(h, river.y - RIVER_BED + RIVER_BANK * d * d)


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


## Graben ums Expeditionslager (Mulde, Boeschung max. 45 Grad), an den Toren ein Erddamm.
static func _ditch(x: float, z: float, h: float) -> float:
	return h - DITCH_DEPTH * ditch_mask(x, z)


## Graben-Anteil 0..1 (Grabenmitte = 1, Damm/ausserhalb = 0): formt das Gelaende, faerbt die Erde dunkel.
static func ditch_mask(x: float, z: float) -> float:
	var p := Vector2(x, z) - HQ_CENTER
	var t := absf(rounded_square(p, DITCH.x, DITCH.y)) / DITCH.z
	if t >= 1.0:
		return 0.0
	var dam := 1.0
	for g in HQ_GATES:
		if p.dot(g) > 0.0:
			dam = minf(dam, smoothstep(GATE_DAM, GATE_DAM + 4.0, absf(p.cross(g))))
	return (1.0 - t * t) * dam


## Abstand zum Rand eines abgerundeten Quadrats um den Ursprung (< 0 = innen).
static func rounded_square(p: Vector2, half: float, corner: float) -> float:
	var q := p.abs() - Vector2.ONE * (half - corner)
	return q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - corner


## Liegt p (relativ zur Lager-Mitte) in der Torgasse (halbe Breite half)?
static func in_gate(p: Vector2, half: float) -> bool:
	for g in HQ_GATES:
		if p.dot(g) > 0.0 and absf(p.cross(g)) < half:
			return true
	return false


## Fluss an z: (x der Mittellinie mit Maeander, Hoehe der Mittellinie).
static func _river_at(z: float) -> Vector2:
	var x := _interp(z, RIVER_Z, RIVER_X) + _fbm(0.0, z, MEANDER_SCALE, 16) * MEANDER_AMP
	return Vector2(x, _interp(z, RIVER_Z, RIVER_H))


## Halbe Breite der Flussmulde an z (schwankt: Engstellen und Weiten).
static func _river_half(z: float) -> float:
	return RIVER_HALF * (1.0 + _fbm(0.0, z, 90.0, 17) * RIVER_WIDTH_VAR)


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
func _build_terrain(img: Image, heights: Image) -> void:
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
	shape.update_map_data_from_image(heights, 0.0, 1.0)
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
## unter der Mittellinie, quer zur Laufrichtung so breit wie die Mulde (Raender liegen unter dem Ufer und
## werden weich ausgeblendet); das steile Stueck an der Festlandkante ist der Wasserfall (schaeumt im Shader).
func _build_river() -> void:
	var rows := _river_rows()
	var river := _water("River", _strip(rows), Vector2(RIVER_HALF * 2.0 * RIVER_RIBBON, _length(rows)),
			Vector2(0, RIVER_FLOW))
	var mat := river.material_override as ShaderMaterial
	mat.set_shader_parameter("water_color", RIVER_COLOR)
	mat.set_shader_parameter("soft_sides", 1.0)
	mat.set_shader_parameter("contact_foam", RIVER_FOAM)
	add_child(river)


## Wasserfaelle aus den Klammen der Steilwand (Band entlang Mountain.FALLS, schaeumt am steilen Stueck)
## und ihre Becken (Wasserflaeche auf dem Spiegel).
func _build_falls() -> void:
	for i in Mountain.FALLS.size():
		var rows := _fall_rows(Mountain.FALLS[i])
		var fall := _water("Fall%d" % i, _strip(rows), Vector2(FALL_HALF * 2.0, _length(rows)), Vector2(0, FALL_FLOW))
		(fall.material_override as ShaderMaterial).set_shader_parameter("water_color", RIVER_COLOR)
		add_child(fall)
	for i in POOLS.size():
		# Flaeche kleiner als die Mulde: ihre Ecken bleiben unter dem Ufer.
		var size := Vector2.ONE * POOLS[i].z * POOL_PLANE
		var pool := _water("Pool%d" % i, _plane(size), size, Vector2.ZERO)
		pool.position = Vector3(POOLS[i].x, POOLS[i].w, POOLS[i].y)
		(pool.material_override as ShaderMaterial).set_shader_parameter("water_color", RIVER_COLOR)
		add_child(pool)


## Querschnitte eines Wasserfalls alle FALL_STEP m entlang des Laufs, quer zur waagerechten Richtung.
static func _fall_rows(path: PackedVector3Array) -> Array[PackedVector3Array]:
	var rows: Array[PackedVector3Array] = []
	for i in path.size() - 1:
		var dir := path[i + 1] - path[i]
		var side := Vector3(dir.x, 0, dir.z).normalized().cross(Vector3.UP) * FALL_HALF
		var n := maxi(ceili(dir.length() / FALL_STEP), 1)
		for k in range(0 if i == 0 else 1, n + 1):
			var c := path[i].lerp(path[i + 1], float(k) / n)
			rows.append(PackedVector3Array([c - side, c + side]))
	return rows


## Band aus Querschnitten (links, rechts) als Dreiecke; UV.y = Anteil der Laenge.
static func _strip(rows: Array[PackedVector3Array]) -> ArrayMesh:
	var total := _length(rows)
	var along := 0.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rows.size() - 1:
		var step := (rows[i][0] + rows[i][1]).distance_to(rows[i + 1][0] + rows[i + 1][1]) * 0.5
		var quad: Array[Vector3] = [rows[i][0], rows[i][1], rows[i + 1][1], rows[i + 1][0]]
		var v := Vector2(along, along + step) / total
		var uv: Array[Vector2] = [Vector2(0, v.x), Vector2(1, v.x), Vector2(1, v.y), Vector2(0, v.y)]
		for k: int in [0, 2, 1, 0, 3, 2]:
			st.set_uv(uv[k])
			st.add_vertex(quad[k])
		along += step
	st.generate_normals()
	return st.commit()


static func _length(rows: Array[PackedVector3Array]) -> float:
	var total := 0.0
	for i in range(1, rows.size()):
		total += (rows[i][0] + rows[i][1]).distance_to(rows[i - 1][0] + rows[i - 1][1]) * 0.5
	return total


## Querschnitte des Flussbands (links, rechts) alle 6 m, quer zur Laufrichtung.
static func _river_rows() -> Array[PackedVector3Array]:
	var centers: Array[Vector3] = []
	var z := RIVER_END
	while z > MARSH.y:
		var r := _river_at(z)
		centers.append(Vector3(r.x, r.y - RIVER_WATER, z))
		z -= 6.0
	var rows: Array[PackedVector3Array] = []
	for i in centers.size():
		var dir := centers[mini(i + 1, centers.size() - 1)] - centers[maxi(i - 1, 0)]
		var side := Vector3(dir.x, 0, dir.z).normalized().cross(Vector3.UP) * _river_half(centers[i].z) * RIVER_RIBBON
		rows.append(PackedVector3Array([centers[i] - side, centers[i] + side]))
	return rows


## Brocken an steilen Stellen des Hoehenfelds: halb eingesunken, verkippt, flach bis rund.
func _build_cliff_rocks() -> void:
	var xforms := _cliff_rock_transforms()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = OrganicMesh.boulder(1.0, 0.6, 5, Color.WHITE, CLIFF_ROCK_SEGMENTS)
	mm.instance_count = xforms.size()
	var body := StaticBody3D.new()
	body.name = "CliffRocksBody"
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		var shape := SphereShape3D.new()
		shape.radius = xforms[i].basis.get_scale().x * 0.8
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = xforms[i].origin
		body.add_child(col)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "CliffRocks"
	mmi.multimesh = mm
	mmi.material_override = BoxCluster.stone_material(CLIFF_ROCK_COLOR)
	add_child(mmi)
	add_child(body)


func _cliff_rock_transforms() -> Array[Transform3D]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var out: Array[Transform3D] = []
	var n := int(SIZE / CLIFF_ROCK_STEP)
	for j in n:
		for i in n:
			var x := (i + rng.randf()) * CLIFF_ROCK_STEP - SIZE * 0.5
			var z := (j + rng.randf()) * CLIFF_ROCK_STEP - SIZE * 0.5
			var h := height_at(x, z)
			if h < CLIFF_ROCK_HEIGHT.x or h > CLIFF_ROCK_HEIGHT.y or _slope_at(x, z) < CLIFF_ROCK_SLOPE \
					or rng.randf() > CLIFF_ROCK_SHARE:
				continue
			var s := rng.randf_range(CLIFF_ROCK_SIZE.x, CLIFF_ROCK_SIZE.y)
			var up := _normal_at(x, z)
			var b := Basis(Vector3.UP.cross(up).normalized(), Vector3.UP.angle_to(up)) \
					* Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.4, 0.7), s))
			out.append(Transform3D(b, Vector3(x, h, z) - up * s * 0.3))
	return out


## Gelaende-Normale an x/z (Brocken liegen als Platten am Hang statt als Eier).
func _normal_at(x: float, z: float) -> Vector3:
	var d := 2.0
	return Vector3(height_at(x - d, z) - height_at(x + d, z), 2.0 * d, height_at(x, z - d) - height_at(x, z + d)).normalized()


## Steigung (Hoehe je m) an x/z, aus dem gebackenen Feld.
func _slope_at(x: float, z: float) -> float:
	var d := 2.0
	return maxf(absf(height_at(x + d, z) - height_at(x - d, z)), absf(height_at(x, z + d) - height_at(x, z - d))) / (2.0 * d)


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
