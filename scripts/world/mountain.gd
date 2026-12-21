class_name Mountain
extends Node3D
## Die Steilwand des Hochlands um das Festland (U: Westen, Sueden, Osten): eine senkrecht
## zerklueftete Felswand (Rinnen, Pfeiler, Beulen; leicht zurueckgelehnt), oben ein flacher Felsrand
## (TOP_Y), an den Seitenarmen das Grenzgebirge; Aussenseiten und Nordenden der Arme fallen zum Tiefland
## der Insel ab (ARM_*). Hinter dem
## Felsrand (RIM_Z) sinkt der Fels unter das Hochland der Peninsula-Hoehenkarte (Highland): die Grenze
## Fels -> Wiese verlaeuft verrauscht, die Hoehenkarte steigt verdeckt im Fels vom Festland herauf. In der Wand liegt eine riesige Nische, in der die Kathedrale mit Chor und Vierung steht;
## ueber dem Nischenmund ragt eine Felsstirn vor, an der Zapfen ueber dem eingestuerzten Schiff haengen
## (Grapple-Punkte). Die Stirn haengt an der ganzen Wand (kein frei ragender Ueberhang).
## Aufstieg zu Fuss: das Felsband lehnt als Rampe an der Wand, steigt vom Felsband-Lager im Westen
## gleichmaessig an und geht oben in Stirn und Hochland ueber (dort laufen Rudel); an den Seitenwaenden
## fuehren Simse (SHELVES) als Haken-Route hinauf. Auf dem Hochland nisten die Grathabichte (NEST). Zwei
## Seitenfenster fuehren aus der Nische durch die Wand ins Freie (weit genug zum Durchschwingen). Zwei
## Klammen (GORGES) fuehren Wasserfaelle vom Hochland herab (Quellfall: Ende des Quellflusses).
## Form = Dichtefeld density() (negativ = Fels, Einheit ~ m): Wand = Hochland-Ebene geschnitten mit der
## Wandlinie (FACE: Abstand + Neigung), Felsband als Rampe davor, Nische ausgeschnitten, Stirn und Zapfen
## als Koerper, 3D-Rauschen an Waenden, Tunnel ausgeschnitten. tools/build_mountain.gd backt daraus offline
## ein facettiertes Mesh (Surface Nets, MESH_PATH); zur Laufzeit nur Laden + Trimesh-Kollision. solid() und
## floor_at() pruefen Punkte bzw. finden den begehbaren Boden (Spots, Spawns, Tests) mit derselben Form.

const MESH_PATH := "res://assets/world/mountain_mesh.res"
## Wandlinie am Fuss (x, z) als U um das Festland: von der Nordkueste im Westen nach Sueden, ueber das
## ganze Festland nach Osten, dann wieder nach Norden bis ans Meer; rechts davon (aussen) liegt das
## Hochland. Im Osten weicht sie zurueck, damit der Fluss am Wandfuss entspringt. Grosse Buchten und
## Sporne entlang der Linie (m, Strukturgroesse m).
const FACE: PackedVector2Array = [
	Vector2(-860, 385), Vector2(-745, 395), Vector2(-700, 450), Vector2(-685, 520), Vector2(-660, 575),
	Vector2(-620, 600), Vector2(-400, 625), Vector2(-200, 615), Vector2(0, 610), Vector2(170, 625),
	Vector2(260, 685), Vector2(360, 710), Vector2(480, 696), Vector2(650, 690), Vector2(705, 640),
	Vector2(720, 560), Vector2(735, 475), Vector2(765, 420), Vector2(860, 400),
]
const FACE_WAVE := Vector2(16.0, 140.0)
## Wand: Fusshoehe (m), Neigung zurueck (m je m Hoehe) -> die Wand wirkt standfest.
const FOOT_Y := 44.0
const LEAN := 0.12
## Felsrand: Hoehe, Wellen (m, Strukturgroesse m); Grenzgebirge an beiden Seitenarmen (Anstieg m je m,
## mittlere Gipfelhoehe; Beginn |x|) mit unregelmaessigem Fuss (m) und Gipfeln (Ausschlag m, Strukturgroesse m).
## Steile Hochland-Flaechen (Grenzgebirge) bekommen Felsrauschen (Neigung: ohne bis x, voll ab y).
const TOP_Y := 300.0
const TOP_WAVE := Vector2(3.0, 60.0)
const BORDER := Vector2(2.5, 480.0)
const BORDER_SIDE := 765.0
const BORDER_WAVE := 40.0
const BORDER_PEAKS := Vector2(70.0, 80.0)
const TOP_STEEP := Vector2(0.6, 1.6)
## Hinter dem Felsrand (z, verrauscht um RIM_WAVE m) sinkt der Fels um RIM_SINK unter das Hochland;
## das Grenzgebirge der Seitenarme laeuft dort aus (die Hoehenkarte uebernimmt).
const RIM_Z := Vector2(890.0, 950.0)
const RIM_WAVE := 60.0
const RIM_SINK := 30.0
## Aussenseite der Seitenarme (ab |x|) und ihr Nordende (bis z) fallen zum Tiefland der Insel ab (m je m),
## Rand verrauscht (m).
const ARM_OUTER := 840.0
const ARM_NORTH := 430.0
const ARM_DROP := 1.6
const ARM_WAVE := 50.0
## Felsband: Rampe vor der Wand – Fuss (x, Hoehe), Steigung (m je m), Breite vor der Wandlinie, Ende (x);
## oben flach in Hoehe des Hochlands, dort mit der Stirn verwachsen.
const LEDGE_FOOT := Vector2(-640, 66)
const LEDGE_SLOPE := 0.54
const LEDGE_OUT := 20.0
const LEDGE_END := -105.0
## Anteil des Wand-Rauschens an der Bandkante: Rinnen kerben die Kante, der Weg bleibt breit genug.
const LEDGE_ROCK := 0.5
## Nische fuer die Kathedrale (abgerundeter Quader): Mitte, halbe Ausdehnung, Rundung (m); Anteil des
## Wand-Rauschens an ihren Waenden.
const NICHE_CENTER := Vector3(0, 114.5, 677.5)
const NICHE_HALF := Vector3(110, 134.5, 117.5)
const NICHE_ROUND := 60.0
const NICHE_ROCK := 0.5
## Koerper: Ketten aus (x, y, z, Radius), senkrecht gestaucht um den zweiten Wert, Anteil des Rauschens.
## Felsstirn ueber dem Nischenmund (von Wand zu Wand, haengt in die Nische hinein).
const BODIES := [
	[[Vector4(-175, 272, 614, 40), Vector4(-70, 270, 588, 46), Vector4(70, 270, 588, 46),
			Vector4(175, 272, 614, 40)], 0.6, 1.0],
]
## Zapfen an der Stirn ueber dem eingestuerzten Schiff (einer haengt in den offenen Abschnitt); wenig
## Rauschen, sonst zerfressen die Spitzen.
const CLAWS := [
	[[Vector4(-48, 250, 585, 15), Vector4(-52, 215, 592, 9), Vector4(-55, 192, 596, 3)], 1.0, 0.25],
	[[Vector4(-6, 250, 575, 18), Vector4(-3, 205, 582, 11), Vector4(0, 158, 590, 3)], 1.0, 0.25],
	[[Vector4(30, 250, 585, 16), Vector4(33, 214, 592, 9), Vector4(36, 194, 598, 3)], 1.0, 0.25],
	[[Vector4(60, 252, 600, 14), Vector4(63, 226, 606, 8), Vector4(66, 204, 612, 3)], 1.0, 0.25],
]
## Uebergang Koerper <-> Wand (m): verwachsen statt angeklebt.
const BODY_BLEND := 24.0
## Felswand: senkrechte Rinnen und Pfeiler (Rauschen senkrecht gestreckt, Nullstellen = scharfe Rinnen;
## Ausschlag m, Strukturgroesse quer m, senkrecht m) und Beulen (m, m); nur nahe der Oberflaeche
## ausgewertet. Hochland und Felsband-Oberseite bleiben glatt (begehbar).
const FLUTES := Vector3(28.0, 30.0, 110.0)
const LUMPS := Vector2(8.0, 20.0)
const ROCK_REACH := 26.0
## Simse an den Seitenwaenden (x, Oberkante, z, Tiefe): flache Baender entlang der Wand (halbe Laenge in z),
## je Seite eine Haken-Route vom Wandfuss bis unter die Hochland-Kante (Abstand < Grapple-Reichweite), oben
## Kristalladern. Waagerecht, damit sie sich von den senkrechten Rinnen abheben. Unterseite kegelig in die
## Wand (m je m nach unten), Anteil des Wand-Rauschens am Rand.
const SHELVES: Array[Vector4] = [
	Vector4(-665, 80, 565, 12), Vector4(-682, 125, 538, 12), Vector4(-698, 170, 511, 12),
	Vector4(-712, 215, 484, 12), Vector4(-716, 260, 457, 12),
	Vector4(704, 80, 625, 12), Vector4(715, 125, 598, 12), Vector4(726, 170, 571, 12),
	Vector4(736, 215, 544, 12), Vector4(749, 260, 517, 12),
]
const SHELF_HALF := 22.0
const SHELF_TAPER := 0.6
const SHELF_ROCK := 0.15
## Tunnel (Seitenfenster aus der Nische ins Freie): Ketten aus (x, y, z, Radius); Wand-Rauschen (m),
## weicher Rand (m).
const TUNNELS := [
	[Vector4(-90, 150, 690, 20), Vector4(-170, 152, 660, 21), Vector4(-250, 150, 588, 20)],
	[Vector4(90, 140, 700, 20), Vector4(165, 142, 690, 21), Vector4(222, 140, 598, 20)],
]
## Klammen fuer die Wasserfaelle (ausgeschnitten wie Tunnel, oben offen): Rinne durch den Felsrand bis
## zur Kante, dann senkrecht die Wand hinab – Quellfall (Quellfluss des Hochlands) ueber der Flussquelle,
## Ostfall (Quelle im Grenzgebirge) ins Becken am Ostwand-Fuss.
const GORGES := [
	[Vector4(300, 292, 975, 12), Vector4(348, 290, 890, 12), Vector4(360, 290, 752, 14), Vector4(360, 50, 714, 16)],
	[Vector4(830, 292, 465, 12), Vector4(778, 290, 465, 14), Vector4(745, 46, 465, 15)],
]
## Wasserlauf je Klamm (Welt): Rinne -> Kante -> Fuss (Peninsula baut daraus das Wasserband).
const FALLS: Array[PackedVector3Array] = [
	[Vector3(360, 281, 860), Vector3(360, 280, 756), Vector3(360, 40.5, 712)],
	[Vector3(800, 282, 465), Vector3(780, 281, 465), Vector3(744, 41.6, 465)],
]
const TUNNEL_NOISE := 5.0
const TUNNEL_BLEND := 6.0
## Boden finden: Probe unter/ueber der Oberflaeche (m); Schritt und hoechstens so viele Schritte vom
## Gelaende aufwaerts (Beulen am Wandfuss).
const FLOOR_PROBE := 1.0
const FLOOR_STEP := 2.0
const FLOOR_SCAN := 10
## Horst der Grathabichte auf dem Hochland (x, z), Radius, Zweige, Zweig-Dicke, Laenge (m).
const NEST := Vector2(-260, 693)
const NEST_RADIUS := 7.0
const NEST_STICKS := 30
const NEST_STICK := Vector2(0.5, 6.0)
const NEST_COLOR := Color(0.42, 0.33, 0.24, 0.0)
## Gitter des Backens (Welt-Ecke, Groesse, Zellgroesse m): unten unter dem Gelaende, oben ueber dem
## Grenzgebirge; seitlich ueber den Kartenrand hinaus, im Sueden bis hinter den abgesunkenen Felsrand.
const BAKE_ORIGIN := Vector3(-1160, -40, 180)
const BAKE_SIZE := Vector3(2320, 660, 800)
const BAKE_STEP := 5.0
const COLOR_ROCK := Color(0.82, 0.8, 0.77)
const BASE_COLOR := Color(0.44, 0.42, 0.4)
## Moos auf flachen Felsflaechen (Anteil): der Felsrand wirkt bewachsen wie das Hochland dahinter.
const MOSS := 1.0
## Punkt an der Stirn ueber dem Nischenmund (Welt) fuer Sichtlinien.
const SUMMIT := Vector3(0, 280, 560)

static var _noise: FastNoiseLite
## Stirn + Zapfen und Huellquader je Koerper bzw. Ausschnitt (Tunnel + Klammen; einmal berechnet).
static var _bodies: Array = []
static var _body_boxes: Array[AABB] = []
static var _cuts: Array = []
static var _tunnel_boxes: Array[AABB] = []


func _ready() -> void:
	var mesh := load(MESH_PATH) as ArrayMesh
	var mi := MeshInstance3D.new()
	mi.name = "Rock"
	mi.mesh = mesh
	mi.material_override = BoxCluster.stone_material(BASE_COLOR)
	mi.material_override.set_shader_parameter("moss_amount", MOSS)  # Felsrand geht in die Wiesen ueber
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = "RockBody"
	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	body.add_child(col)
	add_child(body)
	_build_nest()


## Horst: Ring aus kreuz und quer liegenden Zweigen auf dem Hochland (ein Body + MultiMesh).
func _build_nest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var c := Vector3(NEST.x, _top(NEST.x, NEST.y), NEST.y)
	var sticks: Array[Dictionary] = []
	for i in NEST_STICKS:
		var a := TAU * i / NEST_STICKS
		var p := c + Vector3(cos(a), 0, sin(a)) * NEST_RADIUS * rng.randf_range(0.8, 1.1)
		var dir := Vector3(-sin(a), 0, cos(a)).rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
		var lift := Vector3.UP * (0.4 + (i % 3) * NEST_STICK.x)
		sticks.append(BoxCluster.beam(p + lift - dir * NEST_STICK.y * 0.5, p + lift + dir * NEST_STICK.y * 0.5,
				NEST_STICK.x, NEST_COLOR))
	BoxCluster.add(self, "Nest", sticks, BASE_COLOR)


## Liegt p im Fels?
static func solid(p: Vector3) -> bool:
	return density(p) < 0.0


## Dichte an p (negativ = Fels, ~ Abstand zur Oberflaeche in m); ausserhalb des Back-Gitters Luft.
static func density(p: Vector3) -> float:
	if not AABB(BAKE_ORIGIN, BAKE_SIZE).has_point(p):
		return ROCK_REACH
	return _density(p, _column(p.x, p.z))


## Begehbarer Boden der Wand an x/z, wo sie das Gelaende (Hoehe ground) bedeckt: Hochland, sonst
## Felsband, sonst die naechste freie Stelle darueber (Beulen am Wandfuss, hoechstens FLOOR_SCAN Schritte).
static func floor_at(x: float, z: float, ground: float) -> float:
	var col := _column(x, z)
	if solid(Vector3(x, col.y - FLOOR_PROBE, z)):
		return col.y
	if col.z > ground and solid(Vector3(x, col.z - FLOOR_PROBE, z)):
		return col.z
	var y := ground
	for i in FLOOR_SCAN:
		if not solid(Vector3(x, y + FLOOR_PROBE, z)):
			break
		y += FLOOR_STEP
	return y


## Dichtefeld auf dem Back-Gitter (x am schnellsten, dann y, dann z); Hoehenfeld je Saeule einmal.
static func bake_values() -> PackedFloat32Array:
	var dims := bake_dims()
	var out := PackedFloat32Array()
	out.resize(dims.x * dims.y * dims.z)
	for k in dims.z:
		for i in dims.x:
			var x := BAKE_ORIGIN.x + i * BAKE_STEP
			var z := BAKE_ORIGIN.z + k * BAKE_STEP
			var col := _column(x, z)
			for j in dims.y:
				out[i + dims.x * (j + dims.y * k)] = _density(Vector3(x, BAKE_ORIGIN.y + j * BAKE_STEP, z), col)
	_drop_floaters(out, dims)
	return out


## Fels, der nicht mit dem Boden (unterste Gitterlage) verbunden ist, wird Luft: keine schwebenden
## Brocken aus dem Rauschen (Flutfuellung ueber die 6 Nachbarn).
static func _drop_floaters(values: PackedFloat32Array, dims: Vector3i) -> void:
	var stride := PackedInt32Array([1, -1, dims.x, -dims.x, dims.x * dims.y, -dims.x * dims.y])
	var seen := PackedByteArray()
	seen.resize(values.size())
	var queue := PackedInt32Array()
	for k in dims.z:
		for i in dims.x:
			var p := i + dims.x * dims.y * k
			if values[p] < 0.0:
				seen[p] = 1
				queue.append(p)
	var head := 0
	while head < queue.size():
		var p := queue[head]
		head += 1
		for s in stride:
			var q := p + s
			if q >= 0 and q < values.size() and seen[q] == 0 and values[q] < 0.0:
				seen[q] = 1
				queue.append(q)
	for p in values.size():
		if values[p] < 0.0 and seen[p] == 0:
			values[p] = 1.0


static func bake_dims() -> Vector3i:
	return Vector3i(BAKE_SIZE / BAKE_STEP) + Vector3i.ONE


## Facettiertes Mesh des Bergs (zum Backen).
static func bake_mesh() -> ArrayMesh:
	return OrganicMesh.surface_nets(bake_values(), bake_dims(), BAKE_ORIGIN, BAKE_STEP, COLOR_ROCK)


static func _density(p: Vector3, col: Vector4) -> float:
	if _bodies.is_empty():
		_init_boxes()
	var cap := p.y - col.y
	var face := LEAN * (p.y - FOOT_Y) - col.x  # > 0 vor der zurueckgelehnten Wand
	var outer := -LEDGE_OUT - col.x  # > 0 vor dem Felsband
	var hole := _niche(p)
	var near := minf(minf(absf(face), absf(outer)), absf(hole))
	if col.w > 0.0:
		near = minf(near, absf(cap))
	var rock := _rock(p) if near < ROCK_REACH or _near_body(p) else 0.0
	var d := maxf(cap + rock * col.w, face + rock)  # Hochland glatt, Grenzgebirge zerklueftet
	d = minf(d, maxf(p.y - col.z, outer + rock * LEDGE_ROCK))
	d = minf(d, _shelves(p, rock))
	d = maxf(d, -(hole + rock * NICHE_ROCK))
	d = _smin(d, _body_distance(p, rock), BODY_BLEND)
	for i in _cuts.size():
		if _tunnel_boxes[i].has_point(p):
			var tunnel := _chain(p, _cuts[i], 1.0) + _noise3(p / 14.0 + Vector3.ONE * 300.0) * TUNNEL_NOISE
			d = -_smin(-d, tunnel, TUNNEL_BLEND)
	return maxf(d, cap + rock * col.w)


## Simse: Baender entlang z, oben eben (begehbar), Rand und kegelige Unterseite mit etwas Wand-Rauschen.
static func _shelves(p: Vector3, rock: float) -> float:
	var d := ROCK_REACH
	for s in SHELVES:
		var r := Vector2(p.x - s.x, maxf(absf(p.z - s.z) - SHELF_HALF, 0.0)).length() - s.w
		if r < ROCK_REACH:
			d = minf(d, maxf(p.y - s.y, r + (s.y - p.y) * SHELF_TAPER + rock * SHELF_ROCK))
	return d


## Abstand zum naechsten Koerper (Stirn, Zapfen) mit seinem Anteil am Rauschen; weit weg = gross.
static func _body_distance(p: Vector3, rock: float) -> float:
	var d := ROCK_REACH * 4.0
	for i in _bodies.size():
		if _body_boxes[i].has_point(p):
			d = _smin(d, _chain(p, _bodies[i][0], _bodies[i][1]) + rock * _bodies[i][2], BODY_BLEND)
	return d


static func _near_body(p: Vector3) -> bool:
	for box in _body_boxes:
		if box.has_point(p):
			return true
	return false


## Nische: abgerundeter Quader (Abstand, negativ = innen).
static func _niche(p: Vector3) -> float:
	var q := (p - NICHE_CENTER).abs() - NICHE_HALF + Vector3.ONE * NICHE_ROUND
	return q.max(Vector3.ZERO).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0) - NICHE_ROUND


## Felsrand (leicht gewellt), an den Seiten das ansteigende Grenzgebirge mit Gipfeln; hinter RIM_Z
## abgesunken unter das Hochland der Hoehenkarte.
static func _top(x: float, z: float) -> float:
	var sunk := smoothstep(RIM_Z.x, RIM_Z.y, z + Peninsula._fbm(x, z, 120.0, 50) * RIM_WAVE)
	var over := absf(x) - BORDER_SIDE - Peninsula._fbm(x, z, 90.0, 47) * BORDER_WAVE
	var peak := BORDER.y + Peninsula._fbm(x, z, BORDER_PEAKS.y, 48) * BORDER_PEAKS.x * 2.0
	var rise := minf(maxf(over, 0.0) * BORDER.x, peak - TOP_Y) * (1.0 - sunk)
	var n := Peninsula._fbm(x, z, 110.0, 51) * ARM_WAVE  # verschiebt nur den Beginn des Abfalls
	var drop := maxf(absf(x) - ARM_OUTER + n, 0.0) + maxf(ARM_NORTH - z + n, 0.0)
	return TOP_Y + rise + Peninsula._fbm(x, z, TOP_WAVE.y, 45) * TOP_WAVE.x - RIM_SINK * sunk - drop * ARM_DROP


## Je Saeule: (Abstand zur Wandlinie, Hoehe des Hochlands, Hoehe des Felsbands bzw. -INF, Anteil des
## Felsrauschens auf dem Hochland: 0 = flach und begehbar, 1 = steiles Grenzgebirge).
static func _column(x: float, z: float) -> Vector4:
	var top := _top(x, z)
	var steep := Vector2(_top(x + 2.0, z) - top, _top(x, z + 2.0) - top).length() * 0.5
	return Vector4(_face_distance(x, z), top, _ledge_y(x), smoothstep(TOP_STEEP.x, TOP_STEEP.y, steep))


## Abstand zur Wandlinie am Fuss: > 0 im Hochland, < 0 davor; mit Buchten und Spornen.
static func _face_distance(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := INF
	var side := 1.0
	for i in FACE.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, FACE[i], FACE[i + 1])
		if p.distance_to(q) < best:
			best = p.distance_to(q)
			side = signf((FACE[i + 1] - FACE[i]).cross(p - FACE[i]))
	return best * side + Peninsula._fbm(x, z, FACE_WAVE.y, 46) * FACE_WAVE.x


## Oberseite des Felsbands an x (steigt nach Osten; unter dem Gelaende = noch nicht da).
static func _ledge_y(x: float) -> float:
	return LEDGE_FOOT.y + (x - LEDGE_FOOT.x) * LEDGE_SLOPE if x < LEDGE_END else -INF


## Felsstruktur: senkrechte Rinnen (geknickte Nullstellen des gestreckten Rauschens) + Beulen.
static func _rock(p: Vector3) -> float:
	var f := _noise3(Vector3(p.x / FLUTES.y, p.y / FLUTES.z, p.z / FLUTES.y))
	return (0.3 - absf(f)) * FLUTES.x + _noise3(p / LUMPS.y + Vector3.ONE * 77.0) * LUMPS.x


## Abstand zu einer Kette verbundener Kapseln (Radius laeuft mit), y um flatten gestaucht.
static func _chain(p: Vector3, chain: Array, flatten: float) -> float:
	var best := INF
	for i in chain.size() - 1:
		var a := Vector3(chain[i].x, chain[i].y, chain[i].z)
		var b := Vector3(chain[i + 1].x, chain[i + 1].y, chain[i + 1].z)
		var s := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		var v := p - a.lerp(b, s)
		v.y /= flatten
		best = minf(best, v.length() - lerpf(chain[i].w, chain[i + 1].w, s))
	return best


## Huellquader: ausserhalb hat eine Kette keinen Einfluss mehr (Radius + weicher Uebergang + Rauschen).
static func _init_boxes() -> void:
	_bodies = BODIES + CLAWS
	for b: Array in _bodies:
		_body_boxes.append(_chain_box(b[0], BODY_BLEND + ROCK_REACH))
	_cuts = TUNNELS + GORGES
	for t: Array in _cuts:
		_tunnel_boxes.append(_chain_box(t, TUNNEL_BLEND + TUNNEL_NOISE))


static func _chain_box(chain: Array, margin: float) -> AABB:
	var box := AABB(Vector3(chain[0].x, chain[0].y, chain[0].z), Vector3.ZERO)
	var r := 0.0
	for c in chain:
		box = box.expand(Vector3(c.x, c.y, c.z))
		r = maxf(r, c.w)
	return box.grow(r + margin)


## Weiches Minimum (Vereinigung mit Uebergang k).
static func _smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)


static func _noise3(p: Vector3) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 43
		_noise.frequency = 1.0
		_noise.fractal_octaves = 2
	return _noise.get_noise_3dv(p)
