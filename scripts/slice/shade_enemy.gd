class_name ShadeEnemy
extends CharacterBody3D
## Kleiner Gegner des Vertical Slice: dunkle Silhouette mit Rot-/Violett-Akzent.
## Zwei Varianten ueber attack_style:
##   LUNGE (Schatten-Hetzer) – schnell, Akzent glueht auf, dann Sprung-Stoss nach vorn.
##   SLAM  (Schatten-Brecher) – gross, langsam, roter Boden-Ring waechst, dann Flaechenschlag.
## Ablauf: IDLE -> CHASE -> TELEGRAPH (klar sichtbar) -> ATTACK -> RECOVER. Treffer: Aufblitzen,
## Knockback, kurzer Stagger (bricht das Telegraph ab). Tod: Loot (ResourcePickup), Respawn per
## call_group("shade_enemy", "respawn") – z. B. beim Ausruhen am Lagerfeuer.
## Konventionen: Gruppen lock_target + damageable, take_hit(damage, dir, source).

enum Style { LUNGE, SLAM }
enum State { IDLE, CHASE, TELEGRAPH, ATTACK, RECOVER, STAGGER, DEAD }

const BODY_COLOR := Color("#121419")
const FLASH_TIME := 0.12
const STAGGER_TIME := 0.3
const GRAVITY := 30.0
const LUNGE_TIME := 0.25
const ATTACK_SHOW_TIME := 0.15
## Stoss auf den Guardian bei Treffer (m/s seitlich / nach oben).
const PLAYER_KNOCK := 9.0
const PLAYER_KNOCK_UP := 4.0
## Unter die Heimat gefallen (Abgrund) -> leise zurueck.
const FALL_LIMIT := 12.0
const LOOT_SPREAD := 0.9

@export var display_name := "Schatten-Hetzer"
@export var attack_style: Style = Style.LUNGE
@export var size := 1.0
@export var accent := Color("#ef4444")
@export var max_hp := 40.0
@export var move_speed := 6.5
@export var aggro_range := 20.0
## Weiter als das von der Heimat weg -> umkehren (bleibt in seinem Areal, faellt nicht in den Abgrund).
@export var leash_range := 16.0
@export var attack_range := 2.6
@export var telegraph_time := 0.6
@export var attack_damage := 12.0
@export var lunge_speed := 15.0
@export var slam_radius := 3.5
@export var recover_time := 1.1
## Knockback je Schadenspunkt (m/s), geteilt durch size.
@export var knockback_per_damage := 0.35
## Loot beim Tod: Material -> Menge.
@export var drops := {"erz_splitter": 1}

var state: State = State.IDLE
var hp := 0.0
var _home := Vector3.ZERO
var _t := 0.0
var _flash := 0.0
var _hit_done := false
var _burn_dps := 0.0
var _burn_t := 0.0
var _mat_body: StandardMaterial3D
var _mat_accent: StandardMaterial3D
var _visual: Node3D
var _ring: MeshInstance3D
var _shape: CollisionShape3D


func _ready() -> void:
	add_to_group("shade_enemy")
	add_to_group("lock_target")
	add_to_group("damageable")
	_home = global_position
	hp = max_hp
	_build_collision()
	_build_visual()


func _build_collision() -> void:
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45 * size
	cap.height = 1.5 * size
	_shape.shape = cap
	_shape.position.y = cap.height * 0.5
	add_child(_shape)


## Silhouette aus wenigen Formen: geduckter Koerper, Akzent-Augen, Dornen bzw. Hoerner.
func _build_visual() -> void:
	_mat_body = StandardMaterial3D.new()
	_mat_body.albedo_color = BODY_COLOR
	_mat_body.roughness = 0.8
	_mat_body.emission_enabled = true
	_mat_body.emission = Color.BLACK
	_mat_body.rim_enabled = true
	_mat_body.rim = 0.6
	_mat_accent = StandardMaterial3D.new()
	_mat_accent.albedo_color = accent
	_mat_accent.emission_enabled = true
	_mat_accent.emission = accent
	_mat_accent.emission_energy_multiplier = 1.5
	_visual = Node3D.new()
	_visual.scale = Vector3.ONE * size
	add_child(_visual)
	var torso := Vector3(0.8, 0.9, 1.0) if attack_style == Style.LUNGE else Vector3(1.3, 1.2, 1.0)
	_part(BoxMesh.new(), torso, Vector3(0, 0.85, 0), Vector3(0.35, 0, 0), _mat_body)
	_part(BoxMesh.new(), Vector3(0.5, 0.4, 0.5), Vector3(0, 1.3, -0.45), Vector3.ZERO, _mat_body)
	for sx in [-1.0, 1.0]:
		_part(BoxMesh.new(), Vector3(0.16, 0.08, 0.05), Vector3(0.13 * sx, 1.35, -0.71), Vector3.ZERO, _mat_accent)
		_part(BoxMesh.new(), Vector3(0.2, 0.75, 0.2), Vector3(0.3 * sx, 0.35, 0.1), Vector3.ZERO, _mat_body)
		if attack_style == Style.SLAM:  # Hoerner
			_part(PrismMesh.new(), Vector3(0.18, 0.6, 0.18), Vector3(0.3 * sx, 1.7, -0.35), Vector3(0, 0, -0.5 * sx), _mat_accent)
	if attack_style == Style.LUNGE:  # Rueckendornen
		for i in 3:
			_part(PrismMesh.new(), Vector3(0.15, 0.4, 0.15), Vector3(0, 1.35, 0.05 + 0.25 * i), Vector3(0.6, 0, 0), _mat_accent)
	_build_ring()


func _part(mesh: PrimitiveMesh, part_size: Vector3, pos: Vector3, rot: Vector3, mat: Material) -> void:
	mesh.set("size", part_size)
	mesh.material = mat
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	m.rotation = rot
	_visual.add_child(m)


## Boden-Ring: zeigt beim SLAM-Telegraph die Schlagflaeche.
func _build_ring() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(accent, 0.35)
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.04
	disc.material = mat
	_ring = MeshInstance3D.new()
	_ring.mesh = disc
	_ring.position.y = 0.05
	_ring.visible = false
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)


# --- Lock / Treffer ----------------------------------------------------------
func get_lock_point() -> Vector3:
	return _shape.global_position


func get_lock_radius() -> float:
	return 0.9 * size


func is_lockable() -> bool:
	return state != State.DEAD


func is_dead() -> bool:
	return state == State.DEAD


func take_hit(damage: float, dir: Vector3, _source: Node) -> void:
	if state == State.DEAD:
		return
	hp -= damage
	_flash = FLASH_TIME
	if hp <= 0.0:
		_die()
		return
	var push := Vector3(dir.x, 0.0, dir.z).normalized() * damage * knockback_per_damage / size
	velocity += push + Vector3.UP * minf(push.length() * 0.3, 4.0)
	_set_state(State.STAGGER)


## Glut-Burst: brennt dps Schaden pro Sekunde fuer duration Sekunden.
func ignite(dps: float, duration: float) -> void:
	_burn_dps = dps
	_burn_t = duration


func _die() -> void:
	_set_state(State.DEAD)
	_visual.visible = false
	_ring.visible = false
	_shape.set_deferred("disabled", true)
	velocity = Vector3.ZERO
	_burn_t = 0.0
	_drop_loot.call_deferred()  # nicht mitten in einer Physik-Abfrage Areas anlegen


func _drop_loot() -> void:
	var i := 0
	for id: String in drops:
		var p := ResourcePickup.new()
		p.material_id = id
		p.amount = drops[id]
		p.position = global_position + Vector3.UP * 0.2
		get_parent().add_child(p)
		var a := TAU * i / maxf(drops.size(), 1.0)
		p.pop_out(Vector3(cos(a), 0, sin(a)) * LOOT_SPREAD)
		i += 1


## Zurueck in den Ausgangszustand an der Heimat (Lagerfeuer-Rast, Neuladen).
func respawn() -> void:
	global_position = _home
	velocity = Vector3.ZERO
	hp = max_hp
	_burn_t = 0.0
	_visual.visible = true
	_shape.set_deferred("disabled", false)
	_set_state(State.IDLE)
	reset_physics_interpolation()


# --- KI ------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	_t += delta
	_tick_burn(delta)
	if state == State.DEAD:
		return
	var g := get_tree().get_first_node_in_group("guardian") as GuardianController
	match state:
		State.IDLE, State.CHASE:
			_think(g, delta)
		State.TELEGRAPH:
			_telegraph(g, delta)
		State.ATTACK:
			_attack(g, delta)
		State.RECOVER, State.STAGGER:
			_brake(delta)
			if _t >= (recover_time if state == State.RECOVER else STAGGER_TIME):
				_set_state(State.CHASE)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if global_position.y < _home.y - FALL_LIMIT:
		respawn()


func _think(g: GuardianController, delta: float) -> void:
	var to_home := _home - global_position
	var chase := g != null and _flat(g.global_position - global_position).length() < aggro_range \
			and _flat(g.global_position - _home).length() < leash_range + aggro_range * 0.5
	if not chase:
		_walk(to_home if _flat(to_home).length() > 1.0 else Vector3.ZERO, delta)
		_set_state(State.IDLE)
		return
	_set_state(State.CHASE)
	var to_g := g.global_position - global_position
	_face(to_g)
	if _flat(to_g).length() <= attack_range and absf(to_g.y) < 2.5:
		_set_state(State.TELEGRAPH)
	elif _flat(g.global_position - _home).length() > leash_range:
		_walk(Vector3.ZERO, delta)  # an der Leine warten
	else:
		_walk(to_g, delta)


## Telegraph: Akzent glueht auf, Koerper duckt sich, SLAM zeigt den Boden-Ring.
func _telegraph(g: GuardianController, delta: float) -> void:
	_brake(delta)
	if g and attack_style == Style.LUNGE:
		_face(g.global_position - global_position)
	var k := clampf(_t / telegraph_time, 0.0, 1.0)
	_visual.scale = Vector3(1.0 + 0.15 * k, 1.0 - 0.2 * k, 1.0 + 0.15 * k) * size
	if attack_style == Style.SLAM:
		_ring.visible = true
		_ring.scale = Vector3(slam_radius * k, 1.0, slam_radius * k)
	if _t >= telegraph_time:
		_set_state(State.ATTACK)
		if attack_style == Style.LUNGE:
			velocity = -global_basis.z * lunge_speed + Vector3.UP * 3.0


func _attack(g: GuardianController, delta: float) -> void:
	if attack_style == Style.SLAM:
		_brake(delta)
		if not _hit_done:
			_hit_done = true
			_visual.scale = Vector3(1.1, 0.8, 1.1) * size
			if g and g.global_position.distance_to(global_position) <= slam_radius + 0.5:
				_hit_player(g)
		if _t >= ATTACK_SHOW_TIME:
			_set_state(State.RECOVER)
		return
	if not _hit_done and g and g.global_position.distance_to(global_position + Vector3.UP * 0.8) <= 1.6 * size:
		_hit_done = true
		_hit_player(g)
	if _t >= LUNGE_TIME:
		_set_state(State.RECOVER)


func _hit_player(g: GuardianController) -> void:
	var dir := _flat(g.global_position - global_position).normalized()
	g.velocity += dir * PLAYER_KNOCK + Vector3.UP * PLAYER_KNOCK_UP
	if g.health:
		g.health.take_damage(attack_damage)


func _tick_burn(delta: float) -> void:
	if _burn_t <= 0.0:
		return
	_burn_t -= delta
	hp -= _burn_dps * delta
	if hp <= 0.0:
		_die()


func _set_state(s: State) -> void:
	if s == state:
		return
	state = s
	_t = 0.0
	_hit_done = false
	_visual.scale = Vector3.ONE * size
	_ring.visible = false


func _walk(dir: Vector3, delta: float) -> void:
	var want := _flat(dir).normalized() * move_speed
	velocity.x = move_toward(velocity.x, want.x, move_speed * 6.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, move_speed * 6.0 * delta)
	if want != Vector3.ZERO:
		_face(want)


func _brake(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)


## Gesicht (-Z) zur Richtung drehen.
func _face(dir: Vector3) -> void:
	var f := _flat(dir)
	if f.length() > 0.01:
		rotation.y = atan2(-f.x, -f.z)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


# --- Visuals -------------------------------------------------------------------
func _process(delta: float) -> void:
	if state == State.DEAD:
		return
	_flash = maxf(_flash - delta, 0.0)
	var tele := state == State.TELEGRAPH
	var k := clampf(_t / telegraph_time, 0.0, 1.0) if tele else 0.0
	# Telegraph: Akzent pulsiert immer schneller und heller (klar lesbar im Tempo).
	_mat_accent.emission_energy_multiplier = 1.5 + 6.0 * k * (0.6 + 0.4 * sin(_t * 30.0))
	var burn := Color(1.0, 0.45, 0.1) * 0.8 if _burn_t > 0.0 else Color.BLACK
	_mat_body.emission = Color.WHITE * (_flash / FLASH_TIME) * 2.0 + burn
