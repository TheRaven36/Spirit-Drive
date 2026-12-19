extends Node3D
## Expeditionslager der Zuflucht (HQ, scenes/homebase_sanctuary.tscn): Die Vorfahren des Guardians kamen als
## Forschungs-Expedition auf die Landzunge (Ziel: der alte Spirit-Schrein) und schlugen ein schnelles Lager
## auf – Holz auf Steinsockeln, Zelte, Kisten. Die Kreaturen haben es ueberrannt: Waende verkohlt, Zelte
## eingerissen, der Wachturm umgestuerzt. Die ganze Flaeche ist Schutzraum; jede Station hat ihr Areal.
##   Expeditionshaus .. NW, Steinsockel + Holzwaende, halbes Dach – innen Truhe + Ausruestung
##   Fundstelle ....... NO, der alte Schrein (Stein, aelter als das Lager) mit Grabungskisten – Spirit-Altar
##   Feldschmiede ..... SO, Holzhalle mit offener Front, Steinschornstein
##   Lagerzelt ........ SW, Plane auf Pfosten – Haendler
##   Versuchsbeet ..... W, Flechtzaun um die Beete
##   Seilmasten ....... die Technik der Expedition: hohe Masten mit Querstreben (Greifhaken-Anker); je Tor
##                      ein Portal aus vier Masten ueber Palisade und Graben – hinein- und hinausschwingen
## Verteidigung (Palisade, Graben, Mauer) je Ausbaustufe: camp_defense.gd. Wege fuehren zu den Toren
## (Hals im Sueden, Osthang, Nordspitze). Alles ist EIN StaticBody3D + EIN MultiMesh (BoxCluster.add);
## Feuer kommen als scenes/props/brazier_fire.tscn an die FIRES-Positionen.

const STONE := Color(0.6, 0.58, 0.54)
const PAVING := Color(0.66, 0.61, 0.53)
const DARK := Color(0.72, 0.7, 0.68)
## Festgetretene Erde (Platz, Wege) – keine gepflasterte Stadt, ein Lager.
const TRAMPLED := Color(0.5, 0.42, 0.33, 0.3)
## Alpha < 0.5: Holz/Plane/Eisen ohne Mauerfugen (world_stone-Shader).
const WOOD := Color(0.56, 0.4, 0.27, 0.3)
const CHAR := Color(0.22, 0.19, 0.17, 0.3)
const CANVAS := Color(0.8, 0.74, 0.6, 0.3)
const IRON := Color(0.26, 0.28, 0.31, 0.3)
const BRASS := Color(0.85, 0.66, 0.36, 0.3)
const WALL_T := 1.0
## Laenge eines Wandstuecks; jedes Stueck bekommt eine eigene (abgebrannte) Hoehe.
const SEGMENT := 3.0
const JAG_MIN := 0.45
## Steinsockel unter den Holzwaenden.
const FOOTING_H := 1.4
const PATH_WIDTH := 4.0
## Pflaster ragt nur so weit aus dem Boden – die Kapsel gleitet darueber.
const PAVE_H := 0.06
const ROOF_T := 0.5
const FIRE := preload("res://scenes/props/brazier_fire.tscn")
## Feuerbecken: Sockel + Feuer (Tore, Gebaeude-Eingaenge, Platz).
const FIRES := [
	Vector3(-4.5, 0, -58), Vector3(4.5, 0, -58), Vector3(-4.5, 0, 58), Vector3(4.5, 0, 58),
	Vector3(51.5, 0, 27), Vector3(55.1, 0, 18.8), Vector3(-29, 0, -32), Vector3(-29, 0, -44),
	Vector3(28, 0, -36), Vector3(28, 0, -48), Vector3(28, 0, 42), Vector3(28, 0, 58),
	Vector3(-34, 0, 36), Vector3(-6, 0, 30), Vector3(6, 0, 30), Vector3(-47, 0, 9),
]
const BRAZIER_SIZE := Vector3(0.9, 1.2, 0.9)
## Lagerfeuer in der Platzmitte (Sockel-Hoehe = Feuer-Hoehe).
const FLAME_POS := Vector3(0, 0, 10)
const FLAME_SIZE := Vector3(3.5, 1.4, 3.5)

## Seilmasten: Hoehe, Staerke, Fundament unter dem Boden (Gelaende am Graben schwankt), Querstreben-Laenge,
## Hoehe der Verbindungsbalken (Anteil von MAST_H).
const MAST_H := 30.0
const MAST_T := 1.3
const MAST_FOOT := 4.0
const ARM := 10.0
const BEAM_Y := 0.92
## Tor-Portale: Abstand innen/aussen von der Mitte entlang der Torachse, halber Abstand eines Mastpaars.
const GATE_MASTS := Vector3(62.0, 104.0, 12.0)
const CORNER_MAST := 62.0

@export var layout_seed := 77

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = layout_seed
	var boxes: Array[Dictionary] = []
	boxes.append_array(_plaza())
	boxes.append_array(_paths())
	boxes.append_array(_guardian_hall())
	boxes.append_array(_shrine())
	boxes.append_array(_smithy())
	boxes.append_array(_market())
	boxes.append_array(_garden_fence())
	boxes.append_array(_wreckage())
	boxes.append_array(_masts())
	boxes.append_array(_fire_stands())
	var solid: Array[Dictionary] = []
	solid.assign(boxes.filter(func(b: Dictionary) -> bool: return not b.has("decor")))
	BoxCluster.add(self, "Ruins", boxes, Color.WHITE, solid)
	for p: Vector3 in FIRES:
		_add_fire(p + Vector3.UP * BRAZIER_SIZE.y)
	_add_fire(FLAME_POS + Vector3.UP * FLAME_SIZE.y, 2.0)


func _add_fire(pos: Vector3, scale_k := 1.0) -> void:
	var f := FIRE.instantiate() as Node3D
	f.position = pos
	f.scale = Vector3.ONE * scale_k
	add_child(f)


static func _box(pos: Vector3, size: Vector3, tint: Color, rot_y := 0.0) -> Dictionary:
	return BoxCluster.box(pos, size, tint, Basis(Vector3.UP, rot_y))


## Nur Optik, keine Kollision (Pflaster, Brandflecken, Streben, Sockel unter Holzwaenden): spart Aufbauzeit.
static func _deco(b: Dictionary) -> Dictionary:
	b["decor"] = true
	return b


## Liegende/schiefe Box (umgestuerzter Balken, Truemmer, Plane).
static func _tilted(pos: Vector3, size: Vector3, tint: Color, euler: Vector3) -> Dictionary:
	return BoxCluster.box(pos, size, tint, Basis.from_euler(euler))


# --- Platz + Pfade --------------------------------------------------------------
## Achteckiger Platz aus festgetretener Erde (zwei gedrehte Quadrate) + Steinkranz des Lagerfeuers.
func _plaza() -> Array[Dictionary]:
	return [
		_deco(_box(Vector3(0, 0, 2), Vector3(34, PAVE_H, 34), TRAMPLED)),
		_deco(_box(Vector3(0, 0.005, 2), Vector3(34, PAVE_H, 34), TRAMPLED * 0.95, PI / 4.0)),
		_box(FLAME_POS + Vector3.UP * FLAME_SIZE.y * 0.5, FLAME_SIZE, DARK),
		_box(FLAME_POS + Vector3.UP * FLAME_SIZE.y * 0.25, FLAME_SIZE * Vector3(1.4, 0.5, 1.4), STONE),
	]


## Wege vom Platz zu den Gebaeuden und durch die drei Tore (Paare von Endpunkten x/z).
const PATHS := [
	[Vector2(0, -14), Vector2(0, -100)],          # Nordtor (Nordspitze)
	[Vector2(-12, -12), Vector2(-31, -38)],        # Expeditionshaus
	[Vector2(12, -12), Vector2(29, -42)],          # Fundstelle
	[Vector2(12, 14), Vector2(31, 50)],            # Feldschmiede
	[Vector2(-12, 14), Vector2(-36, 42)],          # Lagerzelt
	[Vector2(-16, 4), Vector2(-49, 4)],            # Versuchsbeet
	[Vector2(0, 18), Vector2(0, 100)],             # Suedtor (Hals)
	[Vector2(15.6, 6.7), Vector2(91.9, 39.4)],     # Osttor (Osthang)
]


func _paths() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in PATHS:
		var a: Vector2 = p[0]
		var b: Vector2 = p[1]
		var mid := (a + b) * 0.5
		var d := b - a
		out.append(_deco(_box(Vector3(mid.x, 0, mid.y), Vector3(PATH_WIDTH, PAVE_H, d.length()), TRAMPLED * 0.9,
				atan2(d.x, d.y))))
	return out


# --- Waende --------------------------------------------------------------------
## Vier Waende um center (Boden-Mitte) mit Tor auf der Seite door (Normale, z. B. Vector3.RIGHT).
## jag = abgebrannte Oberkante; ueber einem Tor, das niedriger als die Wand ist, liegt ein Sturz.
func _walls(center: Vector3, size: Vector2, h: float, door: Vector3, door_size: Vector2,
		jag := true, tint := STONE) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.RIGHT, Vector3.LEFT]:
		var tangent := Vector3(absf(n.z), 0, absf(n.x))
		var half := (size.x if n.x != 0 else size.y) * 0.5
		var wall_len := (size.y if n.x != 0 else size.x) + WALL_T
		var base := center + n * half
		var cuts: Array[float] = [-wall_len * 0.5, wall_len * 0.5]
		if n == door:
			cuts = [-wall_len * 0.5, -door_size.x * 0.5, door_size.x * 0.5, wall_len * 0.5]
			if door_size.y < h:
				out.append(_box(base + Vector3.UP * (door_size.y + h) * 0.5,
						Vector3(WALL_T, h - door_size.y, WALL_T) + tangent * (door_size.x - WALL_T), tint))
		for i in range(0, cuts.size(), 2):
			out.append_array(_wall_run(base, tangent, cuts[i], cuts[i + 1], h, jag, tint))
	return out


## Wandstueck von a bis b entlang tangent, in SEGMENT-lange Stuecke mit eigener Hoehe zerlegt;
## abgebrannte Stuecke sind verkohlt.
func _wall_run(base: Vector3, tangent: Vector3, a: float, b: float, h: float, jag: bool,
		tint: Color) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := maxi(ceili((b - a) / SEGMENT), 1)
	var seg := (b - a) / n
	for i in n:
		# Stuecke direkt am Tor/an den Ecken bleiben hoch (tragen Sturz und Dach).
		var edge := i == 0 or i == n - 1
		var k := 1.0 if not jag or edge else _rng.randf_range(JAG_MIN, 1.0)
		var c := tint * _rng.randf_range(0.9, 1.06) if k > 0.8 else CHAR
		var mid := a + seg * (i + 0.5)
		out.append(_box(base + tangent * mid + Vector3.UP * h * k * 0.5,
				Vector3(WALL_T, h * k, WALL_T) + tangent.abs() * (seg - WALL_T), c))
	return out


## Holzhaus auf Steinsockel: Sockel ringsum (Tor ausgespart, nur Optik – die Holzwaende darueber
## blockieren schon die Kapsel), darueber Holzwaende.
func _timber_house(c: Vector3, size: Vector2, h: float, door: Vector3, door_w: float, jag: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in _walls(c, size, FOOTING_H, door, Vector2(door_w, FOOTING_H), false, STONE):
		out.append(_deco(b))
	out.append_array(_walls(c + Vector3.UP * FOOTING_H, size, h - FOOTING_H, door,
			Vector2(door_w, minf(5.0, h) - FOOTING_H), jag, WOOD))
	return out


# --- Gebaeude --------------------------------------------------------------------
## Expeditionshaus (NW): 28 x 22 m, 10 m hoch, Tor nach Osten (zum Platz) mit Sturz.
## Westliche Haelfte ueberdacht (Schlafplatz), oestlich ist das Dach eingestuerzt.
const HALL_POS := Vector3(-46, 0, -38)
const HALL_SIZE := Vector2(28, 22)
const HALL_H := 10.0


func _guardian_hall() -> Array[Dictionary]:
	var c := HALL_POS
	var out := _timber_house(c, HALL_SIZE, HALL_H, Vector3.RIGHT, 6.0, true)
	out.append(_box(c + Vector3(-HALL_SIZE.x * 0.25, HALL_H + ROOF_T * 0.5, 0),
			Vector3(HALL_SIZE.x * 0.5 + WALL_T, ROOF_T, HALL_SIZE.y + WALL_T), WOOD * 0.8))
	for z in [-6.0, 6.0]:
		out.append(_box(c + Vector3(0, HALL_H * 0.5, z), Vector3(1.0, HALL_H, 1.0), WOOD))
	# Schlafplatz + Kartentisch der Expedition
	out.append(_box(c + Vector3(-11, 0.35, -8), Vector3(2.4, 0.7, 4.2), WOOD))
	out.append(_box(c + Vector3(-8, 0.45, 6), Vector3(3, 0.9, 1.6), WOOD))
	out.append(_box(c + Vector3(-8, 0.93, 6), Vector3(2.4, 0.04, 1.2), CANVAS))
	# Eingestuerzte, verkohlte Dachbalken in der offenen Haelfte
	out.append(_tilted(c + Vector3(7, 1.2, -4), Vector3(9, 0.7, 0.7), CHAR, Vector3(0, 0.6, 0.25)))
	out.append(_tilted(c + Vector3(5, 0.8, 5), Vector3(8, 0.6, 0.6), CHAR, Vector3(0.1, -0.4, -0.15)))
	return out


## Fundstelle (NO): der alte Schrein, Plattform 20 x 20 m (1 m hoch) mit Rampe nach Westen,
## Saeulenring um den Altar, Grabungskisten und ein Geruest an der hoechsten Saeule.
const SHRINE_POS := Vector3(46, 0, -42)
const SHRINE_PLATFORM := Vector3(20, 1, 20)
const SHRINE_RING := 8.0
const SHRINE_PILLARS := [12.0, 12.0, 7.0, 12.0, 4.5, 12.0, 12.0, 9.0]


func _shrine() -> Array[Dictionary]:
	var c := SHRINE_POS
	var top := SHRINE_PLATFORM.y
	var out: Array[Dictionary] = [_box(c + Vector3.UP * top * 0.5, SHRINE_PLATFORM, STONE * 1.05)]
	# Rampe: 6 m lang, steigt auf die Plattform-Hoehe (Oberkante von Boden bis Plattform)
	var run := 6.0
	var angle := atan2(top, run)
	var ramp_c := c + Vector3(-SHRINE_PLATFORM.x * 0.5 - run * 0.5 + 0.2 * sin(angle), top * 0.5 - 0.2 * cos(angle), 0)
	out.append(BoxCluster.box(ramp_c, Vector3(sqrt(run * run + top * top), 0.4, 8), PAVING,
			Basis(Vector3.BACK, angle)))
	for i in SHRINE_PILLARS.size():
		# Halber Versatz: keine Saeule steht auf der Achse Rampe -> Altar.
		var a := TAU * (i + 0.5) / SHRINE_PILLARS.size()
		var ph: float = SHRINE_PILLARS[i]
		var p := c + Vector3(cos(a), 0, sin(a)) * SHRINE_RING
		out.append(_box(p + Vector3.UP * (top + ph * 0.5), Vector3(1.6, ph, 1.6), PAVING))
	# Umgestuerzte Saeule + Rueckwand (Osten)
	out.append(_tilted(c + Vector3(4, 0.8, 12.5), Vector3(1.6, 1.6, 8), PAVING * 0.95, Vector3(0, 0.5, 0)))
	out.append(_box(c + Vector3(SHRINE_PLATFORM.x * 0.5 - 0.6, top + 4, 0), Vector3(WALL_T, 8, 14), STONE))
	# Messgeruest der Forscher an einer Saeule + Grabungskisten
	var pillar := c + Vector3(cos(TAU * 0.5 / 8.0), 0, sin(TAU * 0.5 / 8.0)) * SHRINE_RING
	for d in [Vector3(1.6, 0, 1.6), Vector3(1.6, 0, -1.6), Vector3(-1.6, 0, 1.6)]:
		out.append(_box(pillar + d + Vector3.UP * (top + 4.5), Vector3(0.3, 9, 0.3), WOOD))
	for y in [3.5, 7.0]:
		out.append(_box(pillar + Vector3.UP * (top + y), Vector3(3.6, 0.25, 3.6), WOOD * 0.9))
	out.append_array(_crates(c + Vector3(-4, top, -13), 4))
	return out


## Feldschmiede (SO): 24 x 20 m, 8 m hoch, offene Front nach Westen, Plankendach, Steinschornstein (Anker).
const SMITHY_POS := Vector3(44, 0, 50)
const SMITHY_SIZE := Vector2(24, 20)
const SMITHY_H := 8.0
const CHIMNEY_H := 26.0


func _smithy() -> Array[Dictionary]:
	var c := SMITHY_POS
	var out := _timber_house(c, SMITHY_SIZE, SMITHY_H, Vector3.LEFT, SMITHY_SIZE.y - 4.0, false)
	out.append(_box(c + Vector3(0, SMITHY_H + ROOF_T * 0.5, 0), Vector3(SMITHY_SIZE.x + WALL_T, ROOF_T,
			SMITHY_SIZE.y + WALL_T), WOOD * 0.75))
	out.append(_box(c + Vector3(8, CHIMNEY_H * 0.5, 6), Vector3(3.2, CHIMNEY_H, 3.2), STONE * 0.85))
	# Kohlenhaufen + Werkbank
	out.append(_tilted(c + Vector3(6, 0.4, -6), Vector3(3, 0.8, 2.4), DARK * 0.4, Vector3(0, 0.3, 0)))
	out.append(_box(c + Vector3(-2, 0.5, -7.5), Vector3(5, 1.0, 1.4), WOOD))
	return out


## Lagerzelt (SW): Plane auf vier Pfosten, eine Ecke eingerissen, Rueckwand aus Kisten.
const MARKET_POS := Vector3(-46, 0, 44)
const MARKET_SIZE := Vector2(16, 12)
const MARKET_H := 6.0


func _market() -> Array[Dictionary]:
	var c := MARKET_POS
	var hx := MARKET_SIZE.x * 0.5
	var hz := MARKET_SIZE.y * 0.5
	var out: Array[Dictionary] = []
	for p: Vector2 in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(-hx, hz), Vector2(hx, hz)]:
		out.append(_box(c + Vector3(p.x, MARKET_H * 0.5, p.y), Vector3(0.5, MARKET_H, 0.5), WOOD))
	out.append(_tilted(c + Vector3(0, MARKET_H + 0.2, 0), Vector3(MARKET_SIZE.x + 2, 0.15, MARKET_SIZE.y + 2),
			CANVAS, Vector3(0.05, 0, -0.06)))
	out.append(_box(c + Vector3(-hx, MARKET_H * 0.4, 0), Vector3(WALL_T, MARKET_H * 0.8, MARKET_SIZE.y), WOOD * 0.9))
	out.append_array(_crates(c + Vector3(-5, 0, -4), 3))
	out.append_array(_crates(c + Vector3(5, 0, 4.5), 2))
	return out


## Versuchsbeet (W): Flechtzaun 16 x 14 m mit Durchgang nach Osten.
const GARDEN_POS := Vector3(-58, 0, 4)


func _garden_fence() -> Array[Dictionary]:
	return _walls(GARDEN_POS, Vector2(16, 14), 1.4, Vector3.RIGHT, Vector2(4, 1.4), true, WOOD)


# --- Spuren des Angriffs ----------------------------------------------------------
## Zelte (stehend/eingerissen): Mitte, Drehung, steht noch?
const TENTS := [
	[Vector3(18, 0, -62), 0.3, true], [Vector3(-18, 0, -64), -0.2, false], [Vector3(-22, 0, 60), 1.2, true],
	[Vector3(62, 0, -14), 0.5, false], [Vector3(-64, 0, 26), 0.1, true],
]
const TENT := Vector3(5.0, 3.2, 6.0)
## Brandflecken (x, z, Groesse) und Kistenstapel (Position, Anzahl).
const SCORCH := [Vector3(8, -40, 9), Vector3(-10, 40, 7), Vector3(30, 8, 10), Vector3(-30, -10, 8),
		Vector3(40, 22, 6), Vector3(-40, -62, 8)]
const CRATES := [[Vector3(-14, 0, -28), 4], [Vector3(30, 0, -6), 3], [Vector3(-30, 0, 22), 3],
		[Vector3(22, 0, 66), 2], [Vector3(8, 0, -46), 2]]


func _wreckage() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t in TENTS:
		out.append_array(_tent(t[0], t[1], t[2]))
	for s: Vector3 in SCORCH:
		out.append(_deco(_box(Vector3(s.x, PAVE_H, s.y), Vector3(s.z, 0.04, s.z * 0.7), CHAR, _rng.randf() * PI)))
	for k in CRATES:
		out.append_array(_crates(k[0], k[1]))
	# Umgestuerzter Wachturm der Expedition (NW, liegt quer im Gras)
	var tower := Vector3(-38, 0, -62)
	for z in [-1.2, 1.2]:
		out.append(_tilted(tower + Vector3(0, 0.9 + z * 0.3, z), Vector3(14, 0.5, 0.5), CHAR, Vector3(0, 0.05, 0.1)))
	out.append(_tilted(tower + Vector3(7.5, 1.6, 0), Vector3(1.0, 3.6, 3.4), WOOD * 0.7, Vector3(0.1, 0, 1.3)))
	return out


## Zelt: Firststange + zwei schraege Planen; eingerissen = Plane liegt flach, Stange gebrochen.
func _tent(p: Vector3, rot: float, standing: bool) -> Array[Dictionary]:
	var b := Basis(Vector3.UP, rot)
	var out: Array[Dictionary] = []
	if not standing:
		out.append(BoxCluster.box(p + Vector3.UP * 0.3, Vector3(TENT.x, 0.12, TENT.z), CANVAS * 0.85,
				b * Basis.from_euler(Vector3(0.08, 0, 0.12))))
		out.append(BoxCluster.box(p + b * Vector3(1, 0.7, 2), Vector3(0.2, 0.2, 3), WOOD, b * Basis(Vector3.RIGHT, 0.4)))
		return out
	out.append(BoxCluster.box(p + Vector3.UP * TENT.y, Vector3(0.2, 0.2, TENT.z + 0.4), WOOD, b))
	for z in [-TENT.z * 0.5, TENT.z * 0.5]:
		out.append(BoxCluster.box(p + b * Vector3(0, TENT.y * 0.5, z), Vector3(0.2, TENT.y, 0.2), WOOD, b))
	var slant := atan2(TENT.x * 0.5, TENT.y)
	var panel := Vector3(0.1, Vector2(TENT.x * 0.5, TENT.y).length(), TENT.z)
	for s in [-1.0, 1.0]:
		out.append(_deco(BoxCluster.box(p + b * Vector3(s * TENT.x * 0.25, TENT.y * 0.5, 0), panel, CANVAS,
				b * Basis(Vector3.BACK, -s * slant))))
	return out


## Stapel Forschungskisten (leicht verdreht, die oberste schief).
func _crates(p: Vector3, n: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in n:
		var off := Vector3((i % 2) * 1.3, 0.5 + (i >> 1), 0)
		out.append(_box(p + off, Vector3(1.2, 1.0, 1.0), WOOD * _rng.randf_range(0.85, 1.15), _rng.randf_range(-0.3, 0.3)))
	return out


# --- Seilmasten -------------------------------------------------------------------
## Eisenmast mit Steinfundament, zwei gekreuzten Querstreben (Hoehe 0.62 / 0.8), Streben und Messingkappe.
func _mast(p: Vector3, rot: float) -> Array[Dictionary]:
	var b := Basis(Vector3.UP, rot)
	var out: Array[Dictionary] = [
		_deco(_box(p + Vector3.UP * 0.3, Vector3(2.8, 1.2, 2.8), STONE * 0.9, rot)),
		_box(p + Vector3.UP * (MAST_H - MAST_FOOT) * 0.5, Vector3(MAST_T, MAST_H + MAST_FOOT, MAST_T), IRON, rot),
		_deco(_box(p + Vector3.UP * (MAST_H + 0.4), Vector3(2.0, 0.8, 2.0), BRASS, rot)),
	]
	for k in 2:
		var y := MAST_H * (0.62 + 0.18 * k)
		var axis := b * (Vector3.RIGHT if k == 0 else Vector3.BACK)
		out.append(BoxCluster.beam(p + Vector3.UP * y - axis * ARM * 0.5, p + Vector3.UP * y + axis * ARM * 0.5,
				0.6, IRON))
		for s in [-1.0, 1.0]:
			out.append(_deco(BoxCluster.beam(p + Vector3.UP * (y - 4.0), p + Vector3.UP * y + axis * ARM * 0.45 * s,
					0.35, IRON * 0.9)))
	return out


func _masts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		out.append_array(_mast(Vector3(c.x, 0, c.y) * CORNER_MAST, PI / 4.0))
	var top := Vector3.UP * MAST_H * BEAM_Y
	for g: Vector2 in Peninsula.HQ_GATES:
		var side := Vector3(-g.y, 0, g.x) * GATE_MASTS.z
		var axis := Vector3(g.x, 0, g.y)
		var rot := atan2(g.x, g.y)
		var pts: Array[Vector3] = []
		for r in [GATE_MASTS.x, GATE_MASTS.y]:
			for s in [-1.0, 1.0]:
				pts.append(axis * r + side * s)
				out.append_array(_mast(pts[-1], rot))
		# Portal: Querbalken innen und aussen, Laengsbalken ueber Palisade und Graben
		for pair in [[0, 1], [2, 3], [0, 2], [1, 3]]:
			out.append(BoxCluster.beam(pts[pair[0]] + top, pts[pair[1]] + top, 0.9, IRON * 0.95))
	return out


func _fire_stands() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Vector3 in FIRES:
		out.append(_box(p + Vector3.UP * BRAZIER_SIZE.y * 0.5, BRAZIER_SIZE, DARK))
	return out
