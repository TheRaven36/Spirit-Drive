class_name Mountain
extends Node3D
## Der Berg um die Kathedrale: ein Hufeisen aus Westgrat, Nordmassiv (faellt im Norden ins Meer) und
## niedrigerem Ostgrat, nach Sueden zum Portal offen – die Kathedrale steht in seinem Kessel. Vom Massiv
## ragt ein massiver Ueberhang ueber Chor und Vierung, vom Westgrat gestuetzt; an seiner Vorderkante haengen
## Fels-Zapfen (Grapple-Punkte ueber dem Dach). Tunnel ziehen sich durch den Berg, weit genug zum
## Durchschwingen: Westgalerie (Bodenhoehe, Westflanke -> Kessel), Meerfenster (Kessel -> Nordwand ueber
## dem Meer), Hochgalerie (durch Ueberhang und Stuetzen, Westgrat -> Ostgrat), Ostdurchgang (Kessel ->
## Osthang ueber der Bucht).
## Form = Dichtefeld density() (negativ = Fels, Einheit ~ m): Grat als Hoehenfeld, Ueberhang/Stuetze/Zapfen
## als Koerper, 3D-Rauschen fuer Kluefte und Vorspruenge, Tunnel ausgeschnitten. tools/build_mountain.gd
## backt daraus offline ein facettiertes Mesh (Surface Nets, MESH_PATH); zur Laufzeit nur Laden +
## Trimesh-Kollision. solid() prueft Punkte (Spots, Tests) gegen dieselbe Form.

const MESH_PATH := "res://assets/world/mountain_mesh.res"
## Grat-Linie: (x, z, Kamm-Hoehe, halbe Breite auf Plateau-Hoehe) – Westgrat -> Gipfel -> Ostgrat.
const RIDGE: Array[Vector4] = [
	Vector4(-128, -140, 170, 20), Vector4(-158, -215, 255, 36), Vector4(-165, -300, 320, 48),
	Vector4(-138, -385, 385, 58), Vector4(-45, -490, 450, 80), Vector4(40, -482, 415, 70),
	Vector4(118, -392, 340, 54), Vector4(140, -300, 265, 42), Vector4(142, -215, 205, 30),
	Vector4(132, -160, 150, 22),
]
## Hang: Exponent (< 1 = scharfer Kamm, breiter Fuss), Abfall unterhalb des Plateaus (m je m) -> der Fuss
## faellt an Klippe und Meer steil ab statt weit auszulaufen.
const SLOPE_POW := 0.85
const FOOT_DROP := 4.0
## Grat-Rauschen: Gipfel und Scharten entlang des Kamms (m, Strukturgroesse m), Zacken am Kamm (m, m),
## Hang-Wellen (m, m).
const PEAKS := Vector2(46.0, 80.0)
const CRAGS := Vector2(34.0, 40.0)
const SWELL := Vector2(14.0, 110.0)
## Koerper ueber dem Hoehenfeld: Ketten aus (x, y, z, Radius), senkrecht gestaucht um den zweiten Wert.
## Ueberhang (Platte vom Massiv nach Sueden bis ueber das eingestuerzte Schiff), Stuetzen von West- und
## Ostgrat, Zapfen an der Vorderkante (einer haengt in den offenen Abschnitt des Schiffs).
const BODIES := [
	[[Vector4(-45, 310, -455, 80), Vector4(-28, 300, -372, 76), Vector4(-10, 290, -282, 66),
			Vector4(4, 282, -205, 52)], 0.5],
	[[Vector4(-160, 282, -320, 42), Vector4(-80, 296, -310, 48)], 0.7],
	[[Vector4(125, 255, -330, 38), Vector4(60, 288, -300, 44)], 0.7],
	[[Vector4(-40, 285, -190, 15), Vector4(-46, 238, -172, 9), Vector4(-52, 212, -162, 3)], 1.0],
	[[Vector4(-8, 282, -176, 18), Vector4(-4, 230, -160, 11), Vector4(0, 184, -150, 3)], 1.0],
	[[Vector4(24, 284, -186, 16), Vector4(28, 236, -172, 9), Vector4(32, 210, -164, 3)], 1.0],
	[[Vector4(48, 290, -210, 14), Vector4(56, 248, -200, 8), Vector4(62, 224, -194, 3)], 1.0],
]
## Uebergang Koerper <-> Grat (m): verwachsen statt angeklebt.
const BODY_BLEND := 24.0
## Felswand: senkrechte Rinnen und Pfeiler (Rauschen senkrecht gestreckt, Nullstellen = scharfe Rinnen;
## Ausschlag m, Strukturgroesse quer m, senkrecht m) und Beulen (m, m). Nur nahe der Oberflaeche ausgewertet.
const FLUTES := Vector3(28.0, 30.0, 110.0)
const LUMPS := Vector2(8.0, 20.0)
const ROCK_REACH := 26.0
## Tunnel: Ketten aus (x, y, z, Radius); Wand-Rauschen (m), weicher Rand (m).
const TUNNELS := [
	[Vector4(-215, 92, -196, 20), Vector4(-160, 95, -222, 21), Vector4(-112, 94, -258, 20), Vector4(-90, 92, -280, 19)],
	[Vector4(0, 104, -372, 21), Vector4(-12, 114, -460, 23), Vector4(-22, 124, -585, 22)],
	[Vector4(-205, 280, -322, 18), Vector4(-120, 288, -316, 20), Vector4(-30, 296, -330, 22),
			Vector4(60, 288, -304, 20), Vector4(165, 252, -340, 18)],
	[Vector4(40, 98, -368, 19), Vector4(110, 104, -398, 21), Vector4(200, 96, -420, 20)],
]
const TUNNEL_NOISE := 5.0
const TUNNEL_BLEND := 6.0
## Gitter des Backens (Welt-Ecke, Groesse, Zellgroesse m): unten unter dem Meeresgrund, oben ueber dem Gipfel.
const BAKE_ORIGIN := Vector3(-300, -40, -660)
const BAKE_SIZE := Vector3(560, 640, 580)
const BAKE_STEP := 5.0
const COLOR_ROCK := Color(0.82, 0.8, 0.77)
const BASE_COLOR := Color(0.44, 0.42, 0.4)
## Gipfel (Welt) fuer Sichtlinien.
const SUMMIT := Vector3(-45, 450, -490)

static var _noise: FastNoiseLite
## Huellquader je Koerper bzw. Tunnel (einmal berechnet).
static var _body_boxes: Array[AABB] = []
static var _tunnel_boxes: Array[AABB] = []


func _ready() -> void:
	var mesh := load(MESH_PATH) as ArrayMesh
	var mi := MeshInstance3D.new()
	mi.name = "Rock"
	mi.mesh = mesh
	mi.material_override = BoxCluster.stone_material(BASE_COLOR)
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = "RockBody"
	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	body.add_child(col)
	add_child(body)


## Liegt p im Fels?
static func solid(p: Vector3) -> bool:
	return density(p) < 0.0


## Dichte an p (negativ = Fels, ~ Abstand zur Oberflaeche in m).
static func density(p: Vector3) -> float:
	return _density(p, _column(p.x, p.z))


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


static func _density(p: Vector3, col: Vector2) -> float:
	if _body_boxes.is_empty():
		_init_boxes()
	var d := (p.y - col.x) * col.y
	for i in BODIES.size():
		if _body_boxes[i].has_point(p):
			d = _smin(d, _chain(p, BODIES[i][0], BODIES[i][1]), BODY_BLEND)
	if absf(d) < ROCK_REACH:
		d += _rock(p)
	for i in TUNNELS.size():
		if _tunnel_boxes[i].has_point(p):
			var hole := _chain(p, TUNNELS[i], 1.0) + _noise3(p / 14.0 + Vector3.ONE * 300.0) * TUNNEL_NOISE
			d = -_smin(-d, hole, TUNNEL_BLEND)
	return d


## Hoehenfeld der Grat-Linie an x/z: (Hoehe, Faktor Hoehen- -> Normalabstand).
static func _column(x: float, z: float) -> Vector2:
	var h := _ridge_height(x, z)
	var gx := _ridge_height(x + 1.0, z) - h
	var gz := _ridge_height(x, z + 1.0) - h
	return Vector2(h, 1.0 / sqrt(1.0 + gx * gx + gz * gz))


## Hoechster Hang aller Grat-Abschnitte + Zacken am Kamm + Wellen im Hang.
static func _ridge_height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := -INF
	var best_u := 9.0
	for i in RIDGE.size() - 1:
		var a := RIDGE[i]
		var b := RIDGE[i + 1]
		var ab := Vector2(b.x - a.x, b.y - a.y)
		var s := clampf((p - Vector2(a.x, a.y)).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var r := a.lerp(b, s)
		var u := p.distance_to(Vector2(r.x, r.y)) / r.w
		var crest := r.z + Peninsula._fbm(r.x, r.y, PEAKS.y, 44) * PEAKS.x
		var h := crest - (crest - Peninsula.PLATEAU) * pow(minf(u, 1.0), SLOPE_POW) - maxf(u - 1.0, 0.0) * r.w * FOOT_DROP
		if h > best:
			best = h
			best_u = u
	var top := maxf(1.0 - best_u, 0.0)
	var crag := absf(Peninsula._fbm(x, z, CRAGS.y, 41)) * 2.0
	return best + crag * crag * CRAGS.x * top + Peninsula._fbm(x, z, SWELL.y, 42) * SWELL.x * minf(best_u, 1.0)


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
	for b: Array in BODIES:
		_body_boxes.append(_chain_box(b[0], BODY_BLEND + ROCK_REACH))
	for t: Array in TUNNELS:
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
