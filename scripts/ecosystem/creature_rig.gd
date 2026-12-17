class_name CreatureRig
extends MeshInstance3D
## Koerper eines Tiers mit prozeduraler Animation (wie GuardianAnimator beim Guardian). Dieser Knoten ist der
## Rumpf (facettierte Brocken, direktes Kind der Creature -> StatusEffects tintet ihn); Kopf, Beine und Fluegel
## haengen als Kind-Meshes an ihren Gelenken und teilen das Material. Creature ruft animate() in _process,
## Biss und Treffer kommen als Ereignis (bite/hit).
## Boden: Beine schwingen diagonal im Takt des Tempos, der Rumpf wippt und schaukelt; im Stand atmet er und
##   der Kopf nickt (grasen); Telegraph = Kopf hoch gereckt; Biss = Kopf stoesst vor; Klettern = steil an der Wand.
## Luft: Fluegelschlag, die Nase folgt der Bahn; Telegraph = Fluegel hoch gespannt; Sturz = Fluegel angelegt;
##   betaeubt am Boden = auf der Seite, Fluegel haengen.

enum Mode { WALK, CLING, FLY, DIVE, DOWN }

## Rumpf je Art (feste Teile, ein Mesh): [Ausdehnung (Breite, Hoehe, Laenge), Mitte]. Einheitsgroesse
## (body_size skaliert), Boden bei y = -0.5, vorne = +z.
const TRUNK := {
	"neutral": [[Vector3(0.75, 0.6, 1.15), Vector3(0, 0.05, 0)]],
	"pack": [[Vector3(0.8, 0.65, 1.05), Vector3(0, 0.1, 0)], [Vector3(0.14, 0.5, 0.14), Vector3(0, 0.5, 0.1)],
			[Vector3(0.12, 0.4, 0.12), Vector3(0, 0.46, -0.25)]],
	"flyer": [[Vector3(0.4, 0.35, 1.1), Vector3.ZERO], [Vector3(0.22, 0.06, 0.5), Vector3(0, 0.02, -0.7)]],
}
const LEG_NEUTRAL := Vector3(0.13, 0.34, 0.13)
const LEG_PACK := Vector3(0.15, 0.38, 0.15)
## Glieder: [Rolle, Ausdehnung, Gelenk]. Beine haengen nach unten (Reihenfolge vorn, vorn, hinten, hinten –
## diagonal gepaart), der Kopf ragt nach vorn, Fluegel zur Seite ihres Gelenks.
const LIMBS := {
	"neutral": [["head", Vector3(0.42, 0.38, 0.45), Vector3(0, 0.1, 0.45)],
			["leg", LEG_NEUTRAL, Vector3(0.27, -0.16, 0.33)], ["leg", LEG_NEUTRAL, Vector3(-0.27, -0.16, 0.33)],
			["leg", LEG_NEUTRAL, Vector3(0.27, -0.16, -0.33)], ["leg", LEG_NEUTRAL, Vector3(-0.27, -0.16, -0.33)]],
	"pack": [["head", Vector3(0.48, 0.42, 0.48), Vector3(0, 0.2, 0.42)],
			["leg", LEG_PACK, Vector3(0.3, -0.12, 0.3)], ["leg", LEG_PACK, Vector3(-0.3, -0.12, 0.3)],
			["leg", LEG_PACK, Vector3(0.3, -0.12, -0.3)], ["leg", LEG_PACK, Vector3(-0.3, -0.12, -0.3)]],
	"flyer": [["head", Vector3(0.26, 0.22, 0.3), Vector3(0, 0.05, 0.5)],
			["wing", Vector3(0.95, 0.07, 0.6), Vector3(0.15, 0.08, 0.05)],
			["wing", Vector3(0.95, 0.07, 0.6), Vector3(-0.15, 0.08, 0.05)]],
}
const SEGMENTS := 7
const ROUGHNESS := 0.25
## Hoehe des Einheits-Brockens (OrganicMesh.boulder: Hoehe = 1,4 x Radius, Radius 0.5).
const BOULDER_HEIGHT := 0.7

## Gang: Schrittlaenge (je Einheitsgroesse), Tempo fuer vollen Ausschlag (m/s), Beinschwung (rad),
## Wippen (Anteil der Groesse), Schaukeln (rad).
const STRIDE := 1.1
const WALK_REF := 3.0
const LEG_SWING := 0.7
const BOB := 0.06
const SWAY := 0.08
## Stand: Atmen (Frequenz rad/s, Hub) und Grasen/Nicken (Frequenz rad/s, Winkel rad nach unten).
const BREATH := Vector2(2.2, 0.025)
const GRAZE := Vector2(0.6, 0.35)
## Telegraph: Kopf hoch (rad). Biss: Dauer (s), Kopfstoss (rad). Treffer: Dauer (s), Stauchung.
const REAR := 0.6
const BITE := Vector2(0.3, 0.8)
const FLINCH := Vector2(0.2, 0.2)
## Klettern: Rumpf steil an der Wand (rad).
const CLING_PITCH := 1.3
## Fluegelschlag: Frequenz (rad/s), Ausschlag, Mittellage (rad); gespannt, angelegt (Hebung, Rueckschwung),
## haengend; Seitenlage betaeubt; Nase folgt der Flugbahn (Anteil).
const FLAP := Vector3(9.0, 0.75, 0.15)
const WING_RAISE := 1.0
const WING_FOLD := Vector2(0.15, 0.9)
const WING_DROOP := -0.4
const DOWN_ROLL := 1.2
const PITCH_FOLLOW := 0.5
## Glaetten der Posen (1/s); Fluegel folgen schneller (Schlag soll nicht verschmieren).
const POSE_SPEED := 8.0
const WING_SPEED := 25.0

static var _meshes := {}

var _size := 1.0
var _head: MeshInstance3D
var _legs: Array[MeshInstance3D] = []
var _wings: Array[MeshInstance3D] = []
var _phase := 0.0
var _t := randf() * TAU
var _bite_t := 0.0
var _flinch_t := 0.0


## Rumpf + Glieder der Art kind ("neutral", "pack", "flyer") in Groesse size, alle mit mat.
static func create(kind: String, mat: Material, size: float) -> CreatureRig:
	var rig := CreatureRig.new()
	rig.name = "Body"
	rig.mesh = _mesh(kind, -1)
	rig.material_override = mat
	rig._size = size
	rig.scale = Vector3.ONE * size
	rig.position.y = size * 0.5
	var limbs: Array = LIMBS[kind]
	for i in limbs.size():
		var part := MeshInstance3D.new()
		part.mesh = _mesh(kind, i)
		part.material_override = mat
		part.position = limbs[i][2]
		rig.add_child(part)
		match limbs[i][0]:
			"head": rig._head = part
			"leg": rig._legs.append(part)
			"wing": rig._wings.append(part)
	return rig


func bite() -> void:
	_bite_t = BITE.x


func hit() -> void:
	_flinch_t = FLINCH.x


func animate(delta: float, velocity: Vector3, mode: Mode, telegraph: bool) -> void:
	_t += delta
	_bite_t = maxf(_bite_t - delta, 0.0)
	_flinch_t = maxf(_flinch_t - delta, 0.0)
	var k := minf(delta * POSE_SPEED, 1.0)
	if mode == Mode.WALK or mode == Mode.CLING:
		_animate_ground(delta, velocity, mode == Mode.CLING, k)
	else:
		_animate_air(delta, velocity, mode, telegraph, k)
	if _head != null:
		_head.rotation.x = lerpf(_head.rotation.x, _head_pitch(velocity, mode, telegraph), k)
	var f := _flinch_t / FLINCH.x * FLINCH.y
	scale = Vector3(1.0 + f, 1.0 - f, 1.0 + f) * _size


## Gang, Wippen, Atmen; beim Klettern zaehlt das Tempo die Wand hoch.
func _animate_ground(delta: float, velocity: Vector3, climbing: bool, k: float) -> void:
	var speed := velocity.length() if climbing else Vector2(velocity.x, velocity.z).length()
	var move := clampf(speed / WALK_REF, 0.0, 1.0)
	_phase += speed / (STRIDE * _size) * TAU * delta
	for i in _legs.size():
		# Diagonale Paare: vorn rechts + hinten links im Takt, die anderen beiden gegengleich.
		var offset := PI * ((i + (i >> 1)) % 2)
		_legs[i].rotation.x = sin(_phase + offset) * LEG_SWING * move
	rotation.x = lerpf(rotation.x, -CLING_PITCH if climbing else 0.0, k)
	rotation.z = sin(_phase) * SWAY * move
	var lift := absf(sin(_phase)) * BOB * move + sin(_t * BREATH.x) * BREATH.y * (1.0 - move)
	position.y = _size * (0.5 + lift)


## Fluegel je Lage; Nase folgt der Bahn, betaeubt auf der Seite.
func _animate_air(delta: float, velocity: Vector3, mode: Mode, telegraph: bool, k: float) -> void:
	var flat := Vector2(velocity.x, velocity.z).length()
	var follow := 1.0 if mode == Mode.DIVE else PITCH_FOLLOW
	var pitch := 0.0 if mode == Mode.DOWN else atan2(-velocity.y, maxf(flat, 0.1)) * follow
	rotation.x = lerpf(rotation.x, pitch, k)
	rotation.z = lerpf(rotation.z, DOWN_ROLL if mode == Mode.DOWN else 0.0, k)
	var lift := FLAP.z
	var sweep := 0.0
	if mode == Mode.DIVE:
		lift = WING_FOLD.x
		sweep = WING_FOLD.y
	elif mode == Mode.DOWN:
		lift = WING_DROOP
	elif telegraph:
		lift = WING_RAISE
	else:
		_phase += FLAP.x * delta
		lift += sin(_phase) * FLAP.y
	var kw := minf(delta * WING_SPEED, 1.0)
	for w in _wings:
		var side := signf(w.position.x)
		w.rotation.z = lerpf(w.rotation.z, lift * side, kw)
		w.rotation.y = lerpf(w.rotation.y, sweep * side, kw)
	position.y = _size * 0.5


## Positiv = Nase runter.
func _head_pitch(velocity: Vector3, mode: Mode, telegraph: bool) -> float:
	if _bite_t > 0.0:
		return sin(_bite_t / BITE.x * PI) * BITE.y
	if telegraph:
		return -REAR
	if mode == Mode.DOWN:
		return GRAZE.y
	var move := clampf(Vector2(velocity.x, velocity.z).length() / WALK_REF, 0.0, 1.0)
	return (0.5 + 0.5 * sin(_t * GRAZE.x)) * GRAZE.y * (1.0 - move)


static func _mesh(kind: String, limb: int) -> ArrayMesh:
	var key := "%s/%d" % [kind, limb]
	if not _meshes.has(key):
		_meshes[key] = _build_trunk(kind) if limb < 0 else _build_limb(LIMBS[kind][limb], limb)
	return _meshes[key]


static func _build_trunk(kind: String) -> ArrayMesh:
	var parts := []
	var trunk: Array = TRUNK[kind]
	for i in trunk.size():
		parts.append(_part(trunk[i][0], trunk[i][1], 20 + i))
	return OrganicMesh.merged(parts)


## Glied-Mesh mit dem Gelenk im Ursprung: Bein haengt nach unten, Kopf ragt nach vorn, Fluegel zur Seite.
static func _build_limb(limb: Array, seed_value: int) -> ArrayMesh:
	var extent: Vector3 = limb[1]
	var center := Vector3.ZERO
	match limb[0]:
		"leg": center = Vector3.DOWN * extent.y * 0.5
		"head": center = Vector3.BACK * extent.z * 0.4
		"wing": center = Vector3.RIGHT * signf((limb[2] as Vector3).x) * extent.x * 0.5
	return OrganicMesh.merged([_part(extent, center, 30 + seed_value)])


static func _part(extent: Vector3, center: Vector3, seed_value: int) -> Array:
	var mesh := OrganicMesh.boulder(0.5, ROUGHNESS, seed_value, Color.WHITE, SEGMENTS)
	return [mesh, Transform3D(Basis.from_scale(Vector3(extent.x, extent.y / BOULDER_HEIGHT, extent.z)), center)]
