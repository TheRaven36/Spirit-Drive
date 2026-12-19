class_name Highland
extends Node3D
## Das Hochland hinter der Steilwand: eine weite, huegelige Hochebene (Teil der Peninsula-Hoehenkarte ab
## Peninsula.RAMP), vom Festland aus ueber Felsband und Simse erreichbar. Biome:
##   Quellwiesen am Felsrand, Mammutwald im Westen (MammothGrove), Glutduenen im Osten (Duenen, Sand im
##   B-Kanal), der Hochsee in der Mitte, im Suedosten der spitze Schneegipfel (Schnee nur oben: terrain-
##   Shader snow_peak), ringsum das Grenzgebirge (Kartenrand).
## Wasser: der Schmelzbach laeuft vom Fuss des Gipfels in den Hochsee, der Quellfluss vom See an die Kante
##   und durch die Klamm des Quellfalls (Mountain.GORGES) hinab zum Fluss des Festlands.
## Nur Formen (statisch: height, desert_mask, wet; zum Backen) und das Wasser als Optik (dieser Knoten).

## Grundhoehe knapp unter dem Felsrand (der Fels deckt sie dort ab, dahinter sinkt er darunter).
const BASE := Mountain.TOP_Y - 3.0
## Huegel: setzen hinter dem Felsrand ein (z von/bis); Hoehe, Strukturgroesse (m); Anstieg nach Sueden (m je m).
const HILLS_FROM := Vector2(950.0, 1150.0)
const HILLS := Vector2(24.0, 260.0)
const RISE := 0.015
## Grenzgebirge: Breite am Kartenrand (m), Anstieg (m je m), verrauschter Fuss (Versatz m, Strukturgroesse m),
## Gipfelhoehe (Mitte, Ausschlag, Strukturgroesse m: Massive und Saettel statt Zaun), Grate (Hoehe m,
## Strukturgroesse m); im Norden schliesst es an das Grenzgebirge der Seitenarme an (Mountain.BORDER*,
## ueberblendet bis z).
const BORDER_WIDTH := 220.0
const BORDER_SLOPE := 1.7
const BORDER_FOOT := Vector2(90.0, 240.0)
const BORDER_PEAK := Vector3(620.0, 110.0, 260.0)
const BORDER_CRESTS := Vector2(40.0, 70.0)
const BORDER_NORTH := Vector2(860.0, 1150.0)
## Schneegipfel: Spitze (x, Hoehe, z), Radius am Fuss, Profil (Exponent > 1: steiles Horn oben, flacher Fuss),
## Grate (Anzahl, Ausschlag), Felszacken (m); Schneegrenze (m).
const SPIRE := Vector3(560, 880, 2470)
const SPIRE_FOOT := 400.0
const SPIRE_SHAPE := 2.2
const SPIRE_RIDGES := Vector2(5.0, 0.22)
const SPIRE_CRAGS := 14.0
const SNOW_LINE := 520.0
## Wueste: Mitte x/z, Radius (Rand verrauscht); Duenen (Hoehe, Wellenlaenge m); am Wasser bleibt es gruen
## (Sand ab / voll ab Abstand zum Ufer, m).
const DESERT := Vector3(480, 1330, 380)
const DUNES := Vector2(10.0, 75.0)
const OASIS := Vector2(30.0, 110.0)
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
	h += _dunes(x, z) * desert_mask(x, z)
	h = maxf(maxf(h, _border(x, z)), _spire(x, z))
	for s in STREAMS:
		h = _carve(x, z, h, s)
	return _lake(x, z, h)


## Grenzgebirge an Seiten und Suedrand (Hoehe; im Inneren BASE).
static func _border(x: float, z: float) -> float:
	var north := smoothstep(BORDER_NORTH.x, BORDER_NORTH.y, z)
	var start := lerpf(Mountain.BORDER_SIDE, Peninsula.MAP.end.x - BORDER_WIDTH, north)
	var over := maxf(absf(x) - start, z - Peninsula.MAP.end.y + BORDER_WIDTH) + _fbm(x, z, BORDER_FOOT.y, 62) * BORDER_FOOT.x * 2.0
	if over <= 0.0:
		return BASE
	var peak := lerpf(Mountain.BORDER.y, BORDER_PEAK.x, north) + _fbm(x, z, BORDER_PEAK.z, 63) * BORDER_PEAK.y * 2.0
	var crests := (0.5 - absf(_fbm(x, z, BORDER_CRESTS.y, 73))) * BORDER_CRESTS.x * smoothstep(0.0, 120.0, over)
	return BASE + minf(over * BORDER_SLOPE, peak - BASE) + crests


## Schneegipfel: spitzer Kegel mit Graten und Zacken (ausserhalb -INF).
static func _spire(x: float, z: float) -> float:
	var q := Vector2(x - SPIRE.x, z - SPIRE.z)
	var ridges := 1.0 + SPIRE_RIDGES.y * sin(q.angle() * SPIRE_RIDGES.x + _fbm(x, z, 60.0, 64) * 3.0)
	var t := q.length() / (SPIRE_FOOT * ridges)
	if t >= 1.0:
		return -INF
	var rise := pow(1.0 - t, SPIRE_SHAPE)
	return BASE + (SPIRE.y - BASE) * rise - absf(_fbm(x, z, 30.0, 65)) * SPIRE_CRAGS * rise


## Freier Waldboden: kein Wasser, keine Wueste, nicht am Grenzgebirge oder Gipfel (Mammutwald).
static func open_ground(x: float, z: float) -> bool:
	return wet(x, z) < 0.05 and desert_mask(x, z) < 0.05 and _border(x, z) < BASE + 4.0 and _spire(x, z) < BASE


## Wueste 0..1 (Mitte = 1): Duenen im Gelaende, Sand im terrain-Shader; am Wasser gruen (Oase).
static func desert_mask(x: float, z: float) -> float:
	var d := Vector2(x - DESERT.x, z - DESERT.y).length() + _fbm(x, z, 200.0, 66) * 220.0
	var m := 1.0 - smoothstep(DESERT.z * 0.35, DESERT.z, d)
	if m <= 0.0:
		return 0.0
	var water := Vector2(x - LAKE.x, z - LAKE.y).length() - LAKE.z
	for s in STREAMS:
		water = minf(water, _stream_at(x, z, s).x)
	return m * smoothstep(OASIS.x, OASIS.y, water)


## Duenen: lange, schraeg liegende Kaemme, verbogen und unterbrochen vom Rauschen.
static func _dunes(x: float, z: float) -> float:
	var u := (x * 0.8 + z * 0.6) / DUNES.y + _fbm(x, z, 220.0, 67) * 1.5
	return pow(sin(u * PI), 2.0) * DUNES.x + _fbm(x, z, 60.0, 68) * 2.0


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
