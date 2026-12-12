class_name FireSpiritCompanion
extends Node3D
## Feuer-Spirit Lv. 1 als Begleiter (Vertical Slice): schwebende Glut ueber der linken Schulter
## seines Guardians, sanft nachziehend. Erst sichtbar nach unlock() (Feuer-Statue).
##   - Feuer-Infusion: Messer-Treffer +infusion_damage Feuerschaden, Klinge/Trail glut-orange + Funken.
##   - Glut-Burst (spirit_burst, G / RT): AoE-Stoss um den Guardian – Schaden, Knockback, Brennen,
##     burst_cooldown Sekunden Abklingzeit.
## Elternknoten = Guardian (Komponente pro Guardian, kein Singleton).

signal unlocked_changed(on: bool)
signal burst_fired

const FIRE_COLOR := Color("#f97316")
const GOLD_COLOR := Color("#facc15")
## Schulter-Platz relativ zur Blickrichtung (links, oben, leicht hinten).
const SHOULDER := Vector3(-0.75, 1.35, 0.35)
const FOLLOW_SHARPNESS := 7.0
const BOB_HEIGHT := 0.12
const BURST_FX_TIME := 0.35
const SPARK_AMOUNT := 24

@export var infusion_damage := 5.0
@export var burst_cooldown := 8.0
@export var burst_radius := 6.0
@export var burst_damage := 12.0
@export var burst_knockback := 14.0
@export var burn_dps := 4.0
@export var burn_time := 3.0

var unlocked := false
var cooldown_left := 0.0

var _guardian: GuardianController
var _core: MeshInstance3D
var _light: OmniLight3D
var _sparks: CPUParticles3D
var _t := 0.0


func _ready() -> void:
	_guardian = get_parent() as GuardianController
	top_level = true
	_build_visual()
	visible = false


func _build_visual() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = FIRE_COLOR.lerp(GOLD_COLOR, 0.35)
	mat.emission_enabled = true
	mat.emission = FIRE_COLOR
	mat.emission_energy_multiplier = 4.0
	var sphere := SphereMesh.new()
	sphere.radius = 0.13
	sphere.height = 0.26
	sphere.material = mat
	_core = MeshInstance3D.new()
	_core.mesh = sphere
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)
	_light = OmniLight3D.new()
	_light.light_color = FIRE_COLOR
	_light.omni_range = 5.0
	_light.light_energy = 1.4
	add_child(_light)
	add_child(_make_embers(mat))


## Aufsteigende Glut-Partikel (die "Flamme" des Spirits).
func _make_embers(mat: Material) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.02
	mesh.height = 0.04
	mesh.material = mat
	p.mesh = mesh
	p.amount = 16
	p.lifetime = 0.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0, 1.5, 0)
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.8
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	return p


## Statue erweckt: Begleiter erscheint, Messer bekommt die Feuer-Infusion.
func unlock() -> void:
	if unlocked:
		return
	unlocked = true
	visible = true
	_guardian.knife.set_infusion(infusion_damage, FIRE_COLOR)
	_add_blade_sparks()
	global_position = _shoulder_point()
	unlocked_changed.emit(true)


## Funken an der Third-Person-Klinge (Glut-Trail ergaenzt den farbigen Slash-Trail).
func _add_blade_sparks() -> void:
	var blade := _guardian.knife_tp.get_node_or_null("Blade") as Node3D
	if blade == null or blade.has_node("FireSparks"):
		return
	_sparks = _make_embers(_core.mesh.surface_get_material(0))
	_sparks.name = "FireSparks"
	_sparks.amount = SPARK_AMOUNT
	_sparks.lifetime = 0.3
	_sparks.scale_amount_max = 0.7
	_sparks.local_coords = false
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_sparks.emission_box_extents = Vector3(0.03, 0.05, 0.3)
	blade.add_child(_sparks)


func cooldown_ratio() -> float:
	return 1.0 - cooldown_left / burst_cooldown if burst_cooldown > 0.0 else 1.0


func is_burst_ready() -> bool:
	return unlocked and cooldown_left <= 0.0


func _physics_process(delta: float) -> void:
	cooldown_left = maxf(cooldown_left - delta, 0.0)
	if Input.is_action_just_pressed("spirit_burst") and not _guardian.controls_locked:
		try_burst()


## Glut-Burst: alle Treffer-Empfaenger im Radius – Schaden, Stoss nach aussen, Brennen.
func try_burst() -> bool:
	if not is_burst_ready():
		return false
	cooldown_left = burst_cooldown
	var center := _guardian.global_position
	for target in _targets_in_radius(center):
		var dir := (target.global_position - center)
		dir.y = 0.0
		dir = dir.normalized() if dir.length() > 0.01 else -_guardian.global_basis.z
		target.take_hit(burst_damage, dir, _guardian)
		if target is CharacterBody3D:
			(target as CharacterBody3D).velocity += dir * burst_knockback + Vector3.UP * 4.0
		if target.has_method("ignite"):
			target.ignite(burn_dps, burn_time)
	_play_burst_fx(center)
	burst_fired.emit()
	return true


func _targets_in_radius(center: Vector3) -> Array[Node3D]:
	var shape := SphereShape3D.new()
	shape.radius = burst_radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, center)
	q.exclude = [_guardian.get_rid()]
	var out: Array[Node3D] = []
	for r: Dictionary in _guardian.get_world_3d().direct_space_state.intersect_shape(q, 32):
		var n := r.collider as Node3D
		if n and n.has_method("take_hit") and not out.has(n):
			out.append(n)
	return out


## Expandierende Glut-Kugel + Licht-Blitz.
func _play_burst_fx(center: Vector3) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(FIRE_COLOR, 0.45)
	mat.emission_enabled = true
	mat.emission = FIRE_COLOR
	var sphere := SphereMesh.new()
	sphere.material = mat
	var fx := MeshInstance3D.new()
	fx.mesh = sphere
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx.top_level = true
	add_child(fx)
	fx.global_position = center
	fx.scale = Vector3.ONE * 0.5
	var tw := fx.create_tween().set_parallel()
	tw.tween_property(fx, "scale", Vector3.ONE * burst_radius * 2.0, BURST_FX_TIME)
	tw.tween_property(mat, "albedo_color:a", 0.0, BURST_FX_TIME)
	tw.chain().tween_callback(fx.queue_free)
	_light.light_energy = 8.0


func _shoulder_point() -> Vector3:
	var base := _guardian.get_global_transform_interpolated().origin
	return base + Basis(Vector3.UP, _guardian.view_yaw()) * SHOULDER


func _process(delta: float) -> void:
	if not unlocked:
		return
	_t += delta
	var goal := _shoulder_point() + Vector3.UP * sin(_t * 2.2) * BOB_HEIGHT
	global_position = global_position.lerp(goal, 1.0 - exp(-FOLLOW_SHARPNESS * delta))
	_light.light_energy = lerpf(_light.light_energy, 1.4 + 0.3 * sin(_t * 9.0), 1.0 - exp(-6.0 * delta))
	_core.scale = Vector3.ONE * (1.0 + 0.1 * sin(_t * 7.0))
