class_name WardenRing
extends Node3D
## Der Waechter-Ring: 29 steinerne Ahnen-Waechter stehen auf einem exakten Kreis um die Insel im tiefen
## Wasser (spaeter traegt der Kreis eine Schutzkuppel). Jeder ist 200 m hoch, steht 50 m tief im Meer und
## breitet die Arme aus (200 m Spannweite, Haende 112 m ueber dem Wasser): man schwingt von Hand zu Hand
## um die Insel. Die Luecke zwischen zwei Haenden (gut 250 m) schafft nur, wer perfekt loslaesst und den
## Windstoss nutzt. Bei der Landzunge bleibt ein Tor: dort stehen die beiden Tor-Waechter weiter auseinander.
## Auf Brust und Ruecken leuchtet eine violette Doppelwinkel-Rune (Bloom; vom Meer und von der Insel aus
## zu sehen).
## Eine Form (ein MultiMesh), alle Kollisionen (Gewand, Rumpf, Arme, Haende, Kopf) in EINEM StaticBody3D.

## Kreis: Mitte (x/z) und Radius (m); Anzahl; Tor-Waechter als Bogenlaenge (m) ab der Landzunge
## (negativ = Westen), beide im Wasser neben ihr.
const CENTER := Island.CENTER
const RADIUS := 2180.0
const COUNT := 29
const GATE := Vector2(-330.0, 640.0)
## Fuss unter dem Meeresspiegel (m), Spannweite von Hand zu Hand (m).
const SUNK := 50.0
const SPAN := 200.0
## Form (lokal: y ab Fuss, Arme entlang x, Blick nach -z = hinaus aufs Meer), Hoehen und Radien in m:
## Gewand (Saum bis Taille), Oberkoerper (Taille, Brust, Hals; flach), Kapuze (Hals bis Spitze), Arme
## (Schulter bis Handgelenk), weite Aermel, Handflaechen nach oben (Landeplatz), Maske, Guertel.
const ROBE_Y: PackedFloat32Array = [0.0, 40.0, 80.0, 112.0, 120.0]
const ROBE_R: PackedFloat32Array = [32.0, 27.0, 22.0, 18.0, 17.0]
const BODY_Y: PackedFloat32Array = [118.0, 136.0, 152.0, 162.0, 168.0]
const BODY_R: PackedFloat32Array = [17.0, 21.0, 24.0, 19.0, 8.0]
const BODY_DEPTH := 0.6
const HOOD_Y: PackedFloat32Array = [164.0, 174.0, 188.0, 196.0, 202.0]
const HOOD_R: PackedFloat32Array = [9.0, 15.0, 14.0, 9.0, 2.0]
const SHOULDER := Vector2(18.0, 158.0)
const ARM_Y := Vector2(157.0, 162.0)
const ARM_R := Vector2(8.0, 5.5)
const SLEEVE := Vector3(24.0, 9.0, 5.0)
const HAND := Vector3(9.0, 2.5, 7.5)
const HEAD_Y := 184.0
const MASK := Vector3(9.0, 12.0, 4.0)
const BELT := Vector3(19.0, 3.5, 12.0)
const STONE := Color(0.62, 0.66, 0.6)
const MASK_TINT := Color(0.92, 0.9, 0.82)
const BASE_COLOR := Color(0.5, 0.52, 0.5)
## Rune: Hoehe der Mitte (m), Winkel (Schenkel-Laenge, Staerke, Tiefe m), Neigung der Schenkel (rad),
## Abstand der beiden Winkel (m); Farbe und Leuchtkraft (ueber der Bloom-Schwelle).
const RUNE_Y := 138.0
const CHEVRON := Vector3(10.0, 1.6, 4.0)
const CHEVRON_TILT := 0.8
const CHEVRON_GAP := 6.5
const RUNE_COLOR := Color(0.78, 0.3, 1.0)
const RUNE_ENERGY := 5.0


func _ready() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _form()
	var spots := transforms()
	mm.instance_count = spots.size()
	var body := StaticBody3D.new()
	body.name = "WardenBody"
	add_child(body)
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
		_add_shapes(body, spots[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Wardens"
	mmi.multimesh = mm
	mmi.material_override = BoxCluster.stone_material(BASE_COLOR)
	add_child(mmi)
	add_child(_runes(spots))


## Runen vorn und hinten auf dem flachen Rumpf (halb eingelassen) als ein MultiMesh.
func _runes(spots: Array[Transform3D]) -> MultiMeshInstance3D:
	var front := BODY_R[1] * BODY_DEPTH
	var sides := [Transform3D(Basis(), Vector3(0, RUNE_Y, -front)), Transform3D(Basis(Vector3.UP, PI), Vector3(0, RUNE_Y, front))]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _rune_mesh()
	mm.instance_count = spots.size() * sides.size()
	for i in mm.instance_count:
		mm.set_instance_transform(i, spots[i / sides.size()] * sides[i % sides.size()])
	var mat := StandardMaterial3D.new()
	mat.albedo_color = RUNE_COLOR.darkened(0.6)
	mat.emission_enabled = true
	mat.emission = RUNE_COLOR
	mat.emission_energy_multiplier = RUNE_ENERGY
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Runes"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi


## Zwei nach oben zeigende Winkel (Spitze oben), Mitte im Ursprung.
static func _rune_mesh() -> ArrayMesh:
	var bar := BoxMesh.new()
	bar.size = Vector3(CHEVRON.y, CHEVRON.x, CHEVRON.z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:
		var apex := Vector3(0, (k - 0.5) * CHEVRON_GAP + CHEVRON.x * 0.35, 0)
		for side in [-1.0, 1.0]:
			var down := Vector3(side * sin(CHEVRON_TILT), -cos(CHEVRON_TILT), 0)
			st.append_from(bar, 0, Transform3D(Basis(Vector3.BACK, side * CHEVRON_TILT), apex + down * CHEVRON.x * 0.5))
	return st.commit()


## Standorte (Fuss) und Ausrichtung aller Waechter: Arme tangential, Blick nach aussen.
static func transforms() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var step := (TAU * RADIUS - (GATE.y - GATE.x)) / (COUNT - 1)
	for i in COUNT:
		var a := (GATE.y + i * step) / RADIUS
		var outward := Vector3(sin(a), 0, -cos(a))
		var basis := Basis(outward.cross(Vector3.UP), Vector3.UP, -outward)
		out.append(Transform3D(basis, Vector3(CENTER.x, -SUNK, CENTER.y) + outward * RADIUS))
	return out


## Lage der Haende (Welt) je Waechter: [links, rechts].
static func hands(xf: Transform3D) -> PackedVector3Array:
	return [xf * Vector3(-SPAN * 0.5, ARM_Y.y, 0), xf * Vector3(SPAN * 0.5, ARM_Y.y, 0)]


# --- Form -------------------------------------------------------------------------
static func _form() -> ArrayMesh:
	var parts := [_column(ROBE_Y, ROBE_R, 0.85, 0.1, 61), _column(BODY_Y, BODY_R, BODY_DEPTH, 0.06, 62),
			_column(HOOD_Y, HOOD_R, 0.9, 0.08, 63),
			_lump(MASK, Vector3(0, HEAD_Y, -HOOD_R[1] * 0.9 - 1.0), 64, MASK_TINT),
			_lump(BELT, Vector3(0, BODY_Y[0], 0), 68, STONE)]
	for side in [-1.0, 1.0]:
		var arm := PackedVector3Array([Vector3(SHOULDER.x * side, ARM_Y.x, 0),
				Vector3(60.0 * side, (ARM_Y.x + ARM_Y.y) * 0.5 + 1.0, 0), Vector3((SPAN * 0.5 - 8.0) * side, ARM_Y.y, 0)])
		var radii := PackedFloat32Array([ARM_R.x, (ARM_R.x + ARM_R.y) * 0.5, ARM_R.y])
		parts.append([OrganicMesh.tube(arm, radii, 10, 0.1, 65, STONE), Transform3D()])
		parts.append(_lump(SLEEVE, Vector3(52.0 * side, ARM_Y.x - 7.0, 0), 66, STONE))
		parts.append(_lump(HAND, Vector3(SPAN * 0.5 * side, ARM_Y.y, 0), 67, STONE))
	return OrganicMesh.merged(parts)


## Senkrechte, im Querschnitt ovale Saeule (Hoehen ys, Radien rs, Tiefe depth als Anteil der Breite).
static func _column(ys: PackedFloat32Array, rs: PackedFloat32Array, depth: float, rough: float, seed_value: int) -> Array:
	var pts := PackedVector3Array()
	for y in ys:
		pts.append(Vector3(0, y, 0))
	return [OrganicMesh.tube(pts, rs, 16, rough, seed_value, STONE, depth), Transform3D()]


## Verbeulter Brocken mit Halbachsen size (m) an pos.
static func _lump(size: Vector3, pos: Vector3, seed_value: int, tint: Color) -> Array:
	return [OrganicMesh.boulder(1.0, 0.12, seed_value, tint, 12), Transform3D(Basis.from_scale(size), pos)]


## Kollision eines Waechters (Gewand ab dem Fuss, Rumpf, Arme, Haende, Kopf).
static func _add_shapes(body: StaticBody3D, xf: Transform3D) -> void:
	var robe := CylinderShape3D.new()
	robe.radius = ROBE_R[2]
	robe.height = ROBE_Y[3]
	_add(body, robe, xf * Transform3D(Basis(), Vector3(0, ROBE_Y[3] * 0.5, 0)))
	var torso := BoxShape3D.new()
	torso.size = Vector3(BODY_R[2] * 2.0, BODY_Y[3] - BODY_Y[0], BODY_R[2] * 2.0 * BODY_DEPTH)
	_add(body, torso, xf * Transform3D(Basis(), Vector3(0, (BODY_Y[0] + BODY_Y[3]) * 0.5, 0)))
	var head := SphereShape3D.new()
	head.radius = HOOD_R[1]
	_add(body, head, xf * Transform3D(Basis(), Vector3(0, HEAD_Y, 0)))
	for side in [-1.0, 1.0]:
		var arm := CapsuleShape3D.new()
		arm.radius = ARM_R.x
		arm.height = SPAN * 0.5 - SHOULDER.x + ARM_R.x * 2.0
		var mid := Vector3((SHOULDER.x + SPAN * 0.5) * 0.5 * side, (ARM_Y.x + ARM_Y.y) * 0.5, 0)
		_add(body, arm, xf * Transform3D(Basis(Vector3.BACK, PI * 0.5), mid))
		var hand := BoxShape3D.new()
		hand.size = HAND * 2.0
		_add(body, hand, xf * Transform3D(Basis(), Vector3(SPAN * 0.5 * side, ARM_Y.y, 0)))


static func _add(body: StaticBody3D, shape: Shape3D, xf: Transform3D) -> void:
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = xf
	body.add_child(col)
