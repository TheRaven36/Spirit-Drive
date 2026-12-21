class_name Highland
extends Node3D
## Das Massiv in der Mitte der Insel: ein huegeliges Hochplateau hinter der Steilwand (Teil der Peninsula-
## Hoehenkarte ab Peninsula.RAMP), vom Festland aus ueber Felsband und Simse erreichbar; in der Mitte der
## spitze Schneegipfel (Schnee nur oben: terrain-Shader snow_peak). Ringsum faellt der Massiv-Rand steil
## und zerklueftet ins Tiefland der Insel (Island) ab.
## Wasser: der Schmelzbach laeuft vom Fuss des Gipfels in den Hochsee, der Quellfluss vom See an die Kante
##   und durch die Klamm des Quellfalls (Mountain.GORGES) hinab zum Fluss des Festlands.
## Nur Formen (statisch: height, wet; zum Backen) und das Wasser als Optik (dieser Knoten).

## Grundhoehe knapp unter dem Felsrand (der Fels deckt sie dort ab, dahinter sinkt er darunter).
const BASE := Mountain.TOP_Y - 3.0
## Huegel: setzen hinter dem Felsrand ein (z von/bis); Hoehe, Strukturgroesse (m); Anstieg nach Sueden (m je m).
const HILLS_FROM := Vector2(950.0, 1150.0)
const HILLS := Vector2(24.0, 260.0)
const RISE := 0.015
## Plateau: abgerundetes Rechteck (Mitte x/z, halbe Ausdehnung, Rundung m), Rand verrauscht (Buchten und
## Sporne: Versatz m, Strukturgroesse m; dazu feiner Versatz); dahinter faellt der Massiv-Rand ab (m je m)
## mit Graten (Hoehe m, Strukturgroesse m).
const PLATEAU_CENTER := Vector2(0, 1875)
const PLATEAU_HALF := Vector2(880, 1075)
const PLATEAU_ROUND := 650.0
const EDGE_BAYS := Vector2(170.0, 520.0)
const EDGE_WAVE := Vector2(60.0, 180.0)
const EDGE_SLOPE := 1.5
const EDGE_CRESTS := Vector2(40.0, 110.0)
## Schneegipfel: Spitze (x, Hoehe, z), Radius am Fuss, Profil (Exponent > 1: steiles Horn oben, flacher Fuss),
## Grate (Anzahl, Ausschlag), Felszacken (m); Schneegrenze (m).
const SPIRE := Vector3(0, 960, 2150)
const SPIRE_FOOT := 520.0
const SPIRE_SHAPE := 2.2
const SPIRE_RIDGES := Vector2(5.0, 0.22)
const SPIRE_CRAGS := 14.0
const SNOW_LINE := 600.0
## Wasserlaeufe: Mittellinie (x, Wasserspiegel, z) von der Quelle abwaerts – Schmelzbach (Gipfel -> See),
## Quellfluss (See -> Kante; endet am Anfang des Quellfalls, Mountain.FALLS[0]).
const STREAMS: Array[PackedVector3Array] = [
	[Vector3(430, 312, 2120), Vector3(330, 309, 1930), Vector3(220, 306, 1760), Vector3(120, 300.3, 1560)],
	[Vector3(130, 299.7, 1330), Vector3(200, 296, 1150), Vector3(285, 290, 1000), Vector3(345, 284, 905),
			Vector3(360, 281, 860)],
]
## Bachbett: halbe Breite (m, schwankt um STREAM_VAR), Sohle unter dem Spiegel, Boeschung (m bei d = 1),
## mittlere Steigung der Talflanken (begehbar, auch wo der Bach tief im Gelaende liegt);
## Maeander (Ausschlag m, Strukturgroesse m) erst hinter dem Felsrand (gerade in die Klamm).
const STREAM_HALF := 14.0
const STREAM_VAR := 0.5
const STREAM_BED := 2.0
const STREAM_BANK := 2.5
const STREAM_WALL := 0.45
const MEANDER := Vector2(40.0, 170.0)
const STREAM_FLOW := 2.5
## Hochsee: Mitte x/z, Radius (Ufer verrauscht um LAKE_WAVE), Spiegel; Tiefe und Uferhoehe (m).
const LAKE := Vector4(60, 1440, 125, 300.0)
const LAKE_WAVE := 0.35
const LAKE_DEPTH := 5.0
const LAKE_RIM := 1.5
const WATER_COLOR := Color(0.08, 0.17, 0.2, 0.7)


func _ready() -> void:
	for i in STREAMS.size():
		var rows := _stream_rows(STREAMS[i])
		var water := Peninsula._water("Stream%d" % i, Peninsula._strip(rows),
				Vector2(STREAM_HALF * 2.0, Peninsula._length(rows)), Vector2(0, STREAM_FLOW))
		var mat := water.material_override as ShaderMaterial
		mat.set_shader_parameter("water_color", Peninsula.RIVER_COLOR)
		mat.set_shader_parameter("soft_sides", 1.0)
		add_child(water)
	var size := Vector2.ONE * LAKE.z * 2.4
	var lake := Peninsula._water("Lake", Peninsula._plane(size), size, Vector2.ZERO)
	lake.position = Vector3(LAKE.x, LAKE.w, LAKE.y)
	(lake.material_override as ShaderMaterial).set_shader_parameter("water_color", WATER_COLOR)
	add_child(lake)


# --- Formen -------------------------------------------------------------------------
## Hoehe des Hochlands an x/z (zum Backen).
static func height(x: float, z: float) -> float:
	var hills := (_fbm(x, z, HILLS.y, 60) + 0.5) * HILLS.x + (_fbm(x, z, 70.0, 61) + 0.5) * 4.0
	var h := BASE + (hills + maxf(z - HILLS_FROM.x, 0.0) * RISE) * smoothstep(HILLS_FROM.x, HILLS_FROM.y, z)
	h = maxf(h - _edge_drop(x, z), _spire(x, z))
	for s in STREAMS:
		h = _carve(x, z, h, s)
	return _lake(x, z, h)


## Abfall hinter dem Plateau-Rand (m, 0 auf dem Plateau): steil, mit Graten.
static func _edge_drop(x: float, z: float) -> float:
	var out := outside_plateau(x, z)
	if out <= 0.0:
		return 0.0
	var crests := (0.5 - absf(_fbm(x, z, EDGE_CRESTS.y, 73))) * EDGE_CRESTS.x * smoothstep(0.0, 80.0, out)
	return out * EDGE_SLOPE - crests


## Abstand hinter dem Plateau-Rand (m, < 0 auf dem Plateau). Nur die Ecken im Sueden (zum Meer hin) sind
## gerundet; im Norden bleibt das Plateau eckig, dort traegt es den Felsrand der Steilwand.
static func outside_plateau(x: float, z: float) -> float:
	var q := (Vector2(x, z) - PLATEAU_CENTER).abs() - PLATEAU_HALF + Vector2.ONE * PLATEAU_ROUND
	var d := q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - PLATEAU_ROUND
	if z < PLATEAU_CENTER.y:
		d = maxf(absf(x - PLATEAU_CENTER.x) - PLATEAU_HALF.x, PLATEAU_CENTER.y - PLATEAU_HALF.y - z)
	# Am Suedrand (unter dem Felsrand, Klamm des Quellfalls) bleibt die Kante ruhig.
	var k := smoothstep(HILLS_FROM.x, HILLS_FROM.y + 150.0, z)
	return d + (_fbm(x, z, EDGE_BAYS.y, 63) * EDGE_BAYS.x + _fbm(x, z, EDGE_WAVE.y, 62) * EDGE_WAVE.x) * k


## Schneegipfel: spitzer Kegel mit Graten und Zacken (ausserhalb -INF).
static func _spire(x: float, z: float) -> float:
	var q := Vector2(x - SPIRE.x, z - SPIRE.z)
	var ridges := 1.0 + SPIRE_RIDGES.y * sin(q.angle() * SPIRE_RIDGES.x + _fbm(x, z, 200.0, 64) * 2.0)
	var t := q.length() / (SPIRE_FOOT * ridges)
	if t >= 1.0:
		return -INF
	var rise := pow(1.0 - t, SPIRE_SHAPE)
	# Narben: dort wurden die schwebenden Felsen aus der Flanke gerissen
	return BASE + (SPIRE.y - BASE) * rise - absf(_fbm(x, z, 30.0, 65)) * SPIRE_CRAGS * rise - SkyIsland.scar_depth(x, z)


## Nasses Ufer an Baechen und See (0..1, fuers Faerben).
static func wet(x: float, z: float) -> float:
	var w := 1.0 - smoothstep(0.85, 1.25, _lake_distance(x, z))
	for s in STREAMS:
		var a := _stream_at(x, z, s)
		w = maxf(w, 1.0 - smoothstep(0.5, 1.2, a.x / _half(x, z)))
	return w


## Bachbett: Mulde unter dem Spiegel, Boeschung laeuft weich ins Gelaende aus (keine Kante).
static func _carve(x: float, z: float, h: float, stream: PackedVector3Array) -> float:
	var a := _stream_at(x, z, stream)
	var half := _half(x, z)
	var d := a.x / half
	var reach := 1.4 + maxf(2.1, (h - a.y) / (half * STREAM_WALL))
	if d > reach:
		return h
	var bed := a.y - STREAM_BED + STREAM_BANK * d * d
	return minf(h, lerpf(bed, h, smoothstep(1.4, reach, d)))


## Hochsee: runde Mulde mit verrauschtem Ufer, Boeschung laeuft weich aus.
static func _lake(x: float, z: float, h: float) -> float:
	var d := _lake_distance(x, z)
	if d > 2.2:
		return h
	var bowl := LAKE.w - LAKE_DEPTH + (LAKE_DEPTH + LAKE_RIM) * d * d
	return minf(h, lerpf(bowl, h, smoothstep(1.0, 2.2, d)))


static func _lake_distance(x: float, z: float) -> float:
	return Vector2(x - LAKE.x, z - LAKE.y).length() / (LAKE.z * (1.0 + _fbm(x, z, 90.0, 69) * LAKE_WAVE))


## Abstand zur (maeandernden) Mittellinie und Wasserspiegel am naechsten Punkt: (Abstand m, Spiegel m).
static func _stream_at(x: float, z: float, stream: PackedVector3Array) -> Vector2:
	var p := Vector2(x, z) + _meander(x, z)
	var best := Vector2(INF, 0.0)
	for i in stream.size() - 1:
		var a := Vector2(stream[i].x, stream[i].z)
		var b := Vector2(stream[i + 1].x, stream[i + 1].z)
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		if p.distance_to(q) < best.x:
			best = Vector2(p.distance_to(q), lerpf(stream[i].y, stream[i + 1].y, a.distance_to(q) / a.distance_to(b)))
	return best


## Verschiebung der Abfrage (Maeander), am Felsrand null: der Bach laeuft gerade in die Klamm.
static func _meander(x: float, z: float) -> Vector2:
	var k := MEANDER.x * smoothstep(HILLS_FROM.x, HILLS_FROM.y, z)
	return Vector2(_fbm(x, z, MEANDER.y, 70), _fbm(x, z, MEANDER.y, 71)) * k


static func _half(x: float, z: float) -> float:
	return STREAM_HALF * (1.0 + _fbm(x, z, 90.0, 72) * STREAM_VAR)


static func _fbm(x: float, z: float, scale: float, seed_value: int) -> float:
	return Peninsula._fbm(x, z, scale, seed_value)


# --- Wasser -------------------------------------------------------------------------
## Querschnitte eines Bachs alle 6 m; die Mitte folgt dem Maeander (Fixpunkt: c - meander(c)).
static func _stream_rows(stream: PackedVector3Array) -> Array[PackedVector3Array]:
	var centers: Array[Vector3] = []
	for i in stream.size() - 1:
		var n := maxi(ceili(Vector2(stream[i + 1].x - stream[i].x, stream[i + 1].z - stream[i].z).length() / 6.0), 1)
		for k in range(0 if i == 0 else 1, n + 1):
			var c := stream[i].lerp(stream[i + 1], float(k) / n)
			var p := Vector2(c.x, c.z)
			for it in 3:
				p = Vector2(c.x, c.z) - _meander(p.x, p.y)
			centers.append(Vector3(p.x, c.y, p.y))
	var rows: Array[PackedVector3Array] = []
	for i in centers.size():
		var dir := centers[mini(i + 1, centers.size() - 1)] - centers[maxi(i - 1, 0)]
		var side := Vector3(dir.x, 0, dir.z).normalized().cross(Vector3.UP) * _half(centers[i].x, centers[i].z) * 0.8
		rows.append(PackedVector3Array([centers[i] - side, centers[i] + side]))
	return rows
