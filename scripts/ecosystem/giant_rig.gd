class_name GiantRig
extends RefCounted
## Prozedurale Animation eines Riesen (BigMonster): bewegt nur die Optik seiner Koerperteile
## (TrainingGiant.PARTS) um ihre Gelenke – Hitboxen und Lock-Punkte bleiben stehen.
## Gang: Beine schwingen, Arme pendeln gegengleich, Rumpf wippt; Stand: Atmen.
## Schlag: Arme ueber den Kopf (Ausholen), danach Niederschmettern mit Vorbeugen.
## Schrei: Arme weit seitlich, Kopf hoch, Hohlkreuz. In-sich-Gehen: Arme vor, Kopf gesenkt.
## Ruhe: vorgebeugt, Kopf haengt. Treffer: Oberkoerper weicht kurz zurueck.

enum Pose { IDLE, SLAM, ROAR, MEDITATE, REST }

## Gang: Schrittlaenge und Tempo fuer vollen Ausschlag (je size_scale), Bein-/Armschwung (rad), Wippen (m).
const STRIDE := 6.0
const WALK_REF := 4.0
const LEG_SWING := 0.45
const ARM_SWING := 0.35
const BOB := 0.25
## Atmen: Frequenz (rad/s), Hub (m je size_scale).
const BREATH := Vector2(1.5, 0.08)
## Posen als (Arme vor/hoch, Arme seitlich, Rumpf vor, Kopf vor) in rad; negative Armwinkel heben nach vorn.
const SLAM_POSE := Vector4(-2.7, 0.0, -0.1, -0.3)
const SMASH_POSE := Vector4(-0.9, 0.0, 0.45, 0.2)
const ROAR_POSE := Vector4(0.0, 1.3, -0.18, -0.5)
const MEDITATE_POSE := Vector4(-1.1, 0.0, 0.12, 0.5)
const REST_POSE := Vector4(0.0, 0.0, 0.3, 0.45)
## Niederschmettern nach dem Ausholen (s); Treffer: Dauer (s), Zurueckweichen (rad).
const SMASH_TIME := 0.35
const FLINCH := Vector2(0.25, -0.2)
## Glaetten der Posen (1/s); das Niederschmettern folgt schneller.
const POSE_SPEED := 6.0
const SMASH_SPEED := 25.0

var _parts := {}   # Name -> MeshInstance3D
var _rest := {}    # Name -> Transform3D (Ruhelage inkl. Skalierung)
var _joint := {}   # Name -> Gelenk (lokal): Huefte/Schulter oben am Glied
var _hip := Vector3.ZERO
var _neck := Vector3.ZERO
var _scale := 1.0
var _pose := Vector4.ZERO
var _phase := 0.0
var _t := 0.0
var _smash_t := 0.0
var _flinch_t := 0.0
var _last := Pose.IDLE


## Rig fuer die Teile eines fertig aufgebauten Riesen.
static func create(giant: TrainingGiant) -> GiantRig:
	var rig := GiantRig.new()
	rig._scale = giant.size_scale
	for p: Array in TrainingGiant.PARTS:
		var mi := giant.get_node(String(p[0])) as MeshInstance3D
		var size: Vector3 = p[2] * giant.size_scale
		rig._parts[p[0]] = mi
		rig._rest[p[0]] = mi.transform
		rig._joint[p[0]] = mi.position + Vector3.UP * size.y * 0.5
		if p[0] == "Torso":
			rig._hip = mi.position - Vector3.UP * size.y * 0.5
		elif p[0] == "Kopf":
			rig._neck = mi.position - Vector3.UP * size.x
	return rig


func hit() -> void:
	_flinch_t = FLINCH.x


## speed = Gehtempo (m/s), progress = Fortschritt der Pose (Ausholen, Ruf) 0..1.
func animate(delta: float, speed: float, pose: Pose, progress: float) -> void:
	_t += delta
	if _last == Pose.SLAM and pose != Pose.SLAM:
		_smash_t = SMASH_TIME
	_last = pose
	_smash_t = maxf(_smash_t - delta, 0.0)
	_flinch_t = maxf(_flinch_t - delta, 0.0)
	_phase += speed / (STRIDE * _scale) * TAU * delta
	var rate := SMASH_SPEED if _smash_t > 0.0 else POSE_SPEED
	_pose = _pose.lerp(_target(pose, progress), minf(delta * rate, 1.0))
	_apply(clampf(speed / (WALK_REF * _scale), 0.0, 1.0))


func _target(pose: Pose, progress: float) -> Vector4:
	if _smash_t > 0.0:
		return SMASH_POSE
	match pose:
		Pose.SLAM:
			return SLAM_POSE * ease(progress, 0.4)
		Pose.ROAR:
			return ROAR_POSE * minf(progress * 3.0, 1.0)
		Pose.MEDITATE:
			return MEDITATE_POSE * minf(progress * 3.0, 1.0)
		Pose.REST:
			return REST_POSE
	return Vector4.ZERO


## Oberkoerper (Rumpf, Kopf, Arme) dreht um die Huefte, Glieder um ihre Gelenke.
func _apply(move: float) -> void:
	var swing := sin(_phase)
	var bob := (absf(swing) * BOB * move + sin(_t * BREATH.x) * BREATH.y) * _scale
	var lean := _pose.z + _flinch_t / FLINCH.x * FLINCH.y
	var upper := _about(Basis(Vector3.RIGHT, lean), _hip).translated(Vector3.UP * bob)
	_place("Torso", upper)
	_place("Kopf", upper * _about(Basis(Vector3.RIGHT, _pose.w), _neck))
	for side: float in [-1.0, 1.0]:
		var arm := "ArmL" if side < 0.0 else "ArmR"
		var arm_basis := Basis(Vector3.RIGHT, _pose.x - swing * side * ARM_SWING * move) \
				* Basis(Vector3.BACK, _pose.y * side)
		_place(arm, upper * _about(arm_basis, _joint[arm]))
		var leg := "BeinL" if side < 0.0 else "BeinR"
		_place(leg, _about(Basis(Vector3.RIGHT, swing * side * LEG_SWING * move), _joint[leg]))


static func _about(basis: Basis, pivot: Vector3) -> Transform3D:
	return Transform3D(basis, pivot) * Transform3D(Basis(), -pivot)


func _place(part: String, xf: Transform3D) -> void:
	(_parts[part] as MeshInstance3D).transform = xf * _rest[part]
