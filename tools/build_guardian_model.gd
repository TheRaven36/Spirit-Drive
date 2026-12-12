extends SceneTree
## Baut das Guardian-Modell (Low-Poly-Humanoid mit Skelett + Skinning) und speichert es als
## assets/models/guardian.glb – direkt in Blender oeffnbar (Armature + Mesh mit Vertex-Gewichten).
##
## Aufruf: godot --headless --path . --script res://tools/build_guardian_model.gd
##
## Konventionen (passend zum GuardianController):
##   - Fuesse auf y = 0, Groesse 1,8 m, Blick nach -Z, rechte Hand auf +X.
##   - Knochen-Namen nach Godots SkeletonProfileHumanoid (Hips, Spine, Chest, ... LeftUpperArm ...)
##     -> spaeter direkt fuer Retargeting (z. B. Mixamo-Animationen) nutzbar.
##   - Alle Knochen haben in der Ruhepose eine Identitaets-Rotation: Arme haengen, Beine stehen.
##     Rotation um X = vor/zurueck (positiv = Glied nach vorne, Wirbelsaeule nach hinten),
##     um Z = seitlich. Das haelt die prozedurale Animation (GuardianAnimator) einfach.
##   - Jedes Koerperteil ist starr an genau einen Knochen gebunden (Panzer-Look, saubere Gelenke).

const OUT_PATH := "res://assets/models/guardian.glb"
const SIDES := 10

## [Name, Eltern, Position (Modellraum)]
const BONES := [
	["Hips", "", Vector3(0, 0.98, 0)],
	["Spine", "Hips", Vector3(0, 1.08, 0)],
	["Chest", "Spine", Vector3(0, 1.22, 0)],
	["UpperChest", "Chest", Vector3(0, 1.34, 0)],
	["Neck", "UpperChest", Vector3(0, 1.52, 0)],
	["Head", "Neck", Vector3(0, 1.60, 0)],
	["LeftShoulder", "UpperChest", Vector3(-0.07, 1.46, 0)],
	["LeftUpperArm", "LeftShoulder", Vector3(-0.22, 1.45, 0)],
	["LeftLowerArm", "LeftUpperArm", Vector3(-0.22, 1.17, 0)],
	["LeftHand", "LeftLowerArm", Vector3(-0.22, 0.93, 0)],
	["RightShoulder", "UpperChest", Vector3(0.07, 1.46, 0)],
	["RightUpperArm", "RightShoulder", Vector3(0.22, 1.45, 0)],
	["RightLowerArm", "RightUpperArm", Vector3(0.22, 1.17, 0)],
	["RightHand", "RightLowerArm", Vector3(0.22, 0.93, 0)],
	["LeftUpperLeg", "Hips", Vector3(-0.10, 0.93, 0)],
	["LeftLowerLeg", "LeftUpperLeg", Vector3(-0.10, 0.51, 0)],
	["LeftFoot", "LeftLowerLeg", Vector3(-0.10, 0.09, 0)],
	["LeftToes", "LeftFoot", Vector3(-0.10, 0.03, -0.11)],
	["RightUpperLeg", "Hips", Vector3(0.10, 0.93, 0)],
	["RightLowerLeg", "RightUpperLeg", Vector3(0.10, 0.51, 0)],
	["RightFoot", "RightLowerLeg", Vector3(0.10, 0.09, 0)],
	["RightToes", "RightFoot", Vector3(0.10, 0.03, -0.11)],
	# Schal: Kette am Nacken, schwingt prozedural mit dem Tempo.
	["Scarf1", "Neck", Vector3(0, 1.53, 0.09)],
	["Scarf2", "Scarf1", Vector3(0, 1.38, 0.16)],
	["Scarf3", "Scarf2", Vector3(0, 1.22, 0.20)],
]

const COL_SUIT := Color(0.13, 0.15, 0.2)
const COL_ARMOR := Color(0.78, 0.82, 0.88)
const COL_ACCENT := Color(0.05, 0.65, 1.0)
const COL_VISOR := Color(1.0, 0.62, 0.1)
const COL_SCARF := Color(0.95, 0.42, 0.14)

var _skel: Skeleton3D
## Material-Name -> SurfaceTool
var _tools := {}


func _initialize() -> void:
	_skel = Skeleton3D.new()
	_skel.name = "Skeleton3D"
	for b: Array in BONES:
		var i := _skel.add_bone(b[0])
		var parent := _skel.find_bone(b[1]) if b[1] != "" else -1
		_skel.set_bone_parent(i, parent)
		var local: Vector3 = b[2] - (BONES[parent][2] as Vector3 if parent >= 0 else Vector3.ZERO)
		_skel.set_bone_rest(i, Transform3D(Basis.IDENTITY, local))
		_skel.set_bone_pose(i, Transform3D(Basis.IDENTITY, local))
	_build_body()
	var root := Node3D.new()
	root.name = "Guardian"
	root.add_child(_skel)
	_skel.owner = root
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = _commit()
	_skel.add_child(mi)
	mi.owner = root
	mi.skeleton = NodePath("..")
	mi.skin = _skel.create_skin_from_rest_transforms()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_scene(root, state)
	if err == OK:
		err = doc.write_to_filesystem(state, ProjectSettings.globalize_path(OUT_PATH))
	print("guardian.glb: ", "OK" if err == OK else "Fehler %d" % err)
	root.free()
	quit(0 if err == OK else 1)


# --- Koerper --------------------------------------------------------------
func _build_body() -> void:
	# Rumpf
	_limb("suit", "Hips", Vector3(0, 0.86, 0), Vector3(0, 1.06, 0), 0.17, 0.145, Vector2(1.0, 0.75))
	_limb("armor", "Hips", Vector3(0, 0.95, 0), Vector3(0, 1.01, 0), 0.185, 0.175, Vector2(1.0, 0.78))  # Guertel
	_limb("suit", "Spine", Vector3(0, 1.04, 0), Vector3(0, 1.24, 0), 0.145, 0.17, Vector2(1.0, 0.78))
	_limb("armor", "Chest", Vector3(0, 1.22, -0.005), Vector3(0, 1.38, -0.005), 0.18, 0.215, Vector2(1.0, 0.72))
	_limb("armor", "UpperChest", Vector3(0, 1.36, 0), Vector3(0, 1.5, 0), 0.215, 0.13, Vector2(1.0, 0.66))
	_limb("accent", "Chest", Vector3(0, 1.27, -0.125), Vector3(0, 1.33, -0.125), 0.035, 0.035, Vector2.ONE)  # Kern
	# Hals + Kopf (Helm mit Visier)
	_limb("suit", "Neck", Vector3(0, 1.48, 0), Vector3(0, 1.62, 0), 0.055, 0.05, Vector2.ONE)
	_ellipsoid("armor", "Head", Vector3(0, 1.71, 0.005), Vector3(0.11, 0.125, 0.12))
	_ellipsoid("visor", "Head", Vector3(0, 1.715, -0.055), Vector3(0.095, 0.04, 0.08))
	_limb("accent", "Head", Vector3(0, 1.80, 0.02), Vector3(0, 1.84, 0.06), 0.018, 0.008, Vector2(0.4, 1.0))  # Kamm
	# Arme
	for s: float in [-1.0, 1.0]:
		var side := "Left" if s < 0.0 else "Right"
		var ax := 0.22 * s
		_ellipsoid("armor", side + "UpperArm", Vector3(ax, 1.465, 0), Vector3(0.095, 0.08, 0.095))
		_limb("suit", side + "UpperArm", Vector3(ax, 1.43, 0), Vector3(ax, 1.17, 0), 0.068, 0.055, Vector2.ONE)
		_ellipsoid("suit", side + "LowerArm", Vector3(ax, 1.17, 0), Vector3(0.055, 0.055, 0.055))
		_limb("armor", side + "LowerArm", Vector3(ax, 1.15, 0), Vector3(ax, 0.95, 0), 0.062, 0.05, Vector2.ONE)
		_limb("accent", side + "LowerArm", Vector3(ax, 1.03, 0), Vector3(ax, 1.0, 0), 0.066, 0.062, Vector2.ONE)
		_limb("suit", side + "Hand", Vector3(ax, 0.945, 0), Vector3(ax, 0.82, -0.01), 0.048, 0.04, Vector2(0.7, 1.0))
		# Beine
		_limb("suit", side + "UpperLeg", Vector3(0.1 * s, 0.96, 0), Vector3(0.1 * s, 0.52, 0), 0.1, 0.072, Vector2.ONE)
		_ellipsoid("armor", side + "LowerLeg", Vector3(0.1 * s, 0.515, -0.035), Vector3(0.068, 0.072, 0.058))  # Knie
		_limb("armor", side + "LowerLeg", Vector3(0.1 * s, 0.5, 0), Vector3(0.1 * s, 0.1, 0), 0.072, 0.052, Vector2.ONE)
		_limb("accent", side + "LowerLeg", Vector3(0.1 * s, 0.34, -0.012), Vector3(0.1 * s, 0.3, -0.012), 0.075, 0.07, Vector2.ONE)
		_limb("suit", side + "Foot", Vector3(0.1 * s, 0.05, 0.06), Vector3(0.1 * s, 0.05, -0.08), 0.058, 0.055, Vector2(1.0, 0.95))
		_limb("armor", side + "Toes", Vector3(0.1 * s, 0.035, -0.08), Vector3(0.1 * s, 0.03, -0.17), 0.052, 0.034, Vector2(1.0, 0.75))
		# Hueft-Werfer (Seil-Ursprung)
		_limb("armor", "Hips", Vector3(0.19 * s, 0.98, 0.06), Vector3(0.19 * s, 0.98, -0.1), 0.045, 0.04, Vector2.ONE)
		_limb("accent", "Hips", Vector3(0.19 * s, 0.98, -0.1), Vector3(0.19 * s, 0.98, -0.12), 0.03, 0.02, Vector2.ONE)
	# Schal: flaches Band hinter dem Nacken
	_limb("scarf", "Neck", Vector3(0, 1.5, 0), Vector3(0, 1.57, 0.0), 0.085, 0.075, Vector2(1.0, 0.95))  # Kragen
	_ribbon("Scarf1", Vector3(0, 1.53, 0.08), Vector3(0, 1.38, 0.16), 0.13, 0.12)
	_ribbon("Scarf2", Vector3(0, 1.38, 0.16), Vector3(0, 1.22, 0.2), 0.12, 0.1)
	_ribbon("Scarf3", Vector3(0, 1.22, 0.2), Vector3(0, 1.0, 0.22), 0.1, 0.03)


func _st(mat: String) -> SurfaceTool:
	if not _tools.has(mat):
		var st := SurfaceTool.new()
		st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[mat] = st
	return _tools[mat]


func _vert(st: SurfaceTool, bone: int, n: Vector3, p: Vector3) -> void:
	st.set_bones(PackedInt32Array([bone, 0, 0, 0]))
	st.set_weights(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
	st.set_normal(n)
	st.add_vertex(p)


## Dreieck mit Normale (b - a) x (c - a). Godot erwartet Vorderseiten im Uhrzeigersinn
## (von aussen gesehen) -> Reihenfolge a, c, b.
func _tri(st: SurfaceTool, bone: int, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	_vert(st, bone, n, a)
	_vert(st, bone, n, c)
	_vert(st, bone, n, b)


## Verjuengtes Prisma zwischen a und b (elliptischer Querschnitt `ellipse` = x/z-Skalierung),
## mit Deckeln. Flache Normalen -> facettierter Low-Poly-Look.
func _limb(mat: String, bone_name: String, a: Vector3, b: Vector3, ra: float, rb: float, ellipse: Vector2) -> void:
	var st := _st(mat)
	var bone := _skel.find_bone(bone_name)
	var axis := (b - a).normalized()
	var ref := Vector3.FORWARD if absf(axis.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var u := axis.cross(ref).normalized()
	var v := axis.cross(u).normalized()
	# Querschnitt im Welt-Raum elliptisch: x-Anteil * ellipse.x, z-Anteil * ellipse.y
	var ring_a: Array[Vector3] = []
	var ring_b: Array[Vector3] = []
	for i in SIDES:
		var ang := TAU * float(i) / SIDES
		var off := u * cos(ang) + v * sin(ang)
		off = Vector3(off.x * ellipse.x, off.y, off.z * ellipse.y)
		ring_a.append(a + off * ra)
		ring_b.append(b + off * rb)
	for i in SIDES:
		var j := (i + 1) % SIDES
		_quad(st, bone, ring_a[i], ring_a[j], ring_b[j], ring_b[i], a, b)
		_tri_out(st, bone, a, ring_a[j], ring_a[i], a - axis)
		_tri_out(st, bone, b, ring_b[i], ring_b[j], b + axis)


## Dreieck, dessen Normale vom Punkt `inside` weg zeigt.
func _tri_out(st: SurfaceTool, bone: int, p0: Vector3, p1: Vector3, p2: Vector3, outside: Vector3) -> void:
	var n := (p1 - p0).cross(p2 - p0)
	if n.dot(outside - p0) < 0.0:
		_tri(st, bone, p0, p2, p1)
	else:
		_tri(st, bone, p0, p1, p2)


func _quad(st: SurfaceTool, bone: int, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
		a: Vector3, b: Vector3) -> void:
	var c := (p0 + p1 + p2 + p3) * 0.25
	var mid := Geometry3D.get_closest_point_to_segment_uncapped(c, a, b)
	var out := c + (c - mid)
	_tri_out(st, bone, p0, p1, p2, out)
	_tri_out(st, bone, p0, p2, p3, out)


## Low-Poly-Ellipsoid (Helm, Schulterpanzer, Gelenke).
func _ellipsoid(mat: String, bone_name: String, c: Vector3, r: Vector3) -> void:
	var st := _st(mat)
	var bone := _skel.find_bone(bone_name)
	var rings := 6
	var pts := []
	for y in rings + 1:
		var phi := PI * float(y) / rings
		var row: Array[Vector3] = []
		for i in SIDES:
			var th := TAU * float(i) / SIDES
			row.append(c + Vector3(sin(phi) * cos(th) * r.x, cos(phi) * r.y, sin(phi) * sin(th) * r.z))
		pts.append(row)
	for y in rings:
		for i in SIDES:
			var j := (i + 1) % SIDES
			var p0: Vector3 = pts[y][i]
			var p1: Vector3 = pts[y][j]
			var p2: Vector3 = pts[y + 1][j]
			var p3: Vector3 = pts[y + 1][i]
			var out := (p0 + p2) * 0.5 * 2.0 - c
			if y > 0:
				_tri_out(st, bone, p0, p1, p2, out)
			if y < rings - 1:
				_tri_out(st, bone, p0, p2, p3, out)


## Band (Schal-Segment), Material ohne Backface-Culling.
func _ribbon(bone_name: String, a: Vector3, b: Vector3, wa: float, wb: float) -> void:
	var st := _st("scarf")
	var bone := _skel.find_bone(bone_name)
	var x := Vector3.RIGHT
	var p0 := a - x * wa * 0.5
	var p1 := a + x * wa * 0.5
	var p2 := b + x * wb * 0.5
	var p3 := b - x * wb * 0.5
	_tri(st, bone, p0, p1, p2)
	_tri(st, bone, p0, p2, p3)


func _commit() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for mat: String in _tools:
		var st: SurfaceTool = _tools[mat]
		st.set_material(_material(mat))
		st.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count() - 1, mat)
	return mesh


func _material(mat: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = mat
	match mat:
		"suit":
			m.albedo_color = COL_SUIT
			m.roughness = 0.8
		"armor":
			m.albedo_color = COL_ARMOR
			m.metallic = 0.55
			m.roughness = 0.35
		"accent":
			m.albedo_color = COL_ACCENT * 0.4
			m.emission_enabled = true
			m.emission = COL_ACCENT
			m.emission_energy_multiplier = 1.4
		"visor":
			m.albedo_color = COL_VISOR * 0.4
			m.emission_enabled = true
			m.emission = COL_VISOR
			m.emission_energy_multiplier = 1.5
			m.metallic = 0.3
			m.roughness = 0.15
		"scarf":
			m.albedo_color = COL_SCARF
			m.roughness = 0.9
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
