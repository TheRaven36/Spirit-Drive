extends Node3D
## Gelaende des Vertical Slice (eine Achse von Sued nach Nord, Blick vom Start = -Z):
##   Basis-Ruine (z +24 .. -17)  ->  Vorfeld  ->  Abgrund (z -36 .. -56, Bruecke mit Luecke +
##   Saeulen/Bogen mit Ankern)  ->  Kampffeld  ->  Klippe (14 m, Anker + Rampe)  ->  Statuen-Plateau.
## Seitlich und hinten hohe Felswaende – der erste Loop bleibt kompakt.
##
## Farb-Regeln: Fels/Architektur gedecktes Schiefergrau (#2A2E35 .. #434954), Grapple-Anker und
## Wege-Hinweise kuehles Cyan (#38BDF8) mit Emission.
## Performance: je Material EIN MultiMeshInstance3D (Fels, Anker, Wege-Hinweise), alle Kollisionen
## in EINEM StaticBody3D. Farb-Streuung mit festem Seed -> reproduzierbar.

const ROCK_DARK := Color("#2a2e35")
const ROCK_LIGHT := Color("#434954")
const RUIN := Color("#3d424b")
const ANCHOR := Color("#38bdf8")
const ANCHOR_SIZE := Vector3(0.9, 0.9, 0.9)
const COLOR_SEED := 7
## Rampe: 14 m Hoehe auf 32 m Laenge (atan(14 / 32)), hebt das -Z-Ende an.
const RAMP_PITCH := 0.4124

## Massive Formen: [position, groesse, euler-rotation (optional)]
const ROCK := [
	# Boeden: Basis + Vorfeld, Kampffeld, Plateau (Oberkante y = 0 bzw. 14)
	[Vector3(0, -1, 3.5), Vector3(60, 2, 41)],
	[Vector3(0, -1, -26.5), Vector3(60, 2, 19)],
	[Vector3(0, -1, -74), Vector3(60, 2, 36)],
	[Vector3(0, 7, -107), Vector3(60, 14, 30)],
	# Felswaende: links, rechts, hinter dem Start, hinter der Statue
	[Vector3(-32, 12, -46), Vector3(4, 28, 148)],
	[Vector3(32, 12, -46), Vector3(4, 28, 148)],
	[Vector3(0, 12, 26), Vector3(68, 28, 4)],
	[Vector3(0, 22, -124), Vector3(68, 18, 4)],
	# Abgrund: Saeulen mit Ankern, Bogen, schmale Bruecke mit Sprung-Luecke (x = -18)
	[Vector3(0, -15, -42), Vector3(3, 46, 3)],
	[Vector3(7, -14, -50), Vector3(3, 48, 3)],
	[Vector3(0, 10.5, -46), Vector3(16, 1.5, 3)],
	[Vector3(-18, -0.5, -39.75), Vector3(2.2, 1, 7.5)],
	[Vector3(-18, -0.5, -52), Vector3(2.2, 1, 8)],
	# Kampffeld: Felsbrocken (Deckung), gebrochener Turm, Ruinen-Mauerreste
	[Vector3(-6, 1, -64), Vector3(3, 2, 2.5), Vector3(0, 0.4, 0)],
	[Vector3(12, 1.5, -76), Vector3(4, 3, 3), Vector3(0, -0.3, 0)],
	[Vector3(-20, 1, -82), Vector3(5, 2, 4), Vector3(0, 0.2, 0)],
	[Vector3(-16, 7, -70), Vector3(4, 14, 4)],
	[Vector3(4, 1.5, -86), Vector3(8, 3, 1), Vector3(0, 0.1, 0)],
	# Klippe: Sims auf halber Hoehe, Rampe an der Ostseite (Rueckweg ohne Grapple)
	[Vector3(-8, 7, -91), Vector3(6, 1, 2)],
	[Vector3(23, 6.45, -76), Vector3(8, 1, 34.93), Vector3(RAMP_PITCH, 0, 0)],
]
## Basis-Ruine: Mauerreste mit Luecken, Torpfeiler, gebrochene Saeulen.
const RUINS := [
	[Vector3(-11.5, 2, 17), Vector3(11, 4, 1.2)], [Vector3(11.5, 1.25, 17), Vector3(11, 2.5, 1.2)],
	[Vector3(-17, 2.5, -10.5), Vector3(1.2, 5, 13)], [Vector3(-17, 1.5, 9.5), Vector3(1.2, 3, 15)],
	[Vector3(17, 1.75, -12.5), Vector3(1.2, 3.5, 9)], [Vector3(17, 2.5, 4), Vector3(1.2, 5, 12)],
	[Vector3(-11, 2.25, -17), Vector3(12, 4.5, 1.2)], [Vector3(11, 2, -17), Vector3(12, 4, 1.2)],
	[Vector3(-5.5, 4, -17), Vector3(2, 8, 2)], [Vector3(5.5, 3, -17), Vector3(2, 6, 2)],
	[Vector3(-3, 7.5, -17), Vector3(5, 1, 2)],
	[Vector3(-12, 3, -12), Vector3(1.4, 6, 1.4)], [Vector3(12, 1.75, -12), Vector3(1.4, 3.5, 1.4)],
	[Vector3(12, 3.5, 12), Vector3(1.4, 7, 1.4)], [Vector3(-12, 1, 10), Vector3(1.4, 2, 1.4)],
	[Vector3(9, 0.4, 7), Vector3(1.6, 0.8, 1.2), Vector3(0, 0.5, 0)], [Vector3(-6, 0.3, 13), Vector3(1.2, 0.6, 2), Vector3(0, -0.3, 0)],
]
## Grapple-Ankerpunkte (Cyan-Kristalle, kollidierend): Abgrund, Turm, Klippe, Bogen.
const ANCHORS := [
	Vector3(0, 8.6, -42), Vector3(7, 10.6, -50), Vector3(-5, 9.4, -46), Vector3(5, 9.4, -46),
	Vector3(-16, 14.6, -70), Vector3(-8, 7.9, -91.6), Vector3(-6, 14.6, -92.4), Vector3(6, 14.6, -92.4),
	Vector3(-5.5, 8.6, -17), Vector3(18, 14.6, -92.4),
]
## Wege-Hinweise (flache Cyan-Leisten): Bruecken-Kanten, Rampe, Tor.
const HINTS := [
	[Vector3(-19.05, 0.03, -39.75), Vector3(0.1, 0.06, 7.3)], [Vector3(-16.95, 0.03, -39.75), Vector3(0.1, 0.06, 7.3)],
	[Vector3(-19.05, 0.03, -52), Vector3(0.1, 0.06, 7.8)], [Vector3(-16.95, 0.03, -52), Vector3(0.1, 0.06, 7.8)],
	[Vector3(0, 0.03, -18.2), Vector3(8, 0.06, 0.1)],
	[Vector3(19.1, 6.98, -76), Vector3(0.1, 0.06, 34.6), Vector3(RAMP_PITCH, 0, 0)],
]

var _body: StaticBody3D


func _ready() -> void:
	_body = StaticBody3D.new()
	_body.name = "TerrainCollision"
	add_child(_body)
	var rng := RandomNumberGenerator.new()
	rng.seed = COLOR_SEED
	var rock_items: Array[Dictionary] = []
	for e: Array in ROCK:
		rock_items.append(_item(e, ROCK_DARK.lerp(ROCK_LIGHT, rng.randf())))
	for e: Array in RUINS:
		rock_items.append(_item(e, RUIN.lerp(ROCK_LIGHT, rng.randf() * 0.5)))
	_spawn("Rock", rock_items, _stone_material(), true, true)
	var anchors: Array[Dictionary] = []
	for p: Vector3 in ANCHORS:
		anchors.append({"pos": p, "size": ANCHOR_SIZE, "rot": Vector3(PI / 4.0, PI / 4.0, 0), "color": ANCHOR})
	_spawn("Anchors", anchors, _glow_material(3.0), true, false)
	var hints: Array[Dictionary] = []
	for e: Array in HINTS:
		hints.append(_item(e, ANCHOR))
	_spawn("Hints", hints, _glow_material(1.5), false, false)


func _item(e: Array, c: Color) -> Dictionary:
	return {"pos": e[0], "size": e[1], "rot": e[2] if e.size() > 2 else Vector3.ZERO, "color": c}


func _stone_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	m.rim_enabled = true
	m.rim = 0.2
	return m


func _glow_material(energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = ANCHOR.darkened(0.3)
	m.emission_enabled = true
	m.emission = ANCHOR
	m.emission_energy_multiplier = energy
	return m


## Ein MultiMesh fuer alle Eintraege (1 Draw Call) + optional Box-Kollision im gemeinsamen Body.
func _spawn(node_name: String, items: Array[Dictionary], mat: Material, collide: bool, shadows: bool) -> void:
	var mesh := BoxMesh.new()
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in items.size():
		var it: Dictionary = items[i]
		var basis := Basis.from_euler(it.rot)
		mm.set_instance_transform(i, Transform3D(basis * Basis.from_scale(it.size), it.pos))
		mm.set_instance_color(i, it.color)
		if collide:
			var col := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = it.size
			col.shape = box
			col.transform = Transform3D(basis, it.pos)
			_body.add_child(col)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
