class_name AlphaPredator
extends TrainingGiant
## Grosses Monster / Alpha-Praedator: Riesen-Koerper mit Lock-Punkten, Element und Ruestung
## (TrainingGiant) plus klare Angriffsmuster und Rang 2 (CreatureData.tier).
## Muster (PATTERN, reihum): Telegraph TELEGRAPH_TIME (Glow wird rot) ->
##   SLAM .. Hieb vor sich (SLAM_REACH), trifft nur am Boden/in Bodennaehe,
##   WAVE .. Schockwelle um sich (WAVE_RADIUS), trifft nur Guardians AM BODEN – Springen/Schwingen weicht aus.
## Mit Starter-Waffe (Rang 1) kommt nur GuardianProgress.TIER_PENALTY des Schadens an.

const PATTERN := ["slam", "slam", "wave"]
const TELEGRAPH_TIME := 1.2
const ATTACK_PAUSE := 1.8
## Groessen bezogen auf size_scale 1.0.
const SLAM_REACH := 5.0
const SLAM_RADIUS := 6.0
const WAVE_RADIUS := 16.0
const TURN_SPEED := 0.9
const WARN_COLOR := Color(1.0, 0.1, 0.02) * 4.0
const FX_TIME := 0.35

@export var data: CreatureData

var _base_glow := Color.BLACK
var _pattern_i := 0
var _telegraph := -1.0
var _pause := ATTACK_PAUSE


func _ready() -> void:
	super()
	_base_glow = _glow


func get_tier() -> int:
	return data.tier if data else 2


func take_hit(damage: float, dir: Vector3, source: Node) -> void:
	var was_down := _down_t > 0.0
	super(damage, dir, source)
	if not was_down and _down_t > 0.0 and data:
		Creature.grant_rewards(data, source, global_position + Vector3.UP * height() * 0.6, self)


func _physics_process(delta: float) -> void:
	var g := _prey()
	if g == null or _down_t > 0.0:
		_telegraph = -1.0
		_glow = _base_glow
		return
	if _telegraph >= 0.0:
		_telegraph += delta
		_glow = _base_glow.lerp(WARN_COLOR, clampf(_telegraph / TELEGRAPH_TIME, 0.0, 1.0))
		if _telegraph >= TELEGRAPH_TIME:
			_strike(g)
		return
	_turn_towards(g.global_position, delta)
	_pause -= delta
	if _pause <= 0.0:
		_telegraph = 0.0


func _prey() -> GuardianController:
	var aggro := data.aggro_range * size_scale if data else 0.0
	for n in get_tree().get_nodes_in_group("guardian"):
		var gc := n as GuardianController
		if gc and gc.global_position.distance_to(global_position) <= aggro:
			return gc
	return null


## Langsam drehen (lesbar): Gesicht = +Z.
func _turn_towards(p: Vector3, delta: float) -> void:
	var to := p - global_position
	var yaw := atan2(to.x, to.z)
	rotation.y = rotate_toward(rotation.y, yaw, TURN_SPEED * delta)


func _strike(g: GuardianController) -> void:
	var kind: String = PATTERN[_pattern_i]
	_pattern_i = (_pattern_i + 1) % PATTERN.size()
	_telegraph = -1.0
	_pause = ATTACK_PAUSE
	_glow = _base_glow
	var s := size_scale
	var center := global_position
	var radius := WAVE_RADIUS * s
	if kind == "slam":
		center += global_basis.z * SLAM_REACH * s
		radius = SLAM_RADIUS * s
	_shock_fx(center, radius)
	if is_hit(kind, g.global_position, g.is_on_floor()):
		g.receive_hit(data.attack_damage * (1.0 if kind == "slam" else 0.5), self)


## Trifft der Angriff einen Guardian an Position p? (SLAM: Bodennaehe, WAVE: nur am Boden)
func is_hit(kind: String, p: Vector3, on_floor: bool) -> bool:
	var s := size_scale
	if kind == "wave":
		return on_floor and _flat_dist(p, global_position) <= WAVE_RADIUS * s
	var c := global_position + global_basis.z * SLAM_REACH * s
	return _flat_dist(p, c) <= SLAM_RADIUS * s and p.y - global_position.y <= height() * 0.4


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Kurzer roter Ring am Boden (Treffer-Feedback, faellt in FX_TIME aus).
func _shock_fx(center: Vector3, radius: float) -> void:
	var ring := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.height = 0.2
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 0.2, 0.05, 0.6)
	disc.material = mat
	ring.mesh = disc
	get_parent().add_child(ring)
	ring.global_position = Vector3(center.x, global_position.y + 0.15, center.z)
	ring.scale = Vector3(0.2, 1, 0.2)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(radius * 2.0, 1, radius * 2.0), FX_TIME)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, FX_TIME)
	tw.tween_callback(ring.queue_free)
