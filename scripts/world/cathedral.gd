class_name Cathedral
extends Node3D
## Die Kathedrale – genau EINMAL in der Welt (Peninsula.CATHEDRAL_SITE), monumental in der Felsnische der
## Steilwand: der Guardian ist darin winzig. Lokal: Ursprung = Mitte des Schiffs am Boden, Portal nach +z,
## Chor nach -z; in der Welt gedreht (Peninsula.CATHEDRAL_FACING): Portal nach Norden, Chor unter dem Fels.
## Gotisch gegliedert: Buendelpfeiler (achteckiger Kern + Dienste), Spitzboegen aus zwei Kreisboegen,
## dreistufiger Aufriss (Arkaden, Triforium, Obergaden mit Masswerk-Lanzetten), Kreuzrippen-Gewoelbe,
## Seitenschiffe mit Lanzetten, Strebepfeiler mit Fialen und zwei Strebeboegen, steile Daecher, Querhaus
## mit Stirnwand (Portal, Rose, Giebel), Chorhaupt mit Pfeilerkranz und Umgang, Fassade mit Portal
## (Archivolten + Wimperg), Koenigsgalerie, Rose, Giebel und zwei Tuermen (Eckstreben, Schall-Lanzetten,
## Laterne, achteckiger Helm mit Krabben).
## Ruine: im Schiff ist ein Abschnitt eingestuerzt – Gewoelbe, Obergaden und Dach fehlen, nur die Pfeiler
## stehen (manche gebrochen) mit Bogen- und Rippenstuempfen, die Seitenwaende sind Mauerreste, Geroell und
## Pfeilertrommeln liegen im Schiff. Abgebrannte Joche zeigen verkohlte Sparren; Ost-Turm, Vierungsturm
## (vom Ueberhang zerschlagen) und Ost-Querhausarm sind abgebrochen, das Chorgewoelbe ist eingestuerzt.
## Kollision: Pfeiler, Boegen, Rippen, Waende, Strebewerk, Daecher, Turmkanten (Hangeln, Haken, Schwung);
## Masswerk, Dienste, Galerie und Krabben nur Optik (zweites MultiMesh ohne Kollision).

const SIDES: Array[float] = [-1.0, 1.0]
## Schiff: halbe Laenge, Joch, Pfeilerreihen bei +-NAVE_X, Pfeiler (Kern-Kante, Hoehe bis zum Gewoelbe).
const HALF_LEN := 135.0
const BAY := 18.0
const NAVE_X := 18.0
const PILLAR := Vector2(4.6, 72.0)
## Dienste: vier Rundstaebe am Pfeilerkern (Kante), bis zum Gewoelbe-Ansatz.
const SHAFT := 1.4
## Aufriss: Arkaden-Kaempfer, Bogen-Stich (Anteil der Spannweite), Triforium (Unter-, Oberkante),
## Obergaden-Lanzetten (Kaempfer, Breite), Gewoelbe-Stich ueber dem Pfeiler.
const ARCADE_SPRING := 34.0
const ARCH_RISE := 0.62
const TRIFORIUM := Vector2(47.0, 56.0)
const CLERESTORY := Vector2(64.0, 10.0)
const VAULT_RISE := 18.0
## Staerken: Bogen/Rippe, Wand, Masswerk.
const RIB := 1.8
const WALL := 2.2
const MULLION := 0.7
## Seitenschiff: Aussenwand bei +-AISLE_X, Hoehe, Fenster (Bruestung, Kaempfer, Breite).
const AISLE_X := 38.0
const AISLE_H := 34.0
const AISLE_WINDOW := Vector3(5, 23, 9)
## Strebewerk: Pfeiler (Breite, Tiefe, Hoehe), Strebeboegen (Ansatz am Obergaden unten/oben), Fiale (Kante, Hoehe).
const BUTTRESS := Vector3(4.0, 8.0, 58.0)
const FLYERS := Vector2(56.0, 69.0)
const PINNACLE := Vector2(1.8, 12.0)
## Dach: Traufe, First, Plattenstaerke.
const EAVE := 74.0
const RIDGE := 122.0
const ROOF_THICK := 1.4
## Querhaus: Vierung zwischen den Pfeilern CROSSING.x und .y, Arme bis +-TRANSEPT_X; Rose der Stirnwand
## (Radius, Mitte). Der Ost-Arm (+x) ist eingestuerzt.
const CROSSING := Vector2i(3, 5)
const TRANSEPT_X := 72.0
const TRANSEPT_ROSE := Vector2(10, 58)
## Zustand: abgebrannte Joche (nur Sparren), eingestuerzter Abschnitt (nur Pfeiler stehen), gebrochene
## Pfeiler (Nr. -> Resthoehe West/Ost als Anteil).
const BURNED_BAYS: Array[int] = [1, 2, 11, 12]
const OPEN_BAYS: Array[int] = [6, 7, 8, 9]
const BROKEN_PIERS := {7: Vector2(1.0, 0.45), 8: Vector2(0.3, 1.0), 9: Vector2(0.85, 0.2), 10: Vector2(1.0, 0.6)}
## Fassade: Portal (Breite, Kaempfer), Seitenportal, Koenigsgalerie (Unter-, Oberkante), Rose (Radius,
## Mitte), Oberkante unter dem Giebel.
const PORTAL := Vector2(14, 30)
const SIDE_PORTAL := Vector2(9, 20)
const GALLERY := Vector2(48, 60)
const ROSE := Vector2(12, 74)
const FACADE_TOP := 96.0
## Tuerme: Kante, Hoehe, Helm, Lage x; Stufen-Oberkanten (Anteil der Hoehe), Laterne (Breitenanteil),
## Eckstreben (Tiefe); gebrochener Ost-Turm.
const TOWER := Vector4(26, 165, 85, 32)
const TOWER_TIERS: PackedFloat32Array = [0.42, 0.72, 1.0]
const LANTERN := 0.78
const TOWER_BUTTRESS := 4.5
const BROKEN_TOWER_H := 118.0
## Gebrochener Turm: Mauerreste an den Ecken (x/z = Ecke, y = Hoehe in m), verkippt um STUB_TILT (rad).
const BROKEN_STUBS: PackedVector3Array = [Vector3(-1, 13, -1), Vector3(1, 5, -1), Vector3(1, 18, 1), Vector3(-1, 8, 1)]
const STUB_TILT := 0.05
## Vierungsturm, abgebrochen (vom Ueberhang zerschlagen): Kante, Resthoehe.
const FLECHE := Vector2(14, 138)
## Krabben am Helm: je Kante, Groesse.
const CROCKETS := 6
const CROCKET := 1.6
const APSE_PILLARS := 7
const RUBBLE := 26
const DRUMS := 8

const COL_PILLAR := Color(1.15, 1.15, 1.2)
const COL_BEAM := Color(0.95, 0.9, 0.85)
const COL_ROOF := Color(0.6, 0.62, 0.68)
const COL_CHARRED := Color(0.45, 0.4, 0.38)
const COL_NICHE := Color(0.16, 0.15, 0.17)
const BASE_COLOR := Color(0.42, 0.41, 0.43)
const ROSE_GLASS := Color(0.55, 0.6, 1.0)
const GLASS_ENERGY := 1.6
## Masswerk der Fensterrose: Speichen, Innenring (Anteil des Radius), Staerke (m).
const ROSE_SPOKES := 12
const ROSE_HUB := 0.3
const TRACERY := 0.8

## Kollision + Optik bzw. nur Optik; Fialen-Spitzen (MultiMesh).
var _solid: Array[Dictionary] = []
var _detail: Array[Dictionary] = []
var _pinnacles: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 7
	_solid.append(BoxCluster.box(Vector3(0, 0, 0), Vector3(TRANSEPT_X * 2.0 + 20.0, 0.4, HALF_LEN * 2.0 + 100.0), COL_BEAM))
	for k in range(1, bays()):
		if k <= CROSSING.x or k >= CROSSING.y:
			for side in SIDES:
				_pier(Vector3(side * NAVE_X, 0, bay_z(k)), _pier_height(k, side), k == CROSSING.x or k == CROSSING.y)
	for b in bays():
		_bay(b)
	for k in range(1, bays()):
		if k < CROSSING.x or k > CROSSING.y:
			for side in SIDES:
				_buttress(side, k)
	for side in SIDES:
		_transept_arm(side)
		_tower(side)
	_apse()
	_facade()
	_fleche()
	_fallen_drums()
	_build_rose(Vector3(0, ROSE.y, HALF_LEN + WALL), ROSE.x, 0.0)
	_build_rose(Vector3(-TRANSEPT_X - WALL, TRANSEPT_ROSE.y, transept_z()), TRANSEPT_ROSE.x, -PI * 0.5)
	BoxCluster.add(self, "Masonry", _solid, BASE_COLOR)
	add_child(BoxCluster.mesh("Detail", _detail, BASE_COLOR))
	_build_spires()
	_build_rubble()


static func bays() -> int:
	return int(HALF_LEN * 2.0 / BAY)


## z des Pfeilers k (0 = Chorhaupt .. bays() = Fassade) bzw. der Jochmitte k + 0.5.
static func bay_z(k: float) -> float:
	return -HALF_LEN + k * BAY


## Mitte der Vierung (z).
static func transept_z() -> float:
	return (bay_z(CROSSING.x) + bay_z(CROSSING.y)) * 0.5


static func _pier_height(k: int, side: float) -> float:
	if not BROKEN_PIERS.has(k):
		return PILLAR.y
	var v: Vector2 = BROKEN_PIERS[k]
	return PILLAR.y * (v.x if side < 0.0 else v.y)


# --- Schiff ---------------------------------------------------------------------------
## Buendelpfeiler: achteckiger Kern (zwei Boxen), Kapitelle, vier Dienste (Optik); gebrochene enden
## schraeg und verkohlt.
func _pier(p: Vector3, h: float, big: bool) -> void:
	var w := PILLAR.x * (1.5 if big else 1.0)
	var tint := COL_PILLAR if h >= PILLAR.y else COL_CHARRED
	_solid.append(BoxCluster.box(p + Vector3.UP * h * 0.5, Vector3(w, h, w), tint))
	_solid.append(BoxCluster.box(p + Vector3.UP * h * 0.5, Vector3(w, h, w), tint, Basis(Vector3.UP, PI * 0.25)))
	for i in 4:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, i * PI * 0.5)
		_detail.append(BoxCluster.box(p + dir * w * 0.6 + Vector3.UP * h * 0.5, Vector3(SHAFT, h, SHAFT), tint))
	if h < PILLAR.y:
		var tilt := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, 0.45)
		_detail.append(BoxCluster.box(p + Vector3.UP * h, Vector3(w * 0.8, w * 1.3, w * 0.5), COL_CHARRED, tilt))
		return
	for y: float in [ARCADE_SPRING, PILLAR.y]:
		_detail.append(BoxCluster.box(p + Vector3.UP * y, Vector3(w + 2.2, 1.4, w + 2.2), COL_BEAM))


## Ein Joch: Arkade + Triforium + Obergaden je Seite, Seitenschiff-Wand, Gewoelbe und Dach je nach Zustand.
func _bay(b: int) -> void:
	var z0 := bay_z(b)
	var z1 := bay_z(b + 1)
	var open := OPEN_BAYS.has(b)
	var crossing := b >= CROSSING.x and b < CROSSING.y
	if not crossing:
		for side in SIDES:
			_aisle_wall(side, b, open)
			if not open:
				var x := side * NAVE_X
				_arch(Vector3(x, ARCADE_SPRING, z0), Vector3(x, ARCADE_SPRING, z1), BAY * ARCH_RISE, RIB, COL_BEAM, _solid)
				_elevation(x, (z0 + z1) * 0.5)
	if open:
		_vault_stubs(b)
	else:
		_vault(z0, z1, b == 0 or OPEN_BAYS.has(b - 1))
		_roof(b, (z0 + z1) * 0.5)


## Triforium (Bruestung + Laufgang-Arkaden) und Obergaden mit Doppel-Lanzette.
func _elevation(x: float, zc: float) -> void:
	var width := BAY - PILLAR.x
	_solid.append(BoxCluster.box(Vector3(x, TRIFORIUM.x - 1.0, zc), Vector3(WALL, 2.0, width), COL_PILLAR))
	_arcading(Vector3(x, TRIFORIUM.x, zc), Vector3.BACK, width, TRIFORIUM.y - TRIFORIUM.x, 4)
	_window_panel(Vector3(x, 0, zc), Vector3.BACK, width, Vector2(TRIFORIUM.y, EAVE),
			Vector3(TRIFORIUM.y + 1.5, CLERESTORY.x, CLERESTORY.y), 2)


## Seitenschiff-Aussenwand eines Jochs mit Lanzettfenster und Pultdach; im eingestuerzten Abschnitt nur
## Mauerreste (West hoeher als Ost).
func _aisle_wall(side: float, b: int, open: bool) -> void:
	var zc := bay_z(b + 0.5)
	var c := Vector3(side * AISLE_X, 0, zc)
	if open:
		_ruin(c, Vector3.BACK, BAY, AISLE_WINDOW.y if side < 0.0 else AISLE_WINDOW.x * 2.5)
		return
	_window_panel(c, Vector3.BACK, BAY, Vector2(0, AISLE_H), AISLE_WINDOW, 2)
	_solid.append(_slab(Vector3(side * AISLE_X, AISLE_H, zc), Vector3(side * (NAVE_X + WALL), TRIFORIUM.x - 2.0, zc), BAY, COL_ROOF))


## Kreuzrippen-Gewoelbe: Gurtbogen quer, zwei Diagonalrippen, Scheitelrippe (Hangel- und Grapple-Kanten).
func _vault(z0: float, z1: float, first: bool) -> void:
	var y := PILLAR.y
	if first:
		_arch(Vector3(-NAVE_X, y, z0), Vector3(NAVE_X, y, z0), VAULT_RISE, RIB, COL_BEAM, _solid)
	_arch(Vector3(-NAVE_X, y, z1), Vector3(NAVE_X, y, z1), VAULT_RISE, RIB, COL_BEAM, _solid)
	_arch(Vector3(-NAVE_X, y, z0), Vector3(NAVE_X, y, z1), VAULT_RISE, RIB * 0.8, COL_BEAM, _solid)
	_arch(Vector3(NAVE_X, y, z0), Vector3(-NAVE_X, y, z1), VAULT_RISE, RIB * 0.8, COL_BEAM, _solid)
	_solid.append(BoxCluster.beam(Vector3(0, y + VAULT_RISE, z0), Vector3(0, y + VAULT_RISE, z1), RIB * 0.7, COL_BEAM))


## Eingestuerzt: von den stehenden Pfeilern ragen nur noch Stuempfe von Gurtbogen, Rippen und Arkaden.
func _vault_stubs(b: int) -> void:
	for k in [b, b + 1]:
		var z := bay_z(k)
		var other := bay_z(b + 1 if k == b else b)
		for side in SIDES:
			if _pier_height(k, side) < PILLAR.y:
				continue
			var top := Vector3(side * NAVE_X, PILLAR.y, z)
			if k == b:
				_arch(top, Vector3(-side * NAVE_X, PILLAR.y, z), VAULT_RISE, RIB, COL_BEAM, _solid, 3, 1)
			_arch(top, Vector3(-side * NAVE_X, PILLAR.y, other), VAULT_RISE, RIB * 0.8, COL_BEAM, _solid, 3, 1)
			var spring := Vector3(side * NAVE_X, ARCADE_SPRING, z)
			_arch(spring, Vector3(side * NAVE_X, ARCADE_SPRING, other), BAY * ARCH_RISE, RIB, COL_BEAM, _solid, 3, 1)


## Steildach je Joch (Traufe -> First) mit Traufgesims; abgebrannte Joche nur verkohlte Sparren.
func _roof(b: int, zc: float) -> void:
	for side in SIDES:
		var eave := Vector3(side * (NAVE_X + WALL), EAVE, zc)
		var ridge := Vector3(0, RIDGE, zc)
		_detail.append(BoxCluster.box(eave, Vector3(WALL + 1.6, 1.4, BAY), COL_BEAM))
		if not BURNED_BAYS.has(b):
			_solid.append(_slab(eave, ridge, BAY + 0.4, COL_ROOF))
			continue
		for r: float in [-0.35, 0.0, 0.35]:
			_solid.append(BoxCluster.beam(eave + Vector3(0, 0, r * BAY), ridge + Vector3(0, 0, r * BAY), 0.9, COL_CHARRED))


## Strebepfeiler vor der Seitenschiff-Wand (ein Ruecksprung, Fiale obenauf) mit zwei Strebeboegen zum
## Obergaden (Balken + gekruemmte Unterkante als Optik); am eingestuerzten Abschnitt nur ein Stumpf.
func _buttress(side: float, k: int) -> void:
	var z := bay_z(k)
	var x := side * (AISLE_X + BUTTRESS.y * 0.5)
	var lower := AISLE_H + 6.0
	if OPEN_BAYS.has(k - 1) and OPEN_BAYS.has(k):
		var h := lower * _rng.randf_range(0.3, 0.8)
		_solid.append(BoxCluster.box(Vector3(x, h * 0.5, z), Vector3(BUTTRESS.y, h, BUTTRESS.x), COL_CHARRED))
		return
	_solid.append(BoxCluster.box(Vector3(x, lower * 0.5, z), Vector3(BUTTRESS.y, lower, BUTTRESS.x), COL_PILLAR))
	var xu := side * (AISLE_X + BUTTRESS.y * 0.35)
	_solid.append(BoxCluster.box(Vector3(xu, (lower + BUTTRESS.z) * 0.5, z),
			Vector3(BUTTRESS.y * 0.7, BUTTRESS.z - lower, BUTTRESS.x * 0.85), COL_PILLAR))
	_pinnacle(Vector3(xu, BUTTRESS.z, z))
	if OPEN_BAYS.has(k - 1) or OPEN_BAYS.has(k):
		return
	for y: float in [FLYERS.x, FLYERS.y]:
		_flyer(Vector3(xu, y - 12.0, z), Vector3(side * (NAVE_X + WALL * 0.5), y, z))


## Strebebogen: tragender Balken oben, darunter die gekruemmte Bogenkante (Optik).
func _flyer(a: Vector3, b: Vector3) -> void:
	_solid.append(BoxCluster.beam(a, b, RIB * 1.2, COL_BEAM))
	var mid := (a + b) * 0.5 + Vector3.DOWN * 3.0
	_detail.append(BoxCluster.beam(a + Vector3.DOWN * 2.0, mid, RIB * 0.8, COL_BEAM))
	_detail.append(BoxCluster.beam(mid, b + Vector3.DOWN * 3.5, RIB * 0.8, COL_BEAM))


## Fiale: Schaft (Kollision) mit Spitze (Pyramide im MultiMesh).
func _pinnacle(base: Vector3) -> void:
	_solid.append(BoxCluster.box(base + Vector3.UP * 3.0, Vector3(PINNACLE.x * 1.6, 6.0, PINNACLE.x * 1.6), COL_PILLAR))
	_pinnacles.append(base + Vector3.UP * (6.0 + PINNACLE.y * 0.5))


# --- Querhaus, Chor -------------------------------------------------------------------
## Querhausarm: hohe Laengswaende mit Lanzetten, Wandpfeiler mit Gurtrippen quer, Stirnwand mit Portal,
## Rose und Giebel, Dach mit First entlang x. Der Ost-Arm (+x) ist eingestuerzt: Mauerreste, kein Dach.
func _transept_arm(side: float) -> void:
	var za := bay_z(CROSSING.x)
	var zb := bay_z(CROSSING.y)
	var open := side > 0.0
	var seg := (TRANSEPT_X - AISLE_X) * 0.5
	for i in 2:
		var xc := side * (AISLE_X + seg * (i + 0.5))
		for z: float in [za, zb]:
			if open and (i == 1 or z == za):
				_ruin(Vector3(xc, 0, z), Vector3.RIGHT, seg, 34.0 - i * 12.0)
			else:
				_window_panel(Vector3(xc, 0, z), Vector3.RIGHT, seg, Vector2(0, EAVE), Vector3(8, 50, 9), 2)
	for x: float in [AISLE_X, AISLE_X + seg]:
		for z: float in [za - WALL * 2.0, zb + WALL * 2.0]:
			var h := 30.0 if open else BUTTRESS.z
			_solid.append(BoxCluster.box(Vector3(side * x, h * 0.5, z), Vector3(BUTTRESS.x, h, BUTTRESS.y), COL_PILLAR))
		if not open:
			_arch(Vector3(side * x, PILLAR.y, za), Vector3(side * x, PILLAR.y, zb), VAULT_RISE, RIB, COL_BEAM, _solid)
	_transept_end(side, (za + zb) * 0.5, zb - za, open)
	if open:
		return
	var xm := side * (NAVE_X + TRANSEPT_X) * 0.5
	for z: float in [za - WALL, zb + WALL]:
		_solid.append(_slab(Vector3(xm, EAVE, z), Vector3(xm, RIDGE, (za + zb) * 0.5), TRANSEPT_X - NAVE_X, COL_ROOF))


## Stirnwand des Querhauses: Portal unten, Rose oben (der Giebel kommt in _build_spires); offen = Mauerrest.
func _transept_end(side: float, zc: float, width: float, open: bool) -> void:
	var c := Vector3(side * TRANSEPT_X, 0, zc)
	if open:
		_ruin(c, Vector3.BACK, width, 46.0)
		return
	_window_panel(c, Vector3.BACK, width, Vector2(0, 40), Vector3(0, 22, 9), 1)
	var r := TRANSEPT_ROSE.x
	_window_panel(c, Vector3.BACK, width, Vector2(40, EAVE + 4.0), Vector3(TRANSEPT_ROSE.y - r, TRANSEPT_ROSE.y + r, r * 2.0), 0, false)
	for z: float in [zc - width * 0.5, zc + width * 0.5]:
		_solid.append(BoxCluster.box(Vector3(side * (TRANSEPT_X + 2.0), BUTTRESS.z * 0.5, z),
				Vector3(TOWER_BUTTRESS, BUTTRESS.z, TOWER_BUTTRESS), COL_PILLAR))
		_pinnacle(Vector3(side * (TRANSEPT_X + 2.0), BUTTRESS.z, z))


## Chorhaupt: Pfeiler im Halbkreis mit Spitzboegen, Rippen zum Schlussstein (das Gewoelbe ist eingestuerzt,
## nur die Rippen stehen), Umgangsmauer mit Lanzetten, Strebepfeiler strahlenfoermig mit Strebeboegen.
func _apse() -> void:
	var c := Vector3(0, 0, -HALF_LEN)
	var crown := c + Vector3.UP * PILLAR.y
	var prev := Vector3.ZERO
	for i in APSE_PILLARS:
		var dir := _apse_dir(i)
		var p := c + dir * NAVE_X
		_pier(p, PILLAR.y, false)
		var top := p + Vector3.UP * PILLAR.y
		_arch(top, crown * 2.0 - top, VAULT_RISE, RIB, COL_BEAM, _solid, 3, 3)
		var out := c + dir * (AISLE_X + BUTTRESS.y * 0.5)
		_solid.append(BoxCluster.box(out + Vector3.UP * BUTTRESS.z * 0.5, Vector3(BUTTRESS.x, BUTTRESS.z, BUTTRESS.y), COL_PILLAR,
				Basis(Vector3.UP, atan2(dir.x, dir.z))))
		_pinnacle(out + Vector3.UP * BUTTRESS.z)
		_flyer(out + Vector3.UP * (FLYERS.y - 12.0), top - dir * WALL * 0.5)
		if i > 0:
			_arch(prev + Vector3.UP * ARCADE_SPRING, p + Vector3.UP * ARCADE_SPRING, prev.distance_to(p) * ARCH_RISE, RIB, COL_BEAM, _solid)
			var a := c + _apse_dir(i - 1) * AISLE_X
			var b := c + dir * AISLE_X
			_window_panel((a + b) * 0.5, (b - a).normalized(), a.distance_to(b) + WALL, Vector2(0, AISLE_H), AISLE_WINDOW, 1)
		prev = p


## Richtung des Chorpfeilers i (Halbkreis von +x ueber -z nach -x).
static func _apse_dir(i: int) -> Vector3:
	var a := PI * i / (APSE_PILLARS - 1)
	return Vector3(cos(a), 0, -sin(a))


## Vierungsturm: vom Ueberhang zerschlagen – vier verkohlte Eckpfeiler ungleicher Hoehe ueber dem First.
func _fleche() -> void:
	var p := Vector3(0, RIDGE - 10.0, transept_z())
	var off := FLECHE.x * 0.5 - 1.5
	_solid.append(BoxCluster.box(p + Vector3.UP * 3.0, Vector3(FLECHE.x, 6.0, FLECHE.x), COL_CHARRED))
	for c in BROKEN_STUBS:
		var h := (FLECHE.y - p.y) * c.y / 18.0
		var tilt := Basis(Vector3(c.z, 0, -c.x).normalized(), STUB_TILT)
		_solid.append(BoxCluster.box(p + Vector3(c.x * off, h * 0.5, c.z * off), Vector3(3.0, h, 3.0), COL_CHARRED, tilt))


# --- Fassade, Tuerme ------------------------------------------------------------------
## Fassade (Sueden, +z): Mittelteil zwischen den Tuermen mit Portal, Koenigsgalerie, Fensterrose und
## Giebel (in _build_spires); davor Archivolten und Wimperg des Portals.
func _facade() -> void:
	var c := Vector3(0, 0, HALF_LEN)
	var width := (TOWER.w - TOWER.x * 0.5) * 2.0
	_window_panel(c, Vector3.RIGHT, width, Vector2(0, GALLERY.x), Vector3(0, PORTAL.y, PORTAL.x), 1)
	_wall(c, Basis(), 0.0, width, GALLERY.x, GALLERY.y, COL_PILLAR, Vector3.RIGHT)
	_arcading(Vector3(0, GALLERY.x + 1.0, HALF_LEN + WALL), Vector3.RIGHT, width - 4.0, GALLERY.y - GALLERY.x - 2.0, 8)
	for i in 8:
		var x := (i + 0.5) / 8.0 * (width - 4.0) - (width - 4.0) * 0.5
		_detail.append(BoxCluster.box(Vector3(x, GALLERY.x + 4.5, HALF_LEN + WALL * 0.8), Vector3(1.6, 6.0, 1.2), COL_NICHE))
	_window_panel(c, Vector3.RIGHT, width, Vector2(GALLERY.y, FACADE_TOP), Vector3(ROSE.y - ROSE.x, ROSE.y + ROSE.x, ROSE.x * 2.0), 0, false)
	_portal_frame(Vector3(0, 0, HALF_LEN + WALL), PORTAL)


## Portal-Gewaende: drei gestaffelte Archivolten mit Saeulchen, darueber der Wimperg (Ziergiebel).
func _portal_frame(p: Vector3, size: Vector2) -> void:
	for i in 3:
		var half := size.x * 0.5 + i * 1.6
		var z := p + Vector3.BACK * (0.6 + i * 0.7)
		for s in SIDES:
			_detail.append(BoxCluster.box(z + Vector3(s * half, size.y * 0.5, 0), Vector3(1.0, size.y, 1.0), COL_BEAM))
		_arch(z + Vector3(-half, size.y, 0), z + Vector3(half, size.y, 0), half * 2.0 * ARCH_RISE, 1.0, COL_BEAM, _detail, 3)
	var base := size.y + size.x * ARCH_RISE + 4.0
	var tip := p + Vector3(0, base + size.x * 0.9, 2.5)
	for s in SIDES:
		_detail.append(BoxCluster.beam(p + Vector3(s * (size.x * 0.5 + 5.0), base, 2.5), tip, 1.2, COL_BEAM))
	_detail.append(BoxCluster.box(tip + Vector3.UP * 1.5, Vector3(1.2, 4.0, 1.2), COL_BEAM))


## Turm: Stufen aus vier Wandfeldern mit (Schall-)Lanzetten bzw. Seitenportal, Gesimse, Eckstreben mit
## Ruecksprung, Fialen auf den Ecken unter der Laterne; der Ost-Turm (+x) bricht verkohlt ab.
func _tower(side: float) -> void:
	var p := Vector3(side * TOWER.w, 0, HALF_LEN + TOWER.x * 0.5)
	var h := TOWER.y if side < 0.0 else BROKEN_TOWER_H
	var y := 0.0
	for t in TOWER_TIERS.size():
		var top := TOWER.y * TOWER_TIERS[t]
		var w := TOWER.x * (LANTERN if t == TOWER_TIERS.size() - 1 else 1.0)
		if h < top:
			for f in 4:
				_ruin(p + _face(f) * (w - WALL) * 0.5, _face(f).cross(Vector3.UP), w, h - y)
			_broken_stubs(p + Vector3.UP * y, w, h - y)
			break
		for f in 4:
			_window_panel(p + _face(f) * (w - WALL) * 0.5, _face(f).cross(Vector3.UP), w, Vector2(y, top), _tower_window(t, f, y, top), 2)
		_solid.append(BoxCluster.box(p + Vector3.UP * top, Vector3(w + 3.0, 1.6, w + 3.0), COL_BEAM))
		y = top
	_tower_buttresses(p, minf(h, TOWER.y * TOWER_TIERS[1]))
	if h >= TOWER.y:
		for sx in SIDES:
			for sz in SIDES:
				_pinnacle(p + Vector3(sx, 0, sz) * (TOWER.x * 0.5 - 1.0) + Vector3.UP * TOWER.y * TOWER_TIERS[1])


## Aussen-Normale der Turmseite f (0 = Sueden/Fassade).
static func _face(f: int) -> Vector3:
	return Vector3.BACK.rotated(Vector3.UP, f * PI * 0.5)


## Fenster der Turmstufe t (Bruestung, Kaempfer, Breite): unten Seitenportal vorn bzw. hohe Lanzette,
## darueber Schall-Lanzetten.
static func _tower_window(t: int, f: int, y0: float, y1: float) -> Vector3:
	if t == 0 and f == 0:
		return Vector3(0, SIDE_PORTAL.y, SIDE_PORTAL.x)
	var w := 6.0 if t == 0 else 11.0
	return Vector3(y0 + (y1 - y0) * 0.45 if t == 0 else y0 + 7.0, y1 - w * 0.6 - 4.0, w)


## Eckstreben: je Ecke zwei Pfeiler (quer zueinander), oben ein Ruecksprung.
func _tower_buttresses(p: Vector3, h: float) -> void:
	var half := TOWER.x * 0.5
	for sx in SIDES:
		for sz in SIDES:
			for step in 2:
				var d := TOWER_BUTTRESS * (1.0 - step * 0.4)
				var y0 := h * 0.55 * step
				var y1 := h * (0.55 + step * 0.45)
				var c := p + Vector3(sx * (half - 2.0), (y0 + y1) * 0.5, sz * (half - 2.0))
				_solid.append(BoxCluster.box(c + Vector3(sx * (2.0 + d * 0.5), 0, 0), Vector3(d, y1 - y0, 3.5), COL_PILLAR))
				_solid.append(BoxCluster.box(c + Vector3(0, 0, sz * (2.0 + d * 0.5)), Vector3(3.5, y1 - y0, d), COL_PILLAR))


## Eckpfeiler der Bruchstufe ab base, ungleich hoch ueber die Bruchhoehe hinaus und leicht verkippt:
## keine glatte Schnittflaeche.
func _broken_stubs(base: Vector3, width: float, height: float) -> void:
	for c in BROKEN_STUBS:
		var h := height + c.y
		var tilt := Basis(Vector3(c.z, 0, -c.x).normalized(), STUB_TILT * c.y / 18.0)
		_solid.append(BoxCluster.box(base + Vector3(c.x * width * 0.36, h * 0.5, c.z * width * 0.36),
				Vector3(width * 0.28, h, width * 0.28), COL_CHARRED, tilt))


# --- Bauteile ---------------------------------------------------------------------------
## Wandfeld (Staerke WALL, Mitte c am Boden, laeuft entlang along) mit Fenster win (Bruestung, Kaempfer,
## Breite): Bruestung, Gewaende, Spitze in zwei Stufen ausgespart, Sturz bis h.y; Masswerk nur Optik.
## pointed = false: rechteckige Oeffnung (fuer eine Rose).
func _window_panel(c: Vector3, along: Vector3, width: float, h: Vector2, win: Vector3, lights: int, pointed := true) -> void:
	var rot := Basis(Vector3.UP, atan2(along.x, along.z))
	var rise := win.z * 0.6 if pointed else 0.0
	var jamb := (width - win.z) * 0.5
	_wall(c, rot, 0.0, width, h.x, win.x)
	for s in SIDES:
		_wall(c, rot, s * (win.z + jamb) * 0.5, jamb, win.x, h.y)
		for i in (2 if pointed else 0):
			var w := win.z * (i + 1) / 6.0
			_wall(c, rot, s * (win.z - w) * 0.5, w, win.y + rise * i * 0.5, win.y + rise * (i + 1) * 0.5)
	_wall(c, rot, 0.0, win.z, win.y + rise, h.y)
	if pointed:
		_tracery(c + Vector3.UP * win.y - along * win.z * 0.5, along, win.z, rise, lights, win.y - win.x)


## Wandstueck (Kollision) im Wandfeld: Versatz entlang der Wand, Hoehe y0..y1.
func _wall(c: Vector3, rot: Basis, offset: float, length: float, y0: float, y1: float, tint := COL_PILLAR, along := Vector3.ZERO) -> void:
	if y1 - y0 < 0.1 or length < 0.1:
		return
	if along != Vector3.ZERO:
		rot = Basis(Vector3.UP, atan2(along.x, along.z))
	_solid.append(BoxCluster.box(c + rot * Vector3(0, (y0 + y1) * 0.5, offset), Vector3(WALL, y1 - y0, length), tint, rot))


## Masswerk: Spitzbogen-Rahmen, Pfosten und Teilboegen der Lanzetten (nur Optik).
func _tracery(a: Vector3, along: Vector3, w: float, rise: float, lights: int, h: float) -> void:
	_arch(a, a + along * w, rise, MULLION * 1.4, COL_BEAM, _detail, 2)
	if lights < 2:
		return
	for i in lights:
		var l := a + along * w * i / lights
		_arch(l, l + along * w / lights, rise * 0.5, MULLION, COL_BEAM, _detail, 1)
		if i > 0:
			_detail.append(BoxCluster.box(l + Vector3.UP * (rise * 0.25 - h * 0.5), Vector3(MULLION, h + rise * 0.5, MULLION), COL_BEAM))


## Laufgang/Blendarkaden: n kleine Spitzboegen auf Saeulchen (nur Optik).
func _arcading(base: Vector3, along: Vector3, width: float, h: float, n: int) -> void:
	var step := width / n
	for i in n + 1:
		var p := base + along * (i * step - width * 0.5)
		_detail.append(BoxCluster.box(p + Vector3.UP * h * 0.35, Vector3(MULLION, h * 0.7, MULLION), COL_BEAM))
		if i < n:
			_arch(p + Vector3.UP * h * 0.7, p + along * step + Vector3.UP * h * 0.7, h * 0.3, MULLION, COL_BEAM, _detail, 1)


## Mauerrest: ungleich hohe, leicht verkippte Bloecke, teils verkohlt – keine glatte Bruchkante.
func _ruin(c: Vector3, along: Vector3, width: float, max_h: float) -> void:
	var rot := Basis(Vector3.UP, atan2(along.x, along.z))
	for i in 4:
		var h := max_h * _rng.randf_range(0.25, 1.0)
		var off := (i + 0.5) / 4.0 * width - width * 0.5
		var tilt := Basis(Vector3.FORWARD, _rng.randf_range(-0.06, 0.06))
		var tint := COL_CHARRED if _rng.randf() < 0.3 else COL_PILLAR
		_solid.append(BoxCluster.box(c + rot * Vector3(0, h * 0.5, off), Vector3(WALL, h, width / 4.0 + 0.3), tint, rot * tilt))


## Spitzbogen von a nach b (gleiche Hoehe) aus zwei Kreisboegen (Mittelpunkte auf der Kaempferlinie),
## je Seite segs Balken; count > 0 = nur so viele Balken ab a (Stumpf bzw. halbe Rippe).
func _arch(a: Vector3, b: Vector3, rise: float, thick: float, tint: Color, list: Array[Dictionary], segs := 3, count := 0) -> void:
	var pts := _arch_points(a, b, rise, segs)
	for i in (count if count > 0 else pts.size() - 1):
		list.append(BoxCluster.beam(pts[i], pts[i + 1], thick, tint))


static func _arch_points(a: Vector3, b: Vector3, rise: float, segs: int) -> PackedVector3Array:
	var half := a.distance_to(b) * 0.5
	var r := (half * half + rise * rise) / (2.0 * half)
	var top := acos((r - half) / r)
	var dir := (b - a).normalized()
	var out := PackedVector3Array()
	for i in segs * 2 + 1:
		var t := float(i) / segs
		var ang := top * (t if t <= 1.0 else 2.0 - t)
		var s := (r - half) - r * cos(ang)
		out.append((a + b) * 0.5 + dir * (s if t <= 1.0 else -s) + Vector3.UP * r * sin(ang))
	return out


## Platte von a nach b (Dachflaeche), Breite width quer dazu (waagrecht).
static func _slab(a: Vector3, b: Vector3, width: float, tint: Color) -> Dictionary:
	var x := (b - a).normalized()
	var z := Vector3.UP.cross(Vector3(x.x, 0, x.z)).normalized()
	return BoxCluster.box((a + b) * 0.5, Vector3(a.distance_to(b) + 1.0, ROOF_THICK, width), tint, Basis(x, z.cross(x), z))


# --- Geroell, Helme, Rosen --------------------------------------------------------------
## Umgestuerzte Pfeilertrommeln (achteckig, liegend) und abgestuerzte Rippenstuecke im eingestuerzten Abschnitt.
func _fallen_drums() -> void:
	var z0 := bay_z(OPEN_BAYS[0])
	var z1 := bay_z(OPEN_BAYS[-1] + 1)
	for i in DRUMS:
		var p := Vector3(_rng.randf_range(-AISLE_X + 6.0, AISLE_X - 6.0), PILLAR.x * 0.5, _rng.randf_range(z0, z1))
		var lie := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5)
		var size := Vector3(PILLAR.x, _rng.randf_range(4.0, 9.0), PILLAR.x)
		_solid.append(BoxCluster.box(p, size, COL_PILLAR, lie))
		_solid.append(BoxCluster.box(p, size, COL_PILLAR, lie * Basis(Vector3.UP, PI * 0.25)))
		var rib := p + Vector3(_rng.randf_range(-8.0, 8.0), 0, _rng.randf_range(-6.0, 6.0))
		_solid.append(BoxCluster.beam(rib, rib + Vector3(_rng.randf_range(-6.0, 6.0), 3.0, _rng.randf_range(4.0, 9.0)), RIB, COL_CHARRED))


## Giebel (Fassade, West-Querhaus) und West-Helm mit Kollision; Krabben am Helm und Fialen-Spitzen nur Optik.
func _build_spires() -> void:
	var gable := PrismMesh.new()
	gable.size = Vector3((NAVE_X + WALL) * 2.0 + 4.0, RIDGE + 8.0 - FACADE_TOP, WALL * 2.0)
	_add_solid("Gable", gable, Vector3(0, (FACADE_TOP + RIDGE + 8.0) * 0.5, HALF_LEN))
	var side_gable := PrismMesh.new()
	side_gable.size = Vector3(bay_z(CROSSING.y) - bay_z(CROSSING.x), RIDGE + 4.0 - EAVE - 4.0, WALL * 2.0)
	_add_solid("TranseptGable", side_gable, Vector3(-TRANSEPT_X, (EAVE + 4.0 + RIDGE + 4.0) * 0.5, transept_z()),
			Basis(Vector3.UP, PI * 0.5))
	var spire := Vector3(-TOWER.w, TOWER.y + TOWER.z * 0.5, HALF_LEN + TOWER.x * 0.5)
	var radius := TOWER.x * LANTERN * 0.5
	_add_solid("WestSpire", _cone(radius, TOWER.z, 8), spire)
	var crockets: Array[Dictionary] = []
	for e in 8:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, TAU * e / 8.0)
		for j in range(1, CROCKETS + 1):
			var t := float(j) / (CROCKETS + 1)
			crockets.append(BoxCluster.box(spire + Vector3.UP * TOWER.z * (t - 0.5) + dir * radius * (1.0 - t),
					Vector3.ONE * CROCKET, COL_BEAM, Basis(Vector3.UP, TAU * e / 8.0)))
	add_child(BoxCluster.mesh("Crockets", crockets, BASE_COLOR))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _cone(PINNACLE.x, PINNACLE.y, 4)
	mm.instance_count = _pinnacles.size()
	for i in _pinnacles.size():
		mm.set_instance_transform(i, Transform3D(Basis(), _pinnacles[i]))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Pinnacles"
	mmi.multimesh = mm
	mmi.material_override = BoxCluster.stone_material(BASE_COLOR)
	add_child(mmi)


## Massiver Baukoerper (Mesh + konvexe Kollision) mit Mitte pos.
func _add_solid(solid_name: String, mesh: Mesh, pos: Vector3, basis := Basis()) -> void:
	var mi := MeshInstance3D.new()
	mi.name = solid_name
	mi.mesh = mesh
	mi.transform = Transform3D(basis, pos)
	mi.material_override = BoxCluster.stone_material(BASE_COLOR)
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = solid_name + "Body"
	body.transform = Transform3D(basis, pos)
	var col := CollisionShape3D.new()
	col.shape = mesh.create_convex_shape()
	body.add_child(col)
	add_child(body)


## Spitzer Helm mit sides Kanten (Fiale: 4, Turmhelm: 8).
static func _cone(radius: float, height: float, sides: int) -> CylinderMesh:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = radius
	cone.height = height
	cone.radial_segments = sides
	cone.rings = 1
	return cone


## Fensterrose: gedaempft leuchtendes Glas (kuehles Licht – Akzent) im Steinring; Masswerk aus Speichen
## und Innenring teilt das Glas in Felder. yaw dreht sie in die Wand (0 = Fassade nach +z).
func _build_rose(pos: Vector3, radius: float, yaw: float) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.4
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.08, 0.07, 0.06)
	glass.emission_enabled = true
	glass.emission = ROSE_GLASS
	glass.emission_energy_multiplier = GLASS_ENERGY
	disc.material = glass
	var face := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5)
	var parts := {"Glass": disc, "Ring": _ring(radius + 0.5, 1.0), "Hub": _ring(radius * ROSE_HUB, TRACERY * 0.5)}
	for part: String in parts:
		var mi := MeshInstance3D.new()
		mi.name = "Rose%s%d" % [part, int(absf(yaw) > 0.1)]
		mi.mesh = parts[part]
		mi.transform = Transform3D(face, pos)
		if part != "Glass":
			mi.material_override = BoxCluster.stone_material(BASE_COLOR)
		add_child(mi)
	for i in ROSE_SPOKES:
		var dir := Basis(Vector3.UP, yaw) * Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / ROSE_SPOKES)
		_detail.append(BoxCluster.beam(pos + dir * radius * ROSE_HUB, pos + dir * radius, TRACERY, COL_BEAM))


static func _ring(radius: float, half_width: float) -> TorusMesh:
	var ring := TorusMesh.new()
	ring.inner_radius = radius - half_width
	ring.outer_radius = radius + half_width
	return ring


## Geroell im eingestuerzten Abschnitt: Findlinge (ein Mesh, ein MultiMesh, Kugel-Kollision).
func _build_rubble() -> void:
	var mesh := OrganicMesh.boulder(1.0, 0.35, 3, Color(0.9, 0.88, 0.85))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = RUBBLE
	var body := StaticBody3D.new()
	body.name = "RubbleBody"
	add_child(body)
	var z0 := bay_z(OPEN_BAYS[0]) - 4.0
	var z1 := bay_z(OPEN_BAYS[-1] + 1)
	for i in RUBBLE:
		var s := _rng.randf_range(2.0, 7.0)
		var p := Vector3(_rng.randf_range(-AISLE_X - 6.0, AISLE_X + 10.0), s * 0.3, _rng.randf_range(z0, z1))
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), p))
		var shape := SphereShape3D.new()
		shape.radius = s * 0.85
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = p
		body.add_child(col)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Rubble"
	mmi.multimesh = mm
	mmi.material_override = BoxCluster.stone_material(BASE_COLOR)
	add_child(mmi)
