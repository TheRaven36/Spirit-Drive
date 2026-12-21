class_name Island
extends Node3D
## Die grosse Insel: das Massiv (Highland: Hochplateau mit Schneegipfel in der Mitte) und ringsum das
## Tiefland bis zur Kueste, rund um CENTER. Im Norden bleiben Landzunge, Festland und Steilwand
## (Peninsula, Mountain); links und rechts der Landzunge liegen Buchten (FJORD), damit sie frei hinausragt.
## Biome als Sektoren um CENTER (0 Grad = Norden, im Uhrzeigersinn):
##   Muendungssumpf (NO, flach mit Prielen), Glutduenen (O, Duenen, Tafelberge, Canyon des Ostflusses),
##   Seenplatte (S, Seen in Kesseln mit Moraenenwaellen), Mammutwald (SW, Huegel; MammothGrove),
##   Steppe (W, flach, Einschlagkrater mit See), Wurzelwald (NW, tiefe Schluchten).
## Drei Fluesse kommen vom Massiv: Oberlauf auf dem Plateau, Wasserfall ueber den Massiv-Rand, Unterlauf
## durchs Tiefland ins Meer.
## Nur Formen (statisch: height, wet, desert_mask, open_ground; zum Backen) und das Wasser (dieser Knoten).

const CENTER := Vector2(0, 1900)
const RADIUS := 1950.0
## Kueste: relativer Ausschlag, Strukturgroesse (m).
const COAST_WAVE := Vector2(0.045, 600.0)
## Meeresgrund: Gefaelle vor der Kueste (m je m) bis zur tiefsten Stelle (dort steht der Waechter-Ring).
const SHELF := 0.25
const DEEP := -55.0
## Tiefland: Anstieg ins Land (m je m, bis Abstand m), Huegel (Hoehe, Strukturgroesse m), Strand (m).
const RISE := Vector2(0.05, 700.0)
const HILLS := Vector2(28.0, 320.0)
const BEACH := 40.0
## Buchten neben der Landzunge (x von, x bis, bis z; weicher Rand m): dort bleibt Meer.
const FJORD := Vector3(-470.0, 650.0, 430.0)
const FJORD_SOFT := 70.0
const FJORD_FLOOR := -30.0
## Biom-Sektoren (Mitte, halbe Breite in Grad), weicher Uebergang (Grad), verrauschte Grenzen (Grad).
const SWAMP := Vector2(50, 25)
const DUNES := Vector2(105, 30)
const LAKES := Vector2(167, 33)
const GROVE := Vector2(230, 30)
const STEPPE := Vector2(282, 22)
const ROOTS := Vector2(320, 16)
const SECTOR_SOFT := 12.0
const SECTOR_WARP := 18.0
## Sumpf: Hoehe (m), Priele (Tiefe m, Strukturgroesse m).
const SWAMP_H := 4.0
const CHANNELS := Vector2(3.0, 420.0)
## Duenen (Hub m, Wellenlaenge m); Tafelberge (x, z, Radius, Hoehe ueber Grund) mit steilen Flanken (m).
const DUNE := Vector2(12.0, 80.0)
const MESAS: Array[Vector4] = [Vector4(1350, 1600, 110, 90), Vector4(1620, 2120, 90, 80),
		Vector4(1300, 2450, 120, 105), Vector4(1350, 2800, 80, 70)]
const MESA_EDGE := 30.0
## Kessel (x, z, Radius, Wasserspiegel) mit Wall (m ueber dem Spiegel): Seen der Seenplatte, Krater der
## Steppe (hoher Ringwall). Tiefe unter dem Spiegel (m), Ufer-Buchten (Anteil am Radius).
const BASINS: Array[Vector4] = [Vector4(-250, 3250, 170, 22), Vector4(400, 3250, 130, 20),
		Vector4(-650, 3350, 120, 20), Vector4(430, 3560, 95, 6), Vector4(-1400, 1650, 200, 30)]
const BASIN_RIM: PackedFloat32Array = [3.0, 3.0, 3.0, 3.0, 45.0]
const BASIN_DEPTH := 6.0
const BASIN_WAVE := 0.4
## Wurzelwald: Schluchten (Tiefe m, Strukturgroesse m, Schaerfe).
const RAVINES := Vector3(26.0, 380.0, 8.0)
## Fluesse: Oberlauf auf dem Plateau (bis zur Kante), Unterlauf vom Fuss des Falls bis ins Meer
## (x, Wasserspiegel, z). Fall = Kante -> Fuss, als schmale Kerbe im Massiv-Rand.
const UPPER: Array[PackedVector3Array] = [
	[Vector3(420, 312, 2050), Vector3(650, 308, 1960), Vector3(891, 304, 1883)],
	[Vector3(60, 330, 2640), Vector3(150, 327, 2820), Vector3(185, 316, 2939)],
	[Vector3(-420, 324, 2300), Vector3(-660, 316, 2330), Vector3(-864, 300, 2347)],
]
const LOWER: Array[PackedVector3Array] = [
	[Vector3(1090, 40, 1860), Vector3(1350, 36, 1900), Vector3(1650, 16, 1850), Vector3(1870, 3, 1830), Vector3(2020, -1, 1800)],
	[Vector3(220, 46, 3160), Vector3(80, 36, 3300), Vector3(-20, 22, 3520), Vector3(-25, 1, 3800), Vector3(-30, -1, 3930)],
	[Vector3(-1100, 46, 2380), Vector3(-1350, 36, 2300), Vector3(-1650, 14, 2380), Vector3(-1870, 0.5, 2330), Vector3(-2020, -1, 2300)],
]
## Kerbe des Falls (halbe Breite, Tiefe m) und Becken am Fuss (Radius m).
const NOTCH := Vector2(16.0, 7.0)
const FALL_POOL := 34.0
## Suedlager (Aussenlager im Sueden der Insel, gegenueber der Landzunge): Mitte x/z, Radius des ebenen Bauplatzes (m).
const CAMP := Vector3(-400, 3650, 40.0)
## Mammutwald-Bereich fuer MammothGrove (Rechteck).
const GROVE_AREA := Rect2(-1700, 2200, 1050, 1150)
## Oase: Sand erst ab / voll ab Abstand zum Ostfluss (m).
const OASIS := Vector2(30.0, 110.0)
const LAKE_COLOR := Color(0.08, 0.17, 0.2, 0.7)


func _ready() -> void:
	for i in UPPER.size():
		_add_stream("River%dUpper" % i, UPPER[i])
		_add_stream("River%dLower" % i, LOWER[i])
		var fall: PackedVector3Array = [UPPER[i][-1], LOWER[i][0]]
		var rows := Peninsula._fall_rows(fall)
		var water := Peninsula._water("River%dFall" % i, Peninsula._strip(rows),
				Vector2(Peninsula.FALL_HALF * 2.0, Peninsula._length(rows)), Vector2(0, Peninsula.FALL_FLOW))
		(water.material_override as ShaderMaterial).set_shader_parameter("water_color", Peninsula.RIVER_COLOR)
		add_child(water)
	for i in BASINS.size():
		var b := BASINS[i]
		var size := Vector2.ONE * b.z * 2.8
		var lake := Peninsula._water("Lake%d" % i, Peninsula._plane(size), size, Vector2.ZERO)
		lake.position = Vector3(b.x, b.w, b.y)
		(lake.material_override as ShaderMaterial).set_shader_parameter("water_color", LAKE_COLOR)
		add_child(lake)


func _add_stream(stream_name: String, stream: PackedVector3Array) -> void:
	var rows := Highland._stream_rows(stream)
	var water := Peninsula._water(stream_name, Peninsula._strip(rows),
			Vector2(Highland.STREAM_HALF * 2.0, Peninsula._length(rows)), Vector2(0, Highland.STREAM_FLOW))
	var mat := water.material_override as ShaderMaterial
	mat.set_shader_parameter("water_color", Peninsula.RIVER_COLOR)
	mat.set_shader_parameter("soft_sides", 1.0)
	add_child(water)


# --- Formen -------------------------------------------------------------------------
## Hoehe der Insel an x/z (zum Backen): Massiv oder Tiefland, Fluesse, Kessel.
static func height(x: float, z: float) -> float:
	var h := maxf(lowland(x, z), Highland.height(x, z))
	for i in UPPER.size():
		h = Highland._carve(x, z, h, UPPER[i])
		h = Highland._carve(x, z, h, LOWER[i])
		h = _notch(x, z, h, UPPER[i][-1], LOWER[i][0])
	for i in BASINS.size():
		h = _basin(x, z, h, BASINS[i], BASIN_RIM[i])
	return _camp(x, z, h)


## Bauplatz des Suedlagers: eben auf der Hoehe seiner Mitte, Rand laeuft weich aus.
static func _camp(x: float, z: float, h: float) -> float:
	var d := Vector2(x - CAMP.x, z - CAMP.y).length()
	if d >= CAMP.z * 1.5:
		return h
	return lerpf(lowland(CAMP.x, CAMP.y), h, smoothstep(CAMP.z, CAMP.z * 1.5, d))


## Tiefland mit Biomen (im Meer der Meeresgrund, in den Buchten neben der Landzunge Wasser).
static func lowland(x: float, z: float) -> float:
	var d := coast_distance(x, z)
	var h := maxf(DEEP, d * SHELF)
	if d > 0.0:
		var hills := (_fbm(x, z, HILLS.y, 80) + 0.5) * HILLS.x * smoothstep(BEACH, BEACH * 5.0, d)
		h = minf(d, RISE.y) * RISE.x + hills * (1.0 - 0.5 * _sector(x, z, STEPPE)) * (1.0 + 0.4 * _sector(x, z, GROVE))
		h -= _ravines(x, z) * _sector(x, z, ROOTS)
		h += _dunes(x, z) * desert_mask(x, z)
		h = lerpf(h, SWAMP_H - _channels(x, z), _sector(x, z, SWAMP) * smoothstep(0.0, BEACH, d))
		h = _mesas(x, z, h)
	return lerpf(h, FJORD_FLOOR, _fjord(x, z))


## Abstand zur Kueste (m, > 0 an Land).
static func coast_distance(x: float, z: float) -> float:
	var r := Vector2(x, z).distance_to(CENTER) / (RADIUS * (1.0 + _fbm(x, z, COAST_WAVE.y, 81) * COAST_WAVE.x * 2.0))
	return (1.0 - r) * RADIUS


## 1 in den Buchten neben der Landzunge (dort Meer), weich auslaufend.
static func _fjord(x: float, z: float) -> float:
	var n := _fbm(x, z, 160.0, 82) * FJORD_SOFT
	var inside := minf(minf(x - FJORD.x, FJORD.y - x), FJORD.z - z) + n
	return smoothstep(-FJORD_SOFT * 0.5, FJORD_SOFT * 0.5, inside)


## Weiches Sektor-Gewicht 0..1 um CENTER (Mitte, halbe Breite in Grad), Grenzen verrauscht.
static func _sector(x: float, z: float, s: Vector2) -> float:
	var a := rad_to_deg(atan2(x - CENTER.x, -(z - CENTER.y))) + _fbm(x, z, 500.0, 83) * SECTOR_WARP * 2.0
	var off := absf(wrapf(a - s.x, -180.0, 180.0))
	return clampf((s.y + SECTOR_SOFT - off) / (2.0 * SECTOR_SOFT), 0.0, 1.0)


static func _ravines(x: float, z: float) -> float:
	var v := clampf(1.0 - absf(_fbm(x, z, RAVINES.y, 84)) * RAVINES.z, 0.0, 1.0)
	return v * v * RAVINES.x


static func _channels(x: float, z: float) -> float:
	var v := clampf(1.0 - absf(_fbm(x, z, CHANNELS.y, 85)) * 10.0, 0.0, 1.0)
	return v * CHANNELS.x


static func _dunes(x: float, z: float) -> float:
	var u := (x * 0.8 + z * 0.6) / DUNE.y + _fbm(x, z, 240.0, 86) * 1.5
	return pow(sin(u * PI), 2.0) * DUNE.x + _fbm(x, z, 60.0, 87) * 2.0


## Tafelberge: flache Kuppe auf fester Hoehe, steile Flanken.
static func _mesas(x: float, z: float, h: float) -> float:
	for m in MESAS:
		var d := Vector2(x - m.x, z - m.y).length() + _fbm(x, z, 70.0, 88) * 30.0 - m.z
		if d < MESA_EDGE:
			var top := lowland_base(m.x, m.y) + m.w
			h = maxf(h, lerpf(top, h, smoothstep(0.0, MESA_EDGE, d)))
	return h


## Grundhoehe des Tieflands ohne Biom-Formen (fuer feste Hoehen wie die Tafelberge).
static func lowland_base(x: float, z: float) -> float:
	return minf(maxf(coast_distance(x, z), 0.0), RISE.y) * RISE.x + HILLS.x * 0.5


## Kessel: Mulde unter dem Spiegel, Wall auf mindestens Spiegel + rim, laeuft weich ins Gelaende aus.
static func _basin(x: float, z: float, h: float, b: Vector4, rim: float) -> float:
	var d := _basin_distance(x, z, b)
	if d > 2.0:
		return h
	# Schuessel steigt stetig bis an Ufer/Kraterwall, dahinter weich ins Gelaende (keine Stufe am Ufer).
	var bowl := b.w - BASIN_DEPTH + (BASIN_DEPTH + rim) * d * d
	var wall := maxf(h, b.w + rim * (1.0 - smoothstep(1.0, 1.6, d) * 0.5))
	return lerpf(minf(bowl, wall), h, smoothstep(1.6, 2.0, d))


## Abstand zum Kessel in Radien, Ufer verrauscht (Buchten statt Kreis).
static func _basin_distance(x: float, z: float, b: Vector4) -> float:
	return Vector2(x - b.x, z - b.y).length() / (b.z * (1.0 + _fbm(x, z, 110.0, 89) * BASIN_WAVE))


## Kerbe des Wasserfalls im Massiv-Rand (Kante -> Fuss), unten ein Becken.
static func _notch(x: float, z: float, h: float, lip: Vector3, foot: Vector3) -> float:
	var p := Vector2(x, z)
	var a := Vector2(lip.x, lip.z)
	var b := Vector2(foot.x, foot.z)
	var q := Geometry2D.get_closest_point_to_segment(p, a, b)
	var t := a.distance_to(q) / a.distance_to(b)
	var d := p.distance_to(q) / NOTCH.x
	if d < 1.5:
		h = minf(h, lerpf(lip.y, foot.y, t) - NOTCH.y * (1.0 - d * d / 2.25))
	var pool := p.distance_to(b) / FALL_POOL
	if pool < 1.6:
		h = minf(h, lerpf(foot.y - 3.0, h, smoothstep(0.6, 1.6, pool)))
	return h


## Nasses Ufer (0..1, fuers Faerben): Fluesse, Seen, Sumpf.
static func wet(x: float, z: float) -> float:
	var w := _sector(x, z, SWAMP) * 0.7 * float(coast_distance(x, z) > 0.0)
	for i in UPPER.size():
		for s in [UPPER[i], LOWER[i]]:
			w = maxf(w, 1.0 - smoothstep(0.5, 1.2, Highland._stream_at(x, z, s).x / Highland._half(x, z)))
	for b in BASINS:
		w = maxf(w, 1.0 - smoothstep(1.0, 1.35, _basin_distance(x, z, b)))
	return maxf(w, Highland.wet(x, z))


## Wueste 0..1: Glutduenen-Sektor, am Wasser gruen.
static func desert_mask(x: float, z: float) -> float:
	var m := _sector(x, z, DUNES) * smoothstep(BEACH, BEACH * 4.0, coast_distance(x, z))
	if m <= 0.0:
		return 0.0
	var water := Highland._stream_at(x, z, LOWER[0]).x
	return m * smoothstep(OASIS.x, OASIS.y, water)


## Freier Waldboden im Tiefland (Mammutwald): Land, trocken, nicht am Massiv, nicht im Kessel.
static func open_ground(x: float, z: float) -> bool:
	if coast_distance(x, z) < BEACH * 2.0 or wet(x, z) > 0.05 or desert_mask(x, z) > 0.05:
		return false
	return Highland.height(x, z) < lowland(x, z) - 2.0


static func _fbm(x: float, z: float, scale: float, seed_value: int) -> float:
	return Peninsula._fbm(x, z, scale, seed_value)
