class_name Cathedral
extends Node3D
## Die Kathedrale – genau EINMAL in der Welt (Peninsula.CATHEDRAL_SITE), monumental: der Guardian ist darin
## winzig. Lokal: Ursprung = Mitte des Schiffs am Boden, Portal nach +z (Sueden), Apsis nach -z.
## Gebaut wie eine echte gotische Kirche, aber teils eingestuerzt und angesengt – mit tragenden Teilen
## fuer Grapple und Schwung: Pfeilerreihen mit Spitzboegen (Hangelkanten), Gewoelberippen quer ueber das
## Schiff, Obergaden mit Fensteroeffnungen, Seitenschiffe mit Lanzettoeffnungen, Strebepfeiler mit
## Strebeboegen und Fialen aussen, Steildach (abgebrannte Joche nur noch als verkohlte Sparren), Fassade
## mit Portal, Fensterrose und Giebel, zwei Tuerme (einer eingestuerzt), Vierungsturm, offene Apsis,
## eingestuerzter Nordost-Abschnitt mit Geroell.
## Mauerwerk = ein StaticBody3D + ein MultiMesh (BoxCluster); Helme/Fialen als Pyramiden.

## Schiff: halbe Laenge, Joch, Pfeilerreihen bei +-NAVE_X, Pfeiler (Kante, Hoehe), Arkaden-Kaempfer, Stich.
const HALF_LEN := 90.0
const BAY := 15.0
const NAVE_X := 15.0
const PILLAR := Vector2(4.5, 50)
const ARCADE_SPRING := 24.0
const ARCH_RISE := 0.55
const BEAM := 2.5
## Obergaden (Wandstaerke, Fensterbreite), Gewoelbe-Scheitel ueber dem Kaempfer.
const WALL := 2.0
const CLERESTORY_WINDOW := 6.0
const VAULT_RISE := 12.0
## Seitenschiff: Aussenwand bei +-AISLE_X, Hoehe, Fenster (Bruestung, Sturz, Breite).
const AISLE_X := 30.0
const AISLE_H := 26.0
const AISLE_WINDOW := Vector3(5, 20, 8)
## Strebewerk: Pfeiler (Breite, Hoehe, Tiefe), Strebebogen-Ziel am Obergaden.
const BUTTRESS := Vector3(6, 34, 4)
const FLYER_TOP := 46.0
## Dach: Traufe = Pfeilerhoehe, First, Plattenstaerke; abgebrannte Joche (nur Sparren).
const RIDGE := 80.0
const ROOF_THICK := 1.2
const BURNED_BAYS: Array[int] = [2, 3, 4, 8]
## Eingestuerzt: diese Joche der Ostseite (Pfeiler gebrochen, Wand und Dach fehlen, Geroell).
const RUINED_BAYS: Array[int] = [1, 2, 3]
## Fassade: Portal (Breite, Hoehe), Fensterrose (Radius, Hoehe), Tuerme (Kante, Hoehe, Helm, Lage x).
const PORTAL := Vector2(14, 30)
const ROSE := Vector2(9, 40)
const TOWER := Vector4(16, 105, 55, 24)
const BROKEN_TOWER_H := 82.0
## Gebrochener Turm: Mauerreste an den Ecken (x/z = Ecke, y = Hoehe in m), verkippt um STUB_TILT (rad).
const BROKEN_STUBS: PackedVector3Array = [Vector3(-1, 11, -1), Vector3(1, 4, -1), Vector3(1, 15, 1), Vector3(-1, 7, 1)]
const STUB_TILT := 0.12
## Turmstufen (Breitenanteil, Hoehenanteil der Oberkante) mit Gliederung: Eckpfeiler (Kante, Hoehenanteil
## der untersten Stufe), Gesims auf jedem Ruecksprung (Ueberstand, Hoehe), Schall-Lanzetten als dunkle
## Nischen (Breite, Hoehe; zwei je Seite der mittleren Stufe).
const TOWER_TIERS: PackedVector2Array = [Vector2(1.0, 0.57), Vector2(0.8, 0.9), Vector2(0.62, 1.0)]
const TOWER_PIER := Vector2(3.5, 0.92)
const CORNICE := Vector2(1.6, 1.2)
const LANCET := Vector2(2.2, 13.0)
const COL_NICHE := Color(0.16, 0.15, 0.17)
## Masswerk der Fensterrose: Speichen, Innenring (Anteil des Radius), Staerke (m).
const ROSE_SPOKES := 12
const ROSE_HUB := 0.3
const TRACERY := 0.8
## Vierungsturm ueber dem First (z, Kante, Hoehe des Schafts, Helm).
const FLECHE := Vector4(-30, 6, 92, 34)
const APSE_PILLARS := 7

const COL_PILLAR := Color(1.15, 1.15, 1.2)
const COL_BEAM := Color(0.95, 0.9, 0.85)
const COL_ROOF := Color(0.6, 0.62, 0.68)
const COL_CHARRED := Color(0.45, 0.4, 0.38)
const BASE_COLOR := Color(0.42, 0.41, 0.43)
const ROSE_GLASS := Color(0.55, 0.6, 1.0)
const GLASS_ENERGY := 1.6
const RUBBLE := 14


func _ready() -> void:
	var boxes: Array[Dictionary] = [BoxCluster.box(Vector3(0, 0, -HALF_LEN * 0.15),
			Vector3(AISLE_X * 2.0, 0.4, HALF_LEN * 2.3), COL_BEAM)]
	boxes.append_array(_nave_boxes())
	boxes.append_array(_aisle_boxes())
	boxes.append_array(_roof_boxes())
	boxes.append_array(_facade_boxes())
	boxes.append_array(_apse_boxes())
	BoxCluster.add(self, "Masonry", boxes, BASE_COLOR)
	_build_spires()
	_build_facade_detail()
	_build_rose()
	_build_rubble()


## z des Pfeilers k (1 .. 11) bzw. der Jochmitte k + 0.5.
static func bay_z(k: float) -> float:
	return -HALF_LEN + k * BAY


static func _ruined(side: float, k: int) -> bool:
	return side > 0.0 and RUINED_BAYS.has(k)


## Pfeilerreihen, Arkaden-Spitzboegen zwischen ihnen, Obergaden mit Fenstern, Gewoelberippen quer.
func _nave_boxes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := int(HALF_LEN * 2.0 / BAY)
	for k in range(1, n):
		var z := bay_z(k)
		for side: float in [-1.0, 1.0]:
			var x := side * NAVE_X
			var broken := _ruined(side, k)
			var h := PILLAR.y * (0.3 if broken else 1.0)
			out.append(BoxCluster.box(Vector3(x, h * 0.5, z), Vector3(PILLAR.x, h, PILLAR.x), COL_CHARRED if broken else COL_PILLAR))
			if broken or k == n - 1 or _ruined(side, k + 1):
				continue
			out.append_array(_pointed_arch(Vector3(x, ARCADE_SPRING, z), Vector3(x, ARCADE_SPRING, z + BAY), BAY * ARCH_RISE))
			out.append_array(_clerestory(x, z + BAY * 0.5))
		if not _ruined(1.0, k):
			out.append_array(_pointed_arch(Vector3(-NAVE_X, PILLAR.y, z), Vector3(NAVE_X, PILLAR.y, z), VAULT_RISE))
	return out


## Obergaden ueber einem Joch: Bruestung ueber dem Bogen, Fensterpfosten, Sturz bis zur Traufe.
static func _clerestory(x: float, zc: float) -> Array[Dictionary]:
	var top := ARCADE_SPRING + BAY * ARCH_RISE
	var jamb := (BAY - PILLAR.x - CLERESTORY_WINDOW) * 0.5
	var out: Array[Dictionary] = [
		BoxCluster.box(Vector3(x, top + 2.0, zc), Vector3(WALL, 4.0, BAY - PILLAR.x), COL_PILLAR),
		BoxCluster.box(Vector3(x, PILLAR.y - 2.0, zc), Vector3(WALL, 4.0, BAY - PILLAR.x), COL_PILLAR),
	]
	for s: float in [-1.0, 1.0]:
		var z := zc + s * (CLERESTORY_WINDOW + jamb) * 0.5
		out.append(BoxCluster.box(Vector3(x, (top + PILLAR.y) * 0.5, z), Vector3(WALL, PILLAR.y - top - 8.0, jamb), COL_PILLAR))
	return out


## Seitenschiff-Aussenwand je Joch (Bruestung, Pfosten, Sturz), Strebepfeiler mit Strebebogen, Pultdach.
func _aisle_boxes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := int(HALF_LEN * 2.0 / BAY)
	for k in n:
		var zc := bay_z(k + 0.5)
		for side: float in [-1.0, 1.0]:
			var x := side * AISLE_X
			if _ruined(side, k) or _ruined(side, k + 1):
				continue
			var jamb := (BAY - AISLE_WINDOW.z) * 0.5
			out.append(BoxCluster.box(Vector3(x, AISLE_WINDOW.x * 0.5, zc), Vector3(WALL, AISLE_WINDOW.x, BAY), COL_PILLAR))
			out.append(BoxCluster.box(Vector3(x, (AISLE_WINDOW.y + AISLE_H) * 0.5, zc), Vector3(WALL, AISLE_H - AISLE_WINDOW.y, BAY), COL_PILLAR))
			for s: float in [-1.0, 1.0]:
				out.append(BoxCluster.box(Vector3(x, (AISLE_WINDOW.x + AISLE_WINDOW.y) * 0.5, zc + s * (BAY - jamb) * 0.5),
						Vector3(WALL, AISLE_WINDOW.y - AISLE_WINDOW.x, jamb), COL_PILLAR))
			out.append(_slab(Vector3(x, AISLE_H, zc), Vector3(side * NAVE_X, ARCADE_SPRING + BAY * ARCH_RISE + 2.0, zc), BAY, COL_ROOF))
			if k == 0:
				continue
			var z := bay_z(k)
			var bx := side * (AISLE_X + BUTTRESS.x * 0.5)
			out.append(BoxCluster.box(Vector3(bx, BUTTRESS.y * 0.5, z), Vector3(BUTTRESS.x, BUTTRESS.y, BUTTRESS.z), COL_PILLAR))
			out.append(BoxCluster.beam(Vector3(bx, BUTTRESS.y - 1.0, z), Vector3(side * (NAVE_X + WALL), FLYER_TOP, z), BEAM, COL_BEAM))
	return out


## Steildach je Joch und Seite; abgebrannte Joche nur als verkohlte Sparren, eingestuerzte fehlen.
func _roof_boxes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := int(HALF_LEN * 2.0 / BAY)
	for k in n:
		var zc := bay_z(k + 0.5)
		if _ruined(1.0, k) or _ruined(1.0, k + 1):
			continue
		for side: float in [-1.0, 1.0]:
			var eave := Vector3(side * (NAVE_X + WALL), PILLAR.y, zc)
			var ridge := Vector3(0, RIDGE, zc)
			if not BURNED_BAYS.has(k):
				out.append(_slab(eave, ridge, BAY + 0.4, COL_ROOF))
				continue
			for r: float in [-0.35, 0.0, 0.35]:
				out.append(BoxCluster.beam(eave + Vector3(0, 0, r * BAY), ridge + Vector3(0, 0, r * BAY), 0.9, COL_CHARRED))
	return out


## Fassade: Wand mit Portal, zwei Tuerme (Ost-Turm eingestuerzt); der Giebel ist ein Prisma (_build_spires).
func _facade_boxes() -> Array[Dictionary]:
	var z := HALF_LEN
	var side_w := AISLE_X - PORTAL.x * 0.5
	var out: Array[Dictionary] = [
		BoxCluster.box(Vector3(0, (PORTAL.y + PILLAR.y) * 0.5, z), Vector3(PORTAL.x, PILLAR.y - PORTAL.y, WALL * 2.0), COL_PILLAR),
	]
	for s: float in [-1.0, 1.0]:
		out.append(BoxCluster.box(Vector3(s * (PORTAL.x * 0.5 + side_w * 0.5), PILLAR.y * 0.5, z),
				Vector3(side_w, PILLAR.y, WALL * 2.0), COL_PILLAR))
	for s: float in [-1.0, 1.0]:
		out.append_array(_tower(_tower_base(s), _tower_height(s)))
	return out


## Fassaden-Schmuck ohne Kollision (ein MultiMesh): Schall-Lanzetten der Tuerme.
func _build_facade_detail() -> void:
	var boxes: Array[Dictionary] = []
	for s: float in [-1.0, 1.0]:
		boxes.append_array(_tower_lancets(_tower_base(s), _tower_height(s)))
	add_child(BoxCluster.mesh("FacadeDetail", boxes, BASE_COLOR))


static func _tower_base(side: float) -> Vector3:
	return Vector3(side * TOWER.w, 0, HALF_LEN + TOWER.x * 0.4)


## Der Ost-Turm (+x) ist eingestuerzt.
static func _tower_height(side: float) -> float:
	return BROKEN_TOWER_H if side > 0.0 else TOWER.y


## Turm mit zwei Ruecksprüngen (Gesims auf jeder Stufe, Eckpfeiler unten); gebrochene Tuerme enden verkohlt.
static func _tower(p: Vector3, h: float) -> Array[Dictionary]:
	var out := _tower_piers(p, TOWER.y * TOWER_TIERS[0].y * TOWER_PIER.y)
	var y := 0.0
	for t in TOWER_TIERS:
		var top := minf(TOWER.y * t.y, h)
		if top <= y:
			break
		var width := TOWER.x * t.x
		var broken := h < TOWER.y and top >= h
		out.append(BoxCluster.box(p + Vector3.UP * (y + top) * 0.5, Vector3(width, top - y, width),
				COL_CHARRED if broken else COL_PILLAR))
		if broken:
			out.append_array(_broken_stubs(p + Vector3.UP * top, width))
		else:
			var ledge := width + CORNICE.x
			out.append(BoxCluster.box(p + Vector3.UP * top, Vector3(ledge, CORNICE.y, ledge), COL_BEAM))
		y = top
	return out


## Eckpfeiler der untersten Turmstufe: gliedern den Block und geben Kanten zum Hangeln.
static func _tower_piers(p: Vector3, h: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var off := (TOWER.x - TOWER_PIER.x) * 0.5 + 1.0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			out.append(BoxCluster.box(p + Vector3(sx * off, h * 0.5, sz * off),
					Vector3(TOWER_PIER.x, h, TOWER_PIER.x), COL_PILLAR))
	return out


## Schall-Lanzetten der mittleren Stufe: zwei dunkle Nischen je Seite, oben spitz (auf die Kante
## gestellte Box) – nur Optik; im gebrochenen Turm fehlen sie, wenn die Stufe nicht mehr reicht.
static func _tower_lancets(p: Vector3, h: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var mid := TOWER.y * (TOWER_TIERS[0].y + TOWER_TIERS[1].y) * 0.5
	if mid + LANCET.y > h:
		return out
	var half := TOWER.x * TOWER_TIERS[1].x * 0.5
	var point := Basis(Vector3.BACK, PI * 0.25)
	for side in 4:
		var face := Basis(Vector3.UP, side * PI * 0.5)
		for s: float in [-1.0, 1.0]:
			var at := p + Vector3.UP * mid + face * Vector3(s * half * 0.36, 0, half)
			out.append(BoxCluster.box(at, Vector3(LANCET.x, LANCET.y, 0.4), COL_NICHE, face))
			out.append(BoxCluster.box(at + Vector3.UP * LANCET.y * 0.5, Vector3(LANCET.x * 0.71, LANCET.x * 0.71, 0.4),
					COL_NICHE, face * point))
	return out


## Ungleich hohe, verkippte Mauerreste auf der Bruchkante: keine glatte Schnittflaeche.
static func _broken_stubs(top: Vector3, width: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in BROKEN_STUBS:
		var size := Vector3(width * 0.32, c.y, width * 0.32)
		var tilt := Basis(Vector3(c.z, 0, -c.x).normalized(), STUB_TILT)
		var at := top + Vector3(c.x * width * 0.34, c.y * 0.5, c.z * width * 0.34)
		out.append(BoxCluster.box(at, size, COL_CHARRED, tilt))
	return out


## Offene Apsis: Pfeilerhalbkreis mit Spitzboegen, Umgangsmauer (Dach eingestuerzt).
func _apse_boxes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c := Vector3(0, 0, -HALF_LEN)
	var prev := Vector3.ZERO
	for i in APSE_PILLARS:
		var a := PI * i / (APSE_PILLARS - 1)
		var p := c + Vector3(cos(a) * NAVE_X, 0, -sin(a) * NAVE_X)
		out.append(BoxCluster.box(p + Vector3.UP * PILLAR.y * 0.4, Vector3(PILLAR.x, PILLAR.y * 0.8, PILLAR.x), COL_PILLAR))
		var w := c + Vector3(cos(a) * AISLE_X, 0, -sin(a) * AISLE_X)
		out.append(BoxCluster.box(w + Vector3.UP * AISLE_H * 0.5, Vector3(WALL, AISLE_H, AISLE_X * PI / (APSE_PILLARS - 1)),
				COL_PILLAR, Basis(Vector3.UP, -a)))
		if i > 0:
			out.append_array(_pointed_arch(prev + Vector3.UP * ARCADE_SPRING, p + Vector3.UP * ARCADE_SPRING, BAY * ARCH_RISE))
		prev = p
	return out


## Spitzbogen von a nach b (gleiche Hoehe): zwei Balken bis zum Scheitel (Hangel- und Grapple-Kanten).
static func _pointed_arch(a: Vector3, b: Vector3, rise: float) -> Array[Dictionary]:
	var apex := (a + b) * 0.5 + Vector3.UP * rise
	var out: Array[Dictionary] = [BoxCluster.beam(a, apex, BEAM, COL_BEAM), BoxCluster.beam(apex, b, BEAM, COL_BEAM)]
	return out


## Dachplatte von der Traufe a zum First b, Breite width entlang z.
static func _slab(a: Vector3, b: Vector3, width: float, tint: Color) -> Dictionary:
	var d := b - a
	var basis := Basis(Vector3.BACK, atan2(d.y, d.x))
	return BoxCluster.box((a + b) * 0.5, Vector3(d.length() + 1.0, ROOF_THICK, width), tint, basis)


## Giebel ueber dem Portal, Turmhelme (West-Turm, Vierung) mit Kollision, Fialen auf den Strebepfeilern
## (nur Optik, ein MultiMesh).
func _build_spires() -> void:
	var gable := PrismMesh.new()
	gable.size = Vector3((NAVE_X + WALL) * 2.0, RIDGE - PILLAR.y, WALL * 2.0)
	_add_solid("Gable", gable, Vector3(0, (PILLAR.y + RIDGE) * 0.5, HALF_LEN))
	var west := Vector3(-TOWER.w, TOWER.y, HALF_LEN + TOWER.x * 0.4)
	_add_solid("WestSpire", _pyramid(TOWER.x * 0.31 * sqrt(2.0), TOWER.z), west + Vector3.UP * TOWER.z * 0.5)
	_add_solid("FlecheSpire", _pyramid(FLECHE.y * 0.5 * sqrt(2.0), FLECHE.w), Vector3(0, FLECHE.z + FLECHE.w * 0.5, FLECHE.x))
	var shaft := BoxCluster.box(Vector3(0, (RIDGE - 4.0 + FLECHE.z) * 0.5, FLECHE.x),
			Vector3(FLECHE.y, FLECHE.z - RIDGE + 4.0, FLECHE.y), COL_PILLAR)
	BoxCluster.add(self, "Fleche", [shaft], BASE_COLOR)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _pyramid(1.6, 7.0)
	var tops: Array[Vector3] = []
	for k in range(1, int(HALF_LEN * 2.0 / BAY)):
		for side: float in [-1.0, 1.0]:
			if not _ruined(side, k):
				tops.append(Vector3(side * (AISLE_X + BUTTRESS.x * 0.5), BUTTRESS.y + 3.5, bay_z(k)))
	mm.instance_count = tops.size()
	for i in tops.size():
		mm.set_instance_transform(i, Transform3D(Basis(), tops[i]))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Pinnacles"
	mmi.multimesh = mm
	mmi.material_override = BoxCluster.stone_material(BASE_COLOR)
	add_child(mmi)


## Massiver Baukoerper (Mesh + konvexe Kollision) mit Mitte pos.
func _add_solid(solid_name: String, mesh: Mesh, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = solid_name
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = BoxCluster.stone_material(BASE_COLOR)
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = solid_name + "Body"
	body.position = pos
	var col := CollisionShape3D.new()
	col.shape = mesh.create_convex_shape()
	body.add_child(col)
	add_child(body)


## Vierseitige Pyramide (Helm), Kanten an x/z ausgerichtet.
static func _pyramid(radius: float, height: float) -> ArrayMesh:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.0
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 4
	cyl.rings = 1
	var arrays := cyl.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var turn := Basis(Vector3.UP, PI * 0.25)
	for i in verts.size():
		verts[i] = turn * verts[i]
		normals[i] = turn * normals[i]
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Fensterrose ueber dem Portal: gedaempft leuchtendes Glas (kuehles Licht – Akzent) im Steinring;
## Masswerk aus Speichen und Innenring teilt das Glas in Felder.
func _build_rose() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = ROSE.x
	disc.bottom_radius = ROSE.x
	disc.height = 0.4
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.08, 0.07, 0.06)
	glass.emission_enabled = true
	glass.emission = ROSE_GLASS
	glass.emission_energy_multiplier = GLASS_ENERGY
	disc.material = glass
	var pos := Vector3(0, ROSE.y, HALF_LEN + WALL + 0.1)
	var parts := {"RoseWindow": disc, "RoseRing": _ring(ROSE.x + 0.5, 1.0), "RoseHub": _ring(ROSE.x * ROSE_HUB, TRACERY * 0.5)}
	for part: String in parts:
		var mi := MeshInstance3D.new()
		mi.name = part
		mi.mesh = parts[part]
		mi.position = pos
		mi.rotation.x = PI * 0.5
		if part != "RoseWindow":
			mi.material_override = BoxCluster.stone_material(BASE_COLOR)
		add_child(mi)
	var spokes: Array[Dictionary] = []
	for i in ROSE_SPOKES:
		var dir := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / ROSE_SPOKES)
		spokes.append(BoxCluster.beam(pos + dir * ROSE.x * ROSE_HUB, pos + dir * ROSE.x, TRACERY, COL_BEAM))
	add_child(BoxCluster.mesh("RoseTracery", spokes, BASE_COLOR))


static func _ring(radius: float, half_width: float) -> TorusMesh:
	var ring := TorusMesh.new()
	ring.inner_radius = radius - half_width
	ring.outer_radius = radius + half_width
	return ring


## Geroell im eingestuerzten Abschnitt: Findlinge (ein Mesh, ein MultiMesh, Kugel-Kollision).
func _build_rubble() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var mesh := OrganicMesh.boulder(1.0, 0.35, 3, Color(0.9, 0.88, 0.85))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = RUBBLE
	var body := StaticBody3D.new()
	body.name = "RubbleBody"
	add_child(body)
	for i in RUBBLE:
		var s := rng.randf_range(2.0, 6.0)
		var p := Vector3(rng.randf_range(NAVE_X - 6.0, AISLE_X + 8.0), s * 0.3,
				rng.randf_range(bay_z(RUINED_BAYS[0]) - 4.0, bay_z(RUINED_BAYS[-1] + 1)))
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), p))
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
