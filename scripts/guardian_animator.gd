class_name GuardianAnimator
extends Node
## Prozedurale Animation des Guardian-Modells (assets/models/guardian.glb, Skelett nach
## SkeletonProfileHumanoid). Liest nur den Zustand des GuardianControllers und posed die Knochen:
##   Boden ...... Idle-Atmen, Lauf-/Sprint-Zyklus (Schrittlaenge waechst mit dem Tempo), Lande-Federn
##   Luft ....... Sprung (Knie angezogen) -> Fall (Arme aus, Beine locker)
##   Seil ....... Hand am Seil zum Anker, Beine pendeln nach, Koerper kippt mit dem Schwung
##   Anflug ..... Combat-Seil am Gegner: gestreckter Sturzflug, Klinge zurueckgezogen
##   Wall-Run ... Fuesse an der Wand, Koerper kippt weg, Hand stuetzt an der Wand ab
##   Slash ...... 3 Combo-Varianten (Vorhand, Rueckhand, Ueberkopf), ab hohem Tempo mit Korkenzieher-Drehung
##   Schal ...... weht mit der Geschwindigkeit nach hinten und flattert
## Die Knochen werden pro Frame in _process gesetzt (nur Visuals, keine Physik).
## Rotation um X: Glieder positiv = nach vorne, Wirbelsaeule positiv = nach hinten.

## Wie schnell die Pose der Ziel-Pose folgt (1/s).
@export var pose_sharpness := 14.0
## Schrittlaenge (m) beim Laufen ... und zusaetzlich pro m/s Tempo.
@export var stride_base := 1.1
@export var stride_per_mps := 0.06
## Ab diesem Schlag-Tempo (m/s) wird der Slash zur Korkenzieher-Drehung.
@export var spin_slash_speed := 28.0
## Maximale Koerper-Neigung in Flugrichtung (rad) am Seil / im Anflug.
@export var max_flight_pitch := 1.25
## Seil in der Luft losgelassen ab diesem Tempo (m/s) -> Salto (nur Optik).
@export var flip_min_speed := 18.0
@export var flip_time := 0.5

const LEFT := ["LeftUpperArm", "LeftLowerArm", "LeftHand"]
const RIGHT := ["RightUpperArm", "RightLowerArm", "RightHand"]
## Klinge relativ zur rechten Hand: Griff in der Faust, Klinge zeigt nach vorne.
## Abstand Kapsel-Mitte -> Fusssohle (Modell sitzt bei y = -0.9).
const FEET_BELOW_CENTER := 0.9
const KNIFE_GRIP := Transform3D(Basis.IDENTITY, Vector3(0, -0.07, -0.02))
## Wall-Run: Neigung weg von der Wand (rad), Fuesse rutschen so weit zur Wand (m, Kapsel-Radius),
## Hand greift so weit seitlich zur Wand (m ab Kapsel-Mitte).
const WALL_LEAN := 0.45
const WALL_FOOT_SHIFT := 0.35
const WALL_HAND_REACH := 1.0
## Ernte: Hocke (Huefte runter, m) und Saege-Zuege des Klingen-Arms je Ernte.
const HARVEST_CROUCH := 0.35
const HARVEST_STROKES := 2.0

var guardian: GuardianController
var skeleton: Skeleton3D
## Kipp-Knoten (Koerper-Neigung um den Schwerpunkt), Eltern des Modells.
var rig: Node3D

## Knochen-Index -> aktuelle Rotation (geglaettet)
var _cur := {}
var _target := {}
var _phase := 0.0
var _hips_y := 0.0
var _land_t := 1.0
var _land_strength := 0.0
var _was_floor := true
var _fall_speed := 0.0
var _clock := 0.0
var _rig_tilt := Vector3.ZERO
var _prev_vel := Vector3.ZERO
var _lat_acc := 0.0
## Korkenzieher-Drehung des aktuellen Slashs (rad, ungeglaettet).
var _spin := 0.0
## 1 = Koerper kippt um die Fuesse (Boden), 0 = um den Schwerpunkt (Luft/Seil).
var _foot_pivot := 1.0
## Salto nach dem Loslassen: Fortschritt (s), -1 = keiner.
var _flip_t := -1.0
var _flip_angle := 0.0
## Seitlicher Versatz des Modells zur Wand (Modellraum x, m) – Fuesse setzen an der Wand auf.
var _wall_shift := 0.0
var _wall_shift_cur := 0.0


func _ready() -> void:
	guardian = get_parent() as GuardianController
	rig = guardian.get_node_or_null("Visual/Rig") as Node3D
	if rig:
		skeleton = rig.find_children("*", "Skeleton3D", true, false).front() as Skeleton3D \
				if not rig.find_children("*", "Skeleton3D", true, false).is_empty() else null
	if skeleton:
		for i in skeleton.get_bone_count():
			_cur[i] = Quaternion.IDENTITY
		_attach_knife.call_deferred()
	guardian.hook_released.connect(_on_hook_released)


## Seil in voller Fahrt in der Luft losgelassen (kein anderes Seil mehr) -> Salto vorwaerts.
func _on_hook_released(h: GrappleHook) -> void:
	if h.combat or guardian.is_on_floor() or guardian.hooks_out() > 0 \
			or guardian.velocity.length() < flip_min_speed:
		return
	_flip_t = 0.0


## Third-Person-Klinge in die rechte Hand haengen (BoneAttachment3D folgt dem Knochen ohne Verzoegerung).
## Deferred: der Guardian holt sich KnifePivot erst in seinem _ready.
func _attach_knife() -> void:
	var hand := BoneAttachment3D.new()
	hand.name = "RightHandSocket"
	hand.bone_name = "RightHand"
	skeleton.add_child(hand)
	guardian.knife_tp.reparent(hand, false)
	guardian.knife_tp.transform = KNIFE_GRIP


func _process(delta: float) -> void:
	if skeleton == null or guardian == null:
		return
	_clock += delta
	_target.clear()
	_hips_y = 0.0
	_wall_shift = 0.0
	var vel := guardian.velocity
	var local_vel := _to_model(vel)
	_track_landing(delta)
	_lat_acc = lerpf(_lat_acc, _to_model(vel - _prev_vel).x / maxf(delta, 0.001), 1.0 - exp(-6.0 * delta))
	_prev_vel = vel
	var tilt := Vector3.ZERO
	if guardian.combat_hook() != null:
		tilt = _pose_dash(vel)
	elif guardian.is_slamming():
		tilt = _pose_slam()
	elif guardian.is_harvesting():
		tilt = _pose_harvest()
	elif guardian.state == GuardianController.State.HOOKED:
		tilt = _pose_rope(vel, delta)
	elif guardian.state == GuardianController.State.WALLRUN:
		tilt = _pose_wallrun(local_vel, delta)
	elif guardian.is_on_floor():
		tilt = _pose_ground(local_vel, delta)
	else:
		tilt = _pose_air(vel)
	tilt += _pose_slash()
	_pose_flip(delta)
	_pose_scarf(local_vel)
	var grounded := guardian.is_on_floor() or guardian.state == GuardianController.State.WALLRUN
	_foot_pivot = lerpf(_foot_pivot, 1.0 if grounded else 0.0, 1.0 - exp(-10.0 * delta))
	_apply(delta, tilt)


# --- Hilfen ---------------------------------------------------------------
## Welt-Richtung -> Modellraum (Yaw der Visual-Node, Blick = -Z).
func _to_model(v: Vector3) -> Vector3:
	return guardian.visual.global_basis.inverse() * v


func _rot(bone: String, euler: Vector3) -> void:
	var i := skeleton.find_bone(bone)
	if i >= 0:
		_target[i] = Quaternion.from_euler(euler)


func _add_rot(bone: String, euler: Vector3) -> void:
	var i := skeleton.find_bone(bone)
	if i >= 0:
		_target[i] = _target.get(i, Quaternion.IDENTITY) * Quaternion.from_euler(euler)


## Beide Seiten spiegeln: Seite s = -1 links / +1 rechts, Z- und Y-Anteil gespiegelt.
func _mirror(bone: String, euler: Vector3) -> void:
	_rot("Left" + bone, Vector3(euler.x, -euler.y, -euler.z))
	_rot("Right" + bone, euler)


func _track_landing(delta: float) -> void:
	var on_floor := guardian.is_on_floor()
	if not on_floor:
		_fall_speed = maxf(-guardian.velocity.y, 0.0) if guardian.velocity.y < 0.0 else 0.0
	elif not _was_floor:
		_land_strength = clampf(_fall_speed / 25.0, 0.15, 1.0)
		_land_t = 0.0
	_was_floor = on_floor
	_land_t = minf(_land_t + delta, 1.0)


# --- Posen ----------------------------------------------------------------
func _pose_ground(lv: Vector3, delta: float) -> Vector3:
	var speed := Vector2(lv.x, lv.z).length()
	var breath := sin(_clock * 2.2)
	if speed < 0.6:
		_rot("Spine", Vector3(0.03 + breath * 0.015, 0, 0))
		_rot("Chest", Vector3(breath * 0.02, 0, 0))
		_mirror("UpperArm", Vector3(0.05, 0, 0.12))
		_mirror("LowerArm", Vector3(0.25, 0, 0))
		_mirror("UpperLeg", Vector3(0.05, 0, 0.04))
		_mirror("LowerLeg", Vector3(-0.1, 0, 0))
		_mirror("Foot", Vector3(0.05, 0, 0))
		_hips_y = -0.02
	else:
		_run_cycle(speed, delta, 1.0)
	var land := (1.0 - smoothstep(0.0, 0.25, _land_t)) * _land_strength
	if land > 0.0:
		_hips_y -= land * 0.22
		_add_rot("LeftUpperLeg", Vector3(land * 0.9, 0, 0))
		_add_rot("RightUpperLeg", Vector3(land * 0.9, 0, 0))
		_add_rot("LeftLowerLeg", Vector3(-land * 1.6, 0, 0))
		_add_rot("RightLowerLeg", Vector3(-land * 1.6, 0, 0))
		_add_rot("Spine", Vector3(-land * 0.4, 0, 0))
	# Neigung: nach vorne mit dem Tempo, in Kurven seitlich. Die Beine gleichen die Neigung aus,
	# damit der Schrittzyklus unter dem Koerper bleibt.
	var lean := clampf(speed / 30.0, 0.0, 1.0) * 0.28
	_add_rot("LeftUpperLeg", Vector3(lean, 0, 0))
	_add_rot("RightUpperLeg", Vector3(lean, 0, 0))
	return Vector3(-lean, 0, clampf(-_lat_acc * 0.012, -0.35, 0.35))


## Lauf-/Sprint-Zyklus. k = Amplitude (Wall-Run nutzt einen eigenen Faktor).
func _run_cycle(speed: float, delta: float, k: float) -> void:
	var stride := stride_base + speed * stride_per_mps
	_phase = fposmod(_phase + speed * delta / stride * PI, TAU)
	var s := sin(_phase)
	var amp := clampf(0.45 + speed * 0.02, 0.45, 0.85) * k
	var sprint := clampf((speed - 10.0) / 12.0, 0.0, 1.0)
	_rot("LeftUpperLeg", Vector3(s * amp, 0, 0.02))
	_rot("RightUpperLeg", Vector3(-s * amp, 0, -0.02))
	# Knie beugt beim Zurueckschwingen (Unterschenkel nach hinten = negativ)
	_rot("LeftLowerLeg", Vector3(-maxf(-cos(_phase), 0.0) * amp * 1.6 - 0.15, 0, 0))
	_rot("RightLowerLeg", Vector3(-maxf(cos(_phase), 0.0) * amp * 1.6 - 0.15, 0, 0))
	_rot("LeftFoot", Vector3(-s * 0.2, 0, 0))
	_rot("RightFoot", Vector3(s * 0.2, 0, 0))
	# Arme gegengleich; beim Sprint "Ninja-Run" mit nach hinten gezogenen Armen
	var arm := amp * 0.8
	_rot("LeftUpperArm", Vector3(lerpf(-s * arm, -0.9, sprint), 0, lerpf(-0.1, -0.35, sprint)))
	_rot("RightUpperArm", Vector3(lerpf(s * arm, -0.9, sprint), 0, lerpf(0.1, 0.35, sprint)))
	_mirror("LowerArm", Vector3(lerpf(0.9, 0.2, sprint), 0, 0))
	_rot("Spine", Vector3(-0.1 - sprint * 0.25, s * 0.12, 0))
	_rot("Chest", Vector3(-0.05, -s * 0.15, 0))
	_rot("Head", Vector3(0.1 + sprint * 0.25, 0, 0))
	_hips_y = -absf(cos(_phase)) * 0.05 * k


func _pose_air(vel: Vector3) -> Vector3:
	var rise := clampf(vel.y / 10.0, -1.0, 1.0)
	if rise > 0.0:
		# Sprung: ein Knie hoch, das andere Bein hinten
		_rot("LeftUpperLeg", Vector3(1.0 * rise, 0, 0.05))
		_rot("LeftLowerLeg", Vector3(-1.4 * rise, 0, 0))
		_rot("RightUpperLeg", Vector3(-0.3 * rise, 0, -0.05))
		_rot("RightLowerLeg", Vector3(-0.8 * rise, 0, 0))
		_rot("LeftUpperArm", Vector3(-0.6 * rise, 0, -0.3))
		_rot("RightUpperArm", Vector3(0.8 * rise, 0, 0.3))
		_mirror("LowerArm", Vector3(0.6, 0, 0))
	else:
		var f := -rise
		_mirror("UpperArm", Vector3(0.3, 0, 0.5 + f * 0.6))
		_mirror("LowerArm", Vector3(0.4, 0, 0))
		_rot("LeftUpperLeg", Vector3(0.35 * f, 0, 0.1))
		_rot("RightUpperLeg", Vector3(-0.1 * f, 0, -0.1))
		_mirror("LowerLeg", Vector3(-0.5 - 0.3 * f, 0, 0))
		_rot("Head", Vector3(-0.15 * f, 0, 0))
		var t := _clock * 9.0
		_add_rot("LeftUpperArm", Vector3(0, 0, sin(t) * 0.08 * f))
		_add_rot("RightUpperArm", Vector3(0, 0, -sin(t) * 0.08 * f))
	return Vector3(clampf(vel.y / 40.0, -0.3, 0.2), 0, clampf(-_lat_acc * 0.01, -0.3, 0.3))


## Am Seil: die Hand der jeweiligen Huefte greift das Seil Richtung Anker.
func _pose_rope(vel: Vector3, _delta: float) -> Vector3:
	_rot("Spine", Vector3(-0.1, 0, 0))
	_mirror("UpperLeg", Vector3(0.5, 0, 0.06))
	_mirror("LowerLeg", Vector3(-0.9, 0, 0))
	_rot("LeftUpperLeg", Vector3(0.7, 0, 0.06))
	_rot("RightLowerLeg", Vector3(-1.2, 0, 0))
	_mirror("UpperArm", Vector3(0.2, 0, 0.4))
	_mirror("LowerArm", Vector3(0.6, 0, 0))
	for h in guardian.hooks:
		if h.active and not h.slack:
			_reach("Left" if h.kind == GrappleHook.Kind.HIP_LEFT else "Right", h.pivot())
	if guardian.is_turbo():
		_mirror("UpperLeg", Vector3(0.1, 0, 0.03))
		_mirror("LowerLeg", Vector3(-0.3, 0, 0))
	return _flight_tilt(vel, 0.7)


## Combat-Anflug: gestreckt wie ein Pfeil, linke Hand am Seil, Klinge weit zurueck.
func _pose_dash(vel: Vector3) -> Vector3:
	_rot("Spine", Vector3(-0.15, -0.25, 0))
	_rot("Chest", Vector3(-0.1, -0.2, 0))
	_rot("Head", Vector3(0.3, 0.3, 0))
	_rot("RightUpperArm", Vector3(-1.1, 0.3, 0.6))
	_rot("RightLowerArm", Vector3(1.3, 0, 0))
	_rot("RightHand", Vector3(0.4, 0, 0))
	_mirror("UpperLeg", Vector3(-0.15, 0, 0.05))
	_rot("LeftLowerLeg", Vector3(-0.4, 0, 0))
	_rot("RightLowerLeg", Vector3(-1.1, 0, 0))
	_mirror("Foot", Vector3(-0.6, 0, 0))
	var ch := guardian.combat_hook()
	if ch:
		_reach("Left", ch.pivot())
	return _flight_tilt(vel, 1.0)


## Slam-Sturz: Knie angezogen, Klinge mit beiden Haenden ueber dem Kopf – zum Zuschlagen bereit.
func _pose_slam() -> Vector3:
	_rot("Spine", Vector3(0.25, 0, 0))
	_rot("Chest", Vector3(0.15, 0, 0))
	_rot("Head", Vector3(-0.3, 0, 0))
	_mirror("UpperArm", Vector3(2.7, 0, 0.25))
	_mirror("LowerArm", Vector3(0.7, 0, 0))
	_mirror("UpperLeg", Vector3(1.3, 0, 0.12))
	_mirror("LowerLeg", Vector3(-2.0, 0, 0))
	_mirror("Foot", Vector3(0.4, 0, 0))
	return Vector3(0.15, 0, 0)


## Ernte: in die Hocke, Klingen-Arm saegt zweimal vor/zurueck am Boden (Kraut/Erz abschneiden).
func _pose_harvest() -> Vector3:
	var saw := sin(guardian.harvest_progress() * TAU * HARVEST_STROKES)
	_rot("Spine", Vector3(0.55, 0, 0))
	_rot("Chest", Vector3(0.25, 0, 0))
	_rot("Head", Vector3(-0.35, 0, 0))
	_mirror("UpperLeg", Vector3(1.4, 0, 0.18))
	_mirror("LowerLeg", Vector3(-2.1, 0, 0))
	_mirror("Foot", Vector3(0.6, 0, 0))
	_rot("RightUpperArm", Vector3(1.1 + 0.35 * saw, 0, -0.2))
	_rot("RightLowerArm", Vector3(0.5 - 0.3 * saw, 0, 0))
	_rot("LeftUpperArm", Vector3(0.9, 0, 0.3))
	_hips_y = -HARVEST_CROUCH
	return Vector3.ZERO


## Wall-Run: Fuesse stemmen sich gegen die Wand, der Koerper kippt von ihr WEG (Kopf nach aussen) –
## wie beim echten Wandlauf, bei dem die Beine den Druck gegen die Wand aufbauen. Die wandseitige Hand
## stuetzt sich an der Wand ab, der aeussere Arm balanciert.
func _pose_wallrun(lv: Vector3, delta: float) -> Vector3:
	var speed := Vector2(lv.x, lv.z).length()
	_run_cycle(speed, delta, 0.8)
	var n_world := guardian.wall_normal()
	var n := _to_model(n_world)
	var wall_side := -signf(n.x) if absf(n.x) > 0.01 else 1.0
	var inner := "Right" if wall_side > 0.0 else "Left"
	var outer := "Left" if wall_side > 0.0 else "Right"
	var forward := -guardian.visual.global_basis.z
	_reach(inner, guardian.global_position - n_world * WALL_HAND_REACH + Vector3.UP * 0.5 + forward * 0.3)
	_rot(outer + "UpperArm", Vector3(0.2, 0, -0.9 * wall_side))
	_rot(outer + "LowerArm", Vector3(0.4, 0, 0))
	_wall_shift = wall_side * WALL_FOOT_SHIFT
	return Vector3(-0.2, 0, WALL_LEAN * wall_side)


## Arm (Seite "Left"/"Right") zeigt auf einen Weltpunkt (Seil-Anker).
func _reach(side: String, world_point: Vector3) -> void:
	var upper := skeleton.find_bone(side + "UpperArm")
	var parent := skeleton.get_bone_parent(upper)
	var shoulder_world := skeleton.global_transform * skeleton.get_bone_global_pose(upper).origin
	var dir := world_point - shoulder_world
	if dir.length() < 0.01:
		return
	var parent_basis := (skeleton.global_basis * skeleton.get_bone_global_pose(parent).basis).orthonormalized()
	var local := (parent_basis.inverse() * dir).normalized()
	_target[upper] = Quaternion(Vector3.DOWN, local)
	_rot(side + "LowerArm", Vector3(0.15, 0, 0))
	_rot(side + "Hand", Vector3(0.3, 0, 0))


## Koerper kippt in Flugrichtung (Pitch nach Steigung/Tempo, Rollen in Kurven).
func _flight_tilt(vel: Vector3, k: float) -> Vector3:
	var speed := vel.length()
	var forward := clampf(speed / 40.0, 0.0, 1.0)
	var climb := atan2(vel.y, maxf(Vector2(vel.x, vel.z).length(), 0.1))
	var pitch := -forward * max_flight_pitch * k + climb * 0.5 * forward
	return Vector3(clampf(pitch, -max_flight_pitch, 0.6), 0, clampf(-_lat_acc * 0.015, -0.6, 0.6))


## Slash-Ebene: drei Combo-Varianten, darueber bei hohem Tempo eine Korkenzieher-Drehung.
## Je Variante zeigt der Schwertarm durch drei Richtungen (Schulterraum): ausholen -> Mitte -> durchziehen.
## Der Weg ueber die Mitte erzwingt den Bogen vor dem Koerper (kein Abkuerzen hinten herum).
const SLASH_KEYS := [
	# [ausholen, Mitte, durchgezogen, Rumpf-Drehung ausholen/durch (Y), Rumpf-Beugung ausholen/durch (X)]
	[Vector3(1.0, 0.25, 0.35), Vector3(0.1, 0.1, -1.0), Vector3(-0.8, -0.1, -0.5), Vector2(-0.6, 0.7), Vector2(0.0, -0.15)],
	[Vector3(-0.6, 0.45, -0.55), Vector3(0.2, 0.05, -1.0), Vector3(1.0, -0.15, -0.2), Vector2(0.6, -0.7), Vector2(0.0, -0.15)],
	[Vector3(0.2, 1.0, 0.35), Vector3(0.15, 0.3, -1.0), Vector3(0.1, -0.75, -0.6), Vector2(0.0, 0.0), Vector2(0.3, -0.5)],
]


func _pose_slash() -> Vector3:
	_spin = 0.0
	_flip_angle = 0.0
	var p := guardian.knife.swing_progress
	if p < 0.0:
		return Vector3.ZERO
	var combo := maxi(guardian.knife.combo_index, 0) % 3
	var keys: Array = SLASH_KEYS[combo]
	# 0..0.18 ausholen, 0.18..0.45 durchziehen (schnell, ease-out), ab 0.6 zurueck in die Grundpose
	var wind := smoothstep(0.0, 0.18, p)
	var strike := ease(clampf((p - 0.18) / 0.27, 0.0, 1.0), 0.4)
	var hold := 1.0 - smoothstep(0.6, 1.0, p)
	var dir: Vector3 = (keys[0] as Vector3).normalized()
	if strike > 0.0:
		dir = (keys[0] as Vector3).normalized().slerp((keys[1] as Vector3).normalized(), minf(strike * 2.0, 1.0))
		if strike > 0.5:
			dir = (keys[1] as Vector3).normalized().slerp((keys[2] as Vector3).normalized(), strike * 2.0 - 1.0)
	var arm := Quaternion.IDENTITY.slerp(Quaternion(Vector3.DOWN, dir), wind * hold)
	_target[skeleton.find_bone("RightUpperArm")] = arm
	_rot("RightLowerArm", Vector3(lerpf(1.4, 0.15, strike) * wind * hold, 0, 0))
	_rot("RightHand", Vector3(lerpf(0.6, -0.2, strike) * hold, 0, 0))
	var twist: Vector2 = keys[3]
	var bend: Vector2 = keys[4]
	_add_rot("Spine", Vector3(lerpf(bend.x, bend.y, strike), lerpf(twist.x, twist.y, strike), 0) * wind * hold)
	_add_rot("Chest", Vector3(0, lerpf(twist.x, twist.y, strike) * 0.5, 0) * wind * hold)
	# Gegenarm zur Balance
	_rot("LeftUpperArm", Vector3(0.5, 0, -0.7) * hold)
	_rot("LeftLowerArm", Vector3(1.0, 0, 0) * hold)
	if guardian.knife.swing_speed() >= spin_slash_speed:
		# High-Speed: ganzer Koerper dreht sich einmal um die Flugachse (Korkenzieher)
		_spin = smoothstep(0.1, 0.6, p) * TAU * (-1.0 if combo % 2 == 0 else 1.0)
	return Vector3(-0.25 * strike * hold, 0, 0)


## Salto: Knie anziehen, Koerper einmal nach vorne drehen. Bricht ab bei Boden, Seil oder Schlag.
func _pose_flip(delta: float) -> void:
	if _flip_t < 0.0:
		return
	if guardian.is_on_floor() or guardian.any_hook_active() or guardian.knife.swing_progress >= 0.0:
		_flip_t = -1.0
		return
	_flip_t += delta
	var t := clampf(_flip_t / flip_time, 0.0, 1.0)
	if t >= 1.0:
		_flip_t = -1.0
		return
	var tuck := sin(t * PI)
	_mirror("UpperLeg", Vector3(1.6 * tuck, 0, 0.1))
	_mirror("LowerLeg", Vector3(-2.2 * tuck, 0, 0))
	_mirror("UpperArm", Vector3(0.8 * tuck, 0, 0.3))
	_mirror("LowerArm", Vector3(1.4 * tuck, 0, 0))
	_rot("Spine", Vector3(-0.5 * tuck, 0, 0))
	# Direkt (ungeglaettet) -> volle Umdrehung ohne Nachziehen
	_flip_angle = -TAU * ease(t, -1.8)


func _pose_scarf(lv: Vector3) -> void:
	var speed := lv.length()
	var lift := clampf(speed / 25.0, 0.0, 1.0)
	var flutter := sin(_clock * (6.0 + speed * 0.4)) * (0.08 + lift * 0.25)
	var side := clampf(-lv.x / 20.0, -0.6, 0.6)
	_rot("Scarf1", Vector3(-lift * 0.9 + flutter * 0.3, 0, side * 0.5))
	_rot("Scarf2", Vector3(-lift * 0.35 + flutter, 0, side * 0.3))
	_rot("Scarf3", Vector3(-lift * 0.2 - flutter * 1.2, 0, side * 0.3))


# --- Anwenden -------------------------------------------------------------
func _apply(delta: float, tilt: Vector3) -> void:
	var k := 1.0 - exp(-pose_sharpness * delta)
	var slashing := guardian.knife.swing_progress >= 0.0
	for i: int in _cur:
		var goal: Quaternion = _target.get(i, Quaternion.IDENTITY)
		# Slash-Knochen ohne Glaettung -> knackiger Schlag
		var kk := 1.0 if slashing and _is_slash_bone(i) else k
		_cur[i] = (_cur[i] as Quaternion).slerp(goal, kk)
		skeleton.set_bone_pose_rotation(i, _cur[i])
	var hips := skeleton.find_bone("Hips")
	skeleton.set_bone_pose_position(hips, skeleton.get_bone_rest(hips).origin + Vector3.UP * _hips_y)
	# Koerper-Neigung: Pitch/Roll geglaettet, Slash-Drehung direkt
	_rig_tilt = _rig_tilt.lerp(tilt, 1.0 - exp(-8.0 * delta))
	rig.rotation = Vector3(_rig_tilt.x + _flip_angle, 0, _rig_tilt.z + _spin)
	# Am Boden um die Fuesse kippen (Fuesse bleiben stehen), in der Luft um den Schwerpunkt.
	var feet := Vector3.DOWN * FEET_BELOW_CENTER
	_wall_shift_cur = lerpf(_wall_shift_cur, _wall_shift, 1.0 - exp(-10.0 * delta))
	rig.position = (feet - rig.basis * feet) * _foot_pivot + Vector3.RIGHT * _wall_shift_cur


func _is_slash_bone(i: int) -> bool:
	var n := skeleton.get_bone_name(i)
	return n.begins_with("Right") and n.contains("Arm")
