class_name Creature
extends CharacterBody3D
## Lebewesen der Welt (passive Fauna + kleine Monster), Werte aus CreatureData.
##   GRAZE ... streift um den Spawn, flieht nach einem Treffer.
##   HUNT .... jagt den Guardian in aggro_range, Telegraph (rot) -> Biss, Leine zum Spawn.
##   FLY ..... kreist auf hover_height (bewegliches Grapple-Ziel); feindliche Flieger stossen herab.
## Alle sind anvisier- und angrappelbar (Gruppe "lock_target") und liefern Beute an den Guardian,
## der sie besiegt (Material, Spirit-Essenz, Quest-Fortschritt). Gruppe "hostile"/"passive"
## steuert das Fadenkreuz-Symbol.

signal defeated(creature: Creature)

const FLASH_TIME := 0.15
const FLEE_TIME := 3.0
const FLEE_SPEED_MULT := 1.7
const GRAVITY := 25.0
const RESPAWN_TIME := 25.0
const LEASH_MULT := 2.5
const TURN_RATE := 8.0
const WING_FLAP_HZ := 5.0
const POPUP_RISE := 2.5
const POPUP_TIME := 1.4

@export var data: CreatureData

var hp := 0.0
var home := Vector3.ZERO

var _mat: StandardMaterial3D
var _visual: Node3D
var _wings: Array[Node3D] = []
var _flash := 0.0
var _flee_t := 0.0
var _threat := Vector3.ZERO
var _wander_to := Vector3.ZERO
var _orbit := 0.0
var _windup := -1.0
var _cooldown := 0.0
var _down_t := 0.0


func _ready() -> void:
	hp = data.max_hp
	home = global_position
	_orbit = randf() * TAU
	_wander_to = home
	add_to_group("lock_target")
	add_to_group("damageable")
	add_to_group("hostile" if data.is_hostile() else "passive")
	if data.behavior == CreatureData.Behavior.FLY:
		motion_mode = MOTION_MODE_FLOATING
	_build_body()


## Ellipsoid-Rumpf + Kollision, leuchtende Augen, optional Stacheln und Fluegel (Silhouette).
func _build_body() -> void:
	var s := data.body_size
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = minf(s.x, s.y)
	shape.shape = sphere
	add_child(shape)
	_visual = Node3D.new()
	add_child(_visual)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = data.color
	_mat.emission_enabled = true
	var body := _part(SphereMesh.new(), Vector3.ZERO, s * 2.0, _mat)
	body.name = "Body"
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = data.accent
	eye_mat.emission_enabled = true
	eye_mat.emission = data.accent
	eye_mat.emission_energy_multiplier = 3.0
	for side in [-1.0, 1.0]:
		_part(SphereMesh.new(), Vector3(s.x * 0.4 * side, s.y * 0.3, -s.z * 0.85), Vector3.ONE * 0.14 * s.y / 0.5, eye_mat)
	for i in data.spikes:
		var spike := CylinderMesh.new()
		spike.top_radius = 0.0
		var z := lerpf(-s.z * 0.5, s.z * 0.6, float(i) / maxf(data.spikes - 1, 1))
		_part(spike, Vector3(0, s.y * 0.9, z), Vector3(0.25, 0.7, 0.25) * s.y / 0.5, _mat)
	if data.wings:
		for side in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.position = Vector3(s.x * 0.6 * side, s.y * 0.4, 0)
			_visual.add_child(pivot)
			var wing := MeshInstance3D.new()
			wing.mesh = BoxMesh.new()
			wing.scale = Vector3(s.x * 3.0, 0.04, s.z * 1.6)
			wing.position = Vector3(s.x * 1.5 * side, 0, 0)
			wing.material_override = eye_mat
			wing.transparency = 0.4
			pivot.add_child(wing)
			_wings.append(pivot)


func _part(mesh: PrimitiveMesh, pos: Vector3, scl: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scl * (0.5 if mesh is SphereMesh else 1.0)  # SphereMesh: Radius 0.5 -> Durchmesser 1
	mi.material_override = mat
	_visual.add_child(mi)
	return mi


# --- Ziel-Schnittstelle (Lock, Knife, Spirit) ---------------------------------
func get_lock_point() -> Vector3:
	return global_position


func get_lock_radius() -> float:
	return maxf(data.body_size.x, data.body_size.y)


func is_lockable() -> bool:
	return _down_t <= 0.0


func get_tier() -> int:
	return data.tier


func take_hit(damage: float, dir: Vector3, source: Node) -> void:
	if _down_t > 0.0:
		return
	hp -= damage
	_flash = FLASH_TIME
	_flee_t = FLEE_TIME
	_threat = (source as Node3D).global_position if source is Node3D else global_position - dir
	velocity += dir * 4.0  # kleiner Ruck – Treffer spuerbar
	if hp <= 0.0:
		_die(source)


func _die(source: Node) -> void:
	_down_t = RESPAWN_TIME
	visible = false
	collision_layer = 0
	grant_rewards(data, source, global_position, self)
	defeated.emit(self)


## Beute an den Guardian, der getroffen hat (direkt oder ueber seinen Feld-Spirit):
## Material, Essenz fuer jeden Roster-Spirit, Quest-Fortschritt + schwebende Beute-Anzeige.
static func grant_rewards(d: CreatureData, source: Node, at: Vector3, ctx: Node) -> void:
	var g := owner_guardian(source)
	if g == null or g.progress == null:
		return
	var lines: PackedStringArray = []
	for m: String in d.drops:
		g.progress.add_material(m, d.drops[m])
		lines.append("+%d %s" % [d.drops[m], g.progress.material_name(m)])
	if g.spirit_roster and d.essence > 0:
		for s in g.spirit_roster.spirits:
			g.progress.add_spirit_essence(s.element, d.essence)
		lines.append("+%d Essenz" % d.essence)
	if g.quest_log:
		g.quest_log.register(d.id, 1)
	popup(ctx, at, "\n".join(lines), d.accent)


static func owner_guardian(source: Node) -> GuardianController:
	if source is GuardianController:
		return source
	if source != null and source.has_method("guardian"):
		return source.guardian()
	return null


## Schwebender Text (Beute, Splitter), steigt auf und blendet aus.
static func popup(ctx: Node, at: Vector3, text: String, color: Color) -> void:
	if text == "" or not ctx.is_inside_tree():
		return
	var l := Label3D.new()
	l.text = text
	l.modulate = color.lightened(0.3)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 48
	l.outline_size = 10
	ctx.get_tree().root.add_child(l)
	l.global_position = at + Vector3.UP
	var tw := l.create_tween()
	tw.tween_property(l, "global_position", l.global_position + Vector3.UP * POPUP_RISE, POPUP_TIME)
	tw.parallel().tween_property(l, "modulate:a", 0.0, POPUP_TIME).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)


# --- Verhalten -------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if _down_t > 0.0:
		_tick_respawn(delta)
		return
	_flee_t = maxf(_flee_t - delta, 0.0)
	_cooldown = maxf(_cooldown - delta, 0.0)
	var target := _prey()
	match data.behavior:
		CreatureData.Behavior.GRAZE:
			_graze(delta)
		CreatureData.Behavior.HUNT:
			_hunt(target, delta)
		CreatureData.Behavior.FLY:
			_fly(target, delta)
	move_and_slide()


func _tick_respawn(delta: float) -> void:
	_down_t -= delta
	if _down_t > 0.0:
		return
	hp = data.max_hp
	global_position = home
	velocity = Vector3.ZERO
	visible = true
	collision_layer = 1
	reset_physics_interpolation()


## Guardian in Aggro-Reichweite (nur feindliche Kreaturen jagen).
func _prey() -> GuardianController:
	if not data.is_hostile() or data.aggro_range <= 0.0:
		return null
	for g in get_tree().get_nodes_in_group("guardian"):
		var gc := g as GuardianController
		if gc and gc.global_position.distance_to(global_position) <= data.aggro_range \
				and gc.global_position.distance_to(home) <= data.aggro_range * LEASH_MULT:
			return gc
	return null


func _graze(delta: float) -> void:
	var goal := _wander_to
	var speed := data.move_speed
	if _flee_t > 0.0:
		goal = global_position + (global_position - _threat).normalized() * 10.0
		speed *= FLEE_SPEED_MULT
	elif _flat(goal - global_position).length() < 1.0:
		_wander_to = home + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * data.wander_radius
	_walk_to(goal, speed, delta)


func _hunt(target: GuardianController, delta: float) -> void:
	if target == null:
		_walk_to(home if global_position.distance_to(home) > 2.0 else global_position, data.move_speed, delta)
		_windup = -1.0
		return
	var dist := global_position.distance_to(target.global_position)
	if _windup >= 0.0:
		_tick_attack(target, dist, delta)
		_walk_to(global_position, 0.0, delta)
	elif dist <= data.attack_range and _cooldown <= 0.0:
		_windup = 0.0
	else:
		_walk_to(target.global_position, data.move_speed, delta)


## Telegraph (Koerper glueht rot) -> Treffer, wenn der Guardian noch in Reichweite ist.
func _tick_attack(target: GuardianController, dist: float, delta: float) -> void:
	_windup += delta
	if _windup < data.attack_windup:
		return
	_windup = -1.0
	_cooldown = data.attack_cooldown
	if dist <= data.attack_range * 1.3:
		target.receive_hit(data.attack_damage, self)


func _walk_to(goal: Vector3, speed: float, delta: float) -> void:
	var dir := _flat(goal - global_position)
	var want := dir.normalized() * speed if dir.length() > 0.3 else Vector3.ZERO
	velocity.x = move_toward(velocity.x, want.x, speed * 4.0 * delta + 0.01)
	velocity.z = move_toward(velocity.z, want.z, speed * 4.0 * delta + 0.01)
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	_face(want, delta)


## Flieger: Kreisbahn um den Spawn (wechselnde Hoehe); feindlich -> Sturzangriff, passiv -> Flucht nach oben.
func _fly(target: GuardianController, delta: float) -> void:
	_orbit += data.move_speed / maxf(data.wander_radius, 1.0) * delta
	var goal := home + Vector3(cos(_orbit), 0.0, sin(_orbit)) * data.wander_radius
	goal.y = home.y + data.hover_height + sin(_orbit * 2.0) * 2.0
	if _flee_t > 0.0 and not data.is_hostile():
		goal = global_position + (global_position - _threat).normalized() * 6.0 + Vector3.UP * 4.0
	elif target != null:
		var dist := global_position.distance_to(target.global_position)
		if _windup >= 0.0:
			_tick_attack(target, dist, delta)
		elif dist <= data.attack_range and _cooldown <= 0.0:
			_windup = 0.0
		if _cooldown <= 0.0:
			goal = target.global_position + Vector3.UP * 0.5
	var want := (goal - global_position).limit_length(data.move_speed * 1.5)
	velocity = velocity.move_toward(want, data.move_speed * 3.0 * delta)
	_face(Vector3(velocity.x, 0, velocity.z), delta)


func _face(dir: Vector3, delta: float) -> void:
	if dir.length() < 0.1:
		return
	var yaw := atan2(-dir.x, -dir.z)
	_visual.rotation.y = lerp_angle(_visual.rotation.y, yaw, 1.0 - exp(-TURN_RATE * delta))


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


# --- Visuals ---------------------------------------------------------------
func _process(delta: float) -> void:
	if _down_t > 0.0:
		return
	_flash = maxf(_flash - delta, 0.0)
	var warn := clampf(_windup / data.attack_windup, 0.0, 1.0) if _windup >= 0.0 else 0.0
	_mat.emission = Color.WHITE * (_flash / FLASH_TIME) * 2.0 + Color(1, 0.15, 0.05) * warn * 2.5
	for i in _wings.size():
		_wings[i].rotation.z = sin(Time.get_ticks_msec() * 0.001 * TAU * WING_FLAP_HZ) * 0.6 * (1 - 2 * i)
