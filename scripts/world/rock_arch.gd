class_name RockArch
extends Node3D
## Der Felsbogen: eine massige, organische Felsrippe in festen Weltkoordinaten (keine Kasten-Segmente).
## Wie ein Arm: die Schulter steckt im Westen tief in der Klippe (Fuss unter Wasser), der Bogen steigt
## hinter die Apsis (Ellbogen, von einer Stuetzwurzel auf der Nordspitze getragen) und der Unterarm kommt
## von Norden ueber die Kathedrale zurueck – die Hand schwebt ueber der Vierung, die Finger krallen nach
## unten Richtung Dach: schuetzend oder drohend. Nichts schwebt frei: Fuss und Wurzel tragen sichtbar.
## Nutzbar: Grat zum Aufstieg (Oberseite flacher Querschnitt), Unterseite und Finger als Grapple-Punkte,
## Absprung von der Hand aufs Dach. Kollision = Trimesh der Form (deckungsgleich mit der Optik).

## Rueckgrat (Welt): Fuss unter Wasser an der Westklippe -> Ellbogen hinter der Apsis -> Handgelenk ueber
## dem Chor (die Kathedrale steht bei Peninsula.CATHEDRAL_SITE, Apsis bei z ~ -270).
const SPINE: PackedVector3Array = [
	Vector3(-252, -25, 30), Vector3(-278, 90, -40), Vector3(-250, 190, -170), Vector3(-150, 255, -290),
	Vector3(-30, 268, -320), Vector3(50, 255, -270), Vector3(55, 236, -215),
]
## Radius entlang des Rueckgrats (Anteil der Laenge -> m): massiger Fuss, schlanker Grat, Ansatz der Hand.
const RADIUS_T: PackedFloat32Array = [0.0, 0.12, 0.45, 0.8, 1.0]
const RADIUS_R: PackedFloat32Array = [62.0, 40.0, 26.0, 20.0, 22.0]
## Querschnitt: flacher als breit (begehbarer Grat), Rauheit, Ringe je m, Seiten.
const SPINE_FLATTEN := 0.75
const ROUGHNESS := 0.3
const STEP := 7.0
const SIDES := 12
## Stuetzwurzel: vom Ellbogen auf die Nordspitze der Landzunge (Start-, End-Radius).
const ROOTS := [
	[Vector3(-110, 258, -305), Vector3(-90, 160, -345), Vector3(-70, 50, -372), Vector2(22, 34)],
]
## Hand: Handflaeche (Laenge, Radius, Stauchung), Finger (Anzahl, Laenge, Radius, Spreizung in m).
const PALM := Vector3(46, 26, 0.5)
const PALM_ROUGHNESS := 0.45
## Handruecken gewoelbt (m ueber der Linie Handgelenk -> Knoechel): keine flache Platte.
const PALM_ARCH := 9.0
const FINGERS := 4
const FINGER := Vector3(58, 7.0, 13)
const THUMB_SIDE := -1.0
## Fingerglieder: Laengen-Anteile, Neigung nach unten (rad; negativ = hoch) -> Krallen-Kruemmung.
const PHALANX_LEN: PackedFloat32Array = [0.38, 0.32, 0.3]
const PHALANX_PITCH: PackedFloat32Array = [-0.25, 0.7, 1.45]
## Gelenk-Verdickung (Anteil des Radius) an den Gliedgrenzen, Spitze als Kralle (Anteil des Radius).
const JOINT_BULGE := 0.3
const JOINT_WIDTH := 0.06
const CLAW_TIP := 0.1
const FINGER_SIDES := 10
const COLOR_ROCK := Color(0.85, 0.83, 0.8)
const BASE_COLOR := Color(0.46, 0.44, 0.42)


func _ready() -> void:
	var points := OrganicMesh.sample(OrganicMesh.smooth_curve(SPINE), STEP)
	var radii := PackedFloat32Array()
	for i in points.size():
		radii.append(Peninsula._interp(float(i) / (points.size() - 1), RADIUS_T, RADIUS_R))
	_add_part("Spine", OrganicMesh.tube(points, radii, SIDES, ROUGHNESS, 1, COLOR_ROCK, SPINE_FLATTEN))
	for i in ROOTS.size():
		var r: Array = ROOTS[i]
		var pts := OrganicMesh.sample(OrganicMesh.smooth_curve(PackedVector3Array([r[0], r[1], r[2]])), STEP)
		_add_part("Root%d" % i, OrganicMesh.tube(pts, _ramp(pts.size(), r[3]), 16, ROUGHNESS, 10 + i, COLOR_ROCK))
	_build_hand(points[-1], (points[-1] - points[-6]).normalized())


## Handflaeche als massige, kantige Verlaengerung des Grats; Finger und Daumen krallen nach unten.
func _build_hand(wrist: Vector3, dir: Vector3) -> void:
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	var side := flat.cross(Vector3.UP)
	var palm_end := wrist + flat * PALM.x - Vector3.UP * 8.0
	var palm := PackedVector3Array([wrist - flat * 10.0, wrist + flat * PALM.x * 0.5 + Vector3.UP * PALM_ARCH, palm_end])
	_add_part("Palm", OrganicMesh.tube(palm, PackedFloat32Array([PALM.y * 0.8, PALM.y, PALM.y * 0.9]),
			SIDES, PALM_ROUGHNESS, 20, COLOR_ROCK, PALM.z))
	for f in FINGERS + 1:
		var thumb := f == FINGERS
		var offset := (f - (FINGERS - 1) * 0.5) * FINGER.z
		var base := palm_end + side * (offset if not thumb else THUMB_SIDE * PALM.y * 0.9)
		var reach := FINGER.x * (0.6 if thumb else 1.0 - absf(offset) / (FINGER.z * FINGERS * 1.5))
		var out := flat if not thumb else (flat + side * THUMB_SIDE).normalized()
		var pts := OrganicMesh.sample(OrganicMesh.smooth_curve(_finger_path(base - out * 6.0, out, reach)), STEP * 0.4)
		_add_part("Finger%d" % f, OrganicMesh.tube(pts, _finger_radii(pts.size(), FINGER.y * (1.2 if thumb else 1.0)),
				FINGER_SIDES, ROUGHNESS, 30 + f, COLOR_ROCK))


## Gelenkpunkte eines Fingers: Glieder je PHALANX_LEN/-PITCH, das letzte krallt fast senkrecht nach unten.
static func _finger_path(base: Vector3, out: Vector3, reach: float) -> PackedVector3Array:
	var pts := PackedVector3Array([base])
	for i in PHALANX_LEN.size():
		var a := PHALANX_PITCH[i]
		pts.append(pts[-1] + (out * cos(a) - Vector3.UP * sin(a)) * reach * PHALANX_LEN[i])
	return pts


## Radius entlang des Fingers: verjuengt zur Kralle, an den Gelenken verdickt (Knoechel).
static func _finger_radii(count: int, radius: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var joints := [PHALANX_LEN[0], PHALANX_LEN[0] + PHALANX_LEN[1]]
	for i in count:
		var t := float(i) / maxi(count - 1, 1)
		var bulge := 0.0
		for j: float in joints:
			bulge += JOINT_BULGE * exp(-pow((t - j) / JOINT_WIDTH, 2.0))
		out.append(lerpf(radius, radius * CLAW_TIP, pow(t, 1.4)) * (1.0 + bulge))
	return out


## Mesh + Trimesh-Kollision (ein StaticBody je Teil).
func _add_part(part_name: String, mesh: ArrayMesh) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = BoxCluster.stone_material(BASE_COLOR)
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = part_name + "Body"
	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	body.add_child(col)
	add_child(body)


## Radius linear von r.x (Start) nach r.y (Ende).
static func _ramp(count: int, r: Vector2) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in count:
		out.append(lerpf(r.x, r.y, float(i) / maxi(count - 1, 1)))
	return out
