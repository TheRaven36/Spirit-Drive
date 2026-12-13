extends Node3D
## Ruinen-Geometrie des Sanctuary (HQ, scenes/homebase_sanctuary.tscn): Der ganze HQ-Sektor ist Schutzraum,
## jede Station hat ihr eigenes Gebaeude auf der Flaeche statt eines engen Raums.
##   Nord-Tor ......... zwei Torpfeiler + zerfallene Umfassungsmauer (Ankunft aus der Kathedralen-Hoehle)
##   Platz (Mitte) .... Pflaster, Heilige Flamme, Auftragstafel
##   Guardian-Halle ... NW, grosses Gebaeude mit Tor + Sturz, halbes Dach – innen Truhe + Ausruestung
##   Schrein .......... NO, Plattform mit Rampe, Saeulenring (teils gebrochen) – Spirit-Altar
##   Schmiede ......... SO, Halle mit offener Front, hoher Schornstein (Grapple-Anker)
##   Markthalle ....... SW, Dach auf Pfeilern + Rueckwand – Haendler
##   Garten ........... W, niedrige Mauer um die Beete
## Pfade aus Pflaster verbinden den Platz mit jedem Gebaeude und den Ausgaengen (S, O).
## Alles ist EIN StaticBody3D + EIN MultiMesh (WhiteboxSector.add_box_cluster, Performance-Regel);
## Waende sind in Stuecke mit ungleicher Hoehe zerlegt (Ruine, nach layout_seed reproduzierbar).
## Feuer (Licht + Flammen) kommen als scenes/props/brazier_fire.tscn an die FIRES-Positionen.

const STONE := Color(0.6, 0.58, 0.54)
const PAVING := Color(0.78, 0.74, 0.66)
const DARK := Color(0.72, 0.7, 0.68)
const WOOD := Color(0.62, 0.45, 0.32)
const WALL_T := 1.2
## Laenge eines Wandstuecks; jedes Stueck bekommt eine eigene (zerfallene) Hoehe.
const SEGMENT := 3.5
const JAG_MIN := 0.55
const PATH_WIDTH := 4.0
## Pflaster ragt nur so weit aus dem Boden – die Kapsel gleitet darueber.
const PAVE_H := 0.06
const ROOF_T := 0.6
const FIRE := preload("res://scenes/props/brazier_fire.tscn")
## Feuerbecken: Sockel + Feuer (Pfade, Tore, Gebaeude-Eingaenge).
const FIRES := [
	Vector3(-6, 0, -58), Vector3(6, 0, -58), Vector3(-29, 0, -32), Vector3(-29, 0, -44),
	Vector3(28, 0, -36), Vector3(28, 0, -48), Vector3(31, 0, 34), Vector3(-34, 0, 36),
	Vector3(-6, 0, 30), Vector3(6, 0, 30), Vector3(-47, 0, 9),
]
const BRAZIER_SIZE := Vector3(0.9, 1.2, 0.9)
## Heilige Flamme in der Platzmitte (Sockel-Hoehe = Feuer-Hoehe).
const FLAME_POS := Vector3(0, 0, 10)
const FLAME_SIZE := Vector3(3.5, 1.4, 3.5)

@export var layout_seed := 77

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = layout_seed
	var boxes: Array[Dictionary] = []
	boxes.append_array(_plaza())
	boxes.append_array(_paths())
	boxes.append_array(_north_gate())
	boxes.append_array(_guardian_hall())
	boxes.append_array(_shrine())
	boxes.append_array(_smithy())
	boxes.append_array(_market())
	boxes.append_array(_garden_wall())
	boxes.append_array(_fire_stands())
	WhiteboxSector.add_box_cluster(self, "Ruins", boxes, Color.WHITE)
	for p: Vector3 in FIRES:
		_add_fire(p + Vector3.UP * BRAZIER_SIZE.y)
	_add_fire(FLAME_POS + Vector3.UP * FLAME_SIZE.y, 2.0)


func _add_fire(pos: Vector3, scale_k := 1.0) -> void:
	var f := FIRE.instantiate() as Node3D
	f.position = pos
	f.scale = Vector3.ONE * scale_k
	add_child(f)


static func _box(pos: Vector3, size: Vector3, tint: Color, rot_y := 0.0) -> Dictionary:
	return WhiteboxSector._box(pos, size, tint, Basis(Vector3.UP, rot_y))


## Liegende/schiefe Box (umgestuerzte Saeule, Truemmer).
static func _tilted(pos: Vector3, size: Vector3, tint: Color, euler: Vector3) -> Dictionary:
	return WhiteboxSector._box(pos, size, tint, Basis.from_euler(euler))


# --- Platz + Pfade --------------------------------------------------------------
## Achteckiges Pflaster (zwei gedrehte Quadrate) + Sockel der Heiligen Flamme.
func _plaza() -> Array[Dictionary]:
	return [
		_box(Vector3(0, 0, 2), Vector3(34, PAVE_H, 34), PAVING),
		_box(Vector3(0, 0.005, 2), Vector3(34, PAVE_H, 34), PAVING * 0.95, PI / 4.0),
		_box(FLAME_POS + Vector3.UP * FLAME_SIZE.y * 0.5, FLAME_SIZE, DARK),
		_box(FLAME_POS + Vector3.UP * FLAME_SIZE.y * 0.25, FLAME_SIZE * Vector3(1.4, 0.5, 1.4), STONE),
	]


## Pflasterwege vom Platz zu den Gebaeuden und Ausgaengen (Paare von Endpunkten x/z).
const PATHS := [
	[Vector2(0, -14), Vector2(0, -64)],     # Nord-Tor (Ankunft)
	[Vector2(-12, -12), Vector2(-31, -38)],  # Guardian-Halle
	[Vector2(12, -12), Vector2(29, -42)],    # Schrein-Rampe
	[Vector2(12, 14), Vector2(33, 42)],      # Schmiede
	[Vector2(-12, 14), Vector2(-36, 42)],    # Markthalle
	[Vector2(-16, 4), Vector2(-49, 4)],      # Garten
	[Vector2(0, 18), Vector2(0, 78)],        # Sued-Ausgang (Staengel)
	[Vector2(16, 0), Vector2(78, 0)],        # Ost-Ausgang (Abkuerzung zum Zentrum)
]


func _paths() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in PATHS:
		var a: Vector2 = p[0]
		var b: Vector2 = p[1]
		var mid := (a + b) * 0.5
		var d := b - a
		out.append(_box(Vector3(mid.x, 0, mid.y), Vector3(PATH_WIDTH, PAVE_H, d.length()), PAVING * 0.9,
				atan2(d.x, d.y)))
	return out


# --- Waende --------------------------------------------------------------------
## Vier Waende um center (Boden-Mitte) mit Tor auf der Seite door (Normale, z. B. Vector3.RIGHT).
## jag = zerfallene Oberkante; ueber einem Tor, das niedriger als die Wand ist, liegt ein Sturz.
func _walls(center: Vector3, size: Vector2, h: float, door: Vector3, door_size: Vector2,
		jag := true) -> Array[Dictionary]:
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
						Vector3(WALL_T, h - door_size.y, WALL_T) + tangent * (door_size.x - WALL_T), STONE))
		for i in range(0, cuts.size(), 2):
			out.append_array(_wall_run(base, tangent, cuts[i], cuts[i + 1], h, jag))
	return out


## Wandstueck von a bis b entlang tangent, in SEGMENT-lange Stuecke mit eigener Hoehe zerlegt.
func _wall_run(base: Vector3, tangent: Vector3, a: float, b: float, h: float, jag: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := maxi(ceili((b - a) / SEGMENT), 1)
	var seg := (b - a) / n
	for i in n:
		# Stuecke direkt am Tor/an den Ecken bleiben hoch (tragen Sturz und Dach).
		var edge := i == 0 or i == n - 1
		var sh := h if not jag or edge else h * _rng.randf_range(JAG_MIN, 1.0)
		var mid := a + seg * (i + 0.5)
		out.append(_box(base + tangent * mid + Vector3.UP * sh * 0.5,
				Vector3(WALL_T, sh, WALL_T) + tangent.abs() * (seg - WALL_T), STONE * _rng.randf_range(0.92, 1.05)))
	return out


# --- Gebaeude --------------------------------------------------------------------
## Guardian-Halle (NW): 28 x 22 m, 10 m hoch, Tor nach Osten (zum Platz) mit Sturz.
## Westliche Haelfte ueberdacht (Schlafplatz), oestliche offen – Licht faellt in die Ruine.
const HALL_POS := Vector3(-46, 0, -38)
const HALL_SIZE := Vector2(28, 22)
const HALL_H := 10.0


func _guardian_hall() -> Array[Dictionary]:
	var c := HALL_POS
	var out := _walls(c, HALL_SIZE, HALL_H, Vector3.RIGHT, Vector2(6, 6.5))
	out.append(_box(c + Vector3(-HALL_SIZE.x * 0.25, HALL_H + ROOF_T * 0.5, 0),
			Vector3(HALL_SIZE.x * 0.5 + WALL_T, ROOF_T, HALL_SIZE.y + WALL_T), DARK))
	for z in [-6.0, 6.0]:
		out.append(_box(c + Vector3(0, HALL_H * 0.5, z), Vector3(1.4, HALL_H, 1.4), STONE))
	# Schlafplatz + Tisch (Zimmer des Guardians)
	out.append(_box(c + Vector3(-11, 0.35, -8), Vector3(2.4, 0.7, 4.2), WOOD))
	out.append(_box(c + Vector3(-8, 0.45, 6), Vector3(3, 0.9, 1.6), WOOD))
	# Eingestuerzte Dachbalken in der offenen Haelfte
	out.append(_tilted(c + Vector3(7, 1.2, -4), Vector3(9, 0.8, 0.8), WOOD * 0.8, Vector3(0, 0.6, 0.25)))
	out.append(_tilted(c + Vector3(9, 0.6, 7), Vector3(2.5, 1.2, 1.8), STONE, Vector3(0.2, 0.4, 0.1)))
	return out


## Schrein (NO): Plattform 20 x 20 m (1 m hoch) mit Rampe nach Westen, Saeulenring um den Altar.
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
	out.append(WhiteboxSector._box(ramp_c, Vector3(sqrt(run * run + top * top), 0.4, 8), PAVING,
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
	return out


## Schmiede (SO): 24 x 20 m, 8 m hoch, offene Front nach Westen, volles Dach, Schornstein als Anker.
const SMITHY_POS := Vector3(46, 0, 42)
const SMITHY_SIZE := Vector2(24, 20)
const SMITHY_H := 8.0
const CHIMNEY_H := 26.0


func _smithy() -> Array[Dictionary]:
	var c := SMITHY_POS
	var out := _walls(c, SMITHY_SIZE, SMITHY_H, Vector3.LEFT, Vector2(SMITHY_SIZE.y - 4.0, SMITHY_H), false)
	out.append(_box(c + Vector3(0, SMITHY_H + ROOF_T * 0.5, 0), Vector3(SMITHY_SIZE.x + WALL_T, ROOF_T,
			SMITHY_SIZE.y + WALL_T), DARK))
	out.append(_box(c + Vector3(8, CHIMNEY_H * 0.5, 6), Vector3(3.2, CHIMNEY_H, 3.2), STONE * 0.85))
	# Kohlenhaufen + Werkbank
	out.append(_tilted(c + Vector3(6, 0.4, -6), Vector3(3, 0.8, 2.4), DARK * 0.4, Vector3(0, 0.3, 0)))
	out.append(_box(c + Vector3(-2, 0.5, -7.5), Vector3(5, 1.0, 1.4), WOOD))
	return out


## Markthalle (SW): Dach auf vier Pfeilern + Rueckwand nach Westen, Kisten.
const MARKET_POS := Vector3(-46, 0, 44)
const MARKET_SIZE := Vector2(16, 12)
const MARKET_H := 6.0


func _market() -> Array[Dictionary]:
	var c := MARKET_POS
	var hx := MARKET_SIZE.x * 0.5
	var hz := MARKET_SIZE.y * 0.5
	var out: Array[Dictionary] = []
	for p: Vector2 in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(-hx, hz), Vector2(hx, hz)]:
		out.append(_box(c + Vector3(p.x, MARKET_H * 0.5, p.y), Vector3(1.2, MARKET_H, 1.2), STONE))
	# Leicht schiefes Dach (ein Pfeiler ist abgesackt)
	out.append(_tilted(c + Vector3(0, MARKET_H + 0.2, 0), Vector3(MARKET_SIZE.x + 2, 0.5, MARKET_SIZE.y + 2),
			WOOD, Vector3(0.05, 0, -0.04)))
	out.append(_box(c + Vector3(-hx, MARKET_H * 0.4, 0), Vector3(WALL_T, MARKET_H * 0.8, MARKET_SIZE.y), STONE))
	for k: Vector3 in [Vector3(-5, 0, -4), Vector3(-5.5, 0, 3), Vector3(5, 0, 4.5)]:
		out.append(_box(c + k + Vector3.UP * 0.5, Vector3(1, 1, 1), WOOD * 1.1, _rng.randf() * PI))
	return out


## Garten (W): niedrige Mauer 16 x 14 m mit Durchgang nach Osten.
const GARDEN_POS := Vector3(-58, 0, 4)


func _garden_wall() -> Array[Dictionary]:
	return _walls(GARDEN_POS, Vector2(16, 14), 1.6, Vector3.RIGHT, Vector2(4, 1.6))


## Nord-Tor: zwei Torpfeiler, heruntergefallener Sturz, Reste der Umfassungsmauer.
func _north_gate() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for x in [-9.0, 9.0]:
		out.append(_box(Vector3(x, 8, -62), Vector3(3, 16, 3), STONE))
		var dir := signf(x)
		out.append_array(_wall_run(Vector3(0, 0, -62), Vector3.RIGHT * dir, 11.0, 34.0, 5.0, true))
	# Heruntergefallener Sturz liegt neben dem Weg (nicht quer davor)
	out.append(_tilted(Vector3(-15, 1.0, -55), Vector3(12, 2, 2.4), STONE * 0.95, Vector3(0, 0.35, 0.12)))
	return out


func _fire_stands() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Vector3 in FIRES:
		out.append(_box(p + Vector3.UP * BRAZIER_SIZE.y * 0.5, BRAZIER_SIZE, DARK))
	return out
