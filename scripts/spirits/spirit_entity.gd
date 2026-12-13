class_name SpiritEntity
extends CharacterBody3D
## Aktiver Feld-Spirit als Kampf-Monster mit Geister-Optik: halb durchsichtiger Leib mit Schweif,
## dunkle Geisteraugen (= Blickrichtung), Fresnel-Aura (assets/shaders/spirit_aura.gdshader), Seelen-Funken
## und Licht in der Spirit-Farbe. Schwebt und kippt in die Flugrichtung (_process, nur Optik).
##
## Kopplung an SEINEN Guardian (Coop-ready, keine Singletons):
##   - Daten/Farbe: guardian.spirit_roster.field_spirit_changed (Tasten 1/2/3)
##   - Befehle:     guardian.hard_lock_changed – Hard-Lock (auch Mausrad-Wechsel) = Fokus-Ziel,
##                  Lock geloest (Doppelklick / Halten) = Rueckruf zu FOLLOW_PROTECT.
##   - Leine:       Das Fokus-Ziel gilt nur, solange es in Grapple-Reichweite des Guardians liegt
##                  (Lock-Rahmen farbig). Grau = Spirit laeuft physisch zum Guardian zurueck und
##                  greift wieder an, sobald das Ziel zurueck in Reichweite ist. Kein Teleport –
##                  ausser als Notfall (> emergency_teleport_distance, unter die Map gefallen oder
##                  im FOLLOW_PROTECT stuck_time lang festgesteckt – z. B. vor einer Tunnel-Steigung).
##   - SafeZone:    Steht der Guardian in einer Area3D der Gruppe "safe_zone" (Homebase), bleibt
##                  der Spirit strikt in FOLLOW_PROTECT (kein Fokus-Ziel, kein Bodyguard).
##
## State-Machine:
##   FOLLOW_PROTECT  folgt dem Guardian am Boden (follow_min..follow_max Abstand). Bodyguard:
##                   kommt ein Gegner dem Guardian naeher als guard_radius, wird er angegriffen.
##   CHASE           laeuft zum Ziel (Fokus-Befehl oder Bodyguard-Ziel).
##   ATTACK          in Reichweite alle attack_interval s ein Lunge (kurzes Vorpreschen),
##                   Treffer ueber die Area3D-Hitbox: base_damage x Saeulen-Multiplikator.
##
## Faehigkeiten: Im Angriffs-Takt wechseln sich Basis-Lunge und die 3 ausgeruesteten Faehigkeiten
## (Roster-Loadout, jeweils mit eigenem Cooldown) ab. Faehigkeiten legen Status-Zustaende aufs Ziel
## (StatusEffects) – passende Zustaende loesen Combos mit Bonus-Schaden aus.
## Heilen: erst wenn das schwaechere Ziel (Guardian oder Spirit) unter heal_threshold faellt,
## und nur auf heal_to der Faehigkeit (moderat, keine Vollheilung).
##
## Befehlsrat (Taste C / D-Pad runter, zyklisch – gilt fuer jeden Feld-Spirit):
##   SUPPORT    Unterstuetzen/Mein Ziel: Hard-Lock, sonst das Ziel, das der Guardian gerade
##              grappelt oder trifft (bis es down ist oder wechselt); sonst Bodyguard.
##   ADDS       Kleinvieh: das kleinste Ziel (niedrigste Max-HP) im adds_radius um den Guardian.
##   DEFENSIVE  Bleibt beim Guardian, nur Bedrohungen im guard_radius; heilt auf +DEFENSIVE_HEAL_BONUS.
##   FREE       Frei: naechstes Ziel im free_radius um den Guardian, Hard-Lock egal.
##
## Kollision: Layer 2 -> Guardian-Raycasts/Messer (Maske 1) ignorieren den Spirit.

signal hit_landed(target: Node, damage: float, effect_tag: String, hit_position: Vector3)
signal ability_used(ability: SpiritAbility, target: Node)
signal healed(health: HealthComponent, amount: float)
signal combo_landed(target: Node, combo_name: String, damage: float)
signal command_changed(command: Command)

enum State { FOLLOW_PROTECT, CHASE, ATTACK }
enum Command { SUPPORT, ADDS, DEFENSIVE, FREE }

const COMMAND_NAMES := ["Unterstuetzen", "Adds", "Defensiv", "Frei"]

@export var guardian_path := NodePath("..")

@export_group("Movement")
@export var run_speed := 16.0
## Tempo, wenn der Guardian weit weg ist (High-Speed-Flug).
@export var catchup_speed := 32.0
@export var catchup_distance := 15.0
@export var accel := 60.0
@export var gravity := 30.0
@export var turn_speed := 10.0
## Nur Notfall: weiter weg (oder unter die Map gefallen) = neben den Guardian versetzen.
@export var emergency_teleport_distance := 150.0
## Notfall: so lange (s) im FOLLOW_PROTECT weit weg und kaum bewegt -> neben den Guardian.
@export var stuck_time := 3.0
## "Weit weg" fuer die Festgesteckt-Pruefung (m).
@export var stuck_distance := 18.0
@export var spawn_offset := Vector3(4.5, 0.0, 1.0)

@export_group("Follow / Protect")
@export var follow_min := 4.0
@export var follow_max := 6.0
## Gegner naeher am Guardian als das -> Bodyguard-Angriff.
@export var guard_radius := 8.0
## Bodyguard-Ziel wird erst bei diesem Abstand zum Guardian wieder losgelassen.
@export var guard_release_radius := 11.0

@export_group("Attack")
@export var attack_range := 3.2
@export var attack_interval := 1.8
@export var lunge_speed := 22.0
@export var lunge_time := 0.18
@export var base_damage := 40.0

@export_group("Squad")
@export var command := Command.SUPPORT
## Tastatur-/Pad-Befehle an (Coop: false + set_command() aus eigenem Eingabe-Routing).
@export var input_enabled := true
@export var adds_radius := 30.0
@export var free_radius := 35.0
## Unter diesem HP-Anteil (Guardian oder Spirit) wird geheilt – darueber nie.
@export var heal_threshold := 0.5

## Rueckweich-Tempo (Anteil von run_speed), wenn der Spirit zu nah am Guardian steht.
const BACKOFF_FACTOR := 0.3
const POP_SCALE := 1.4
const POP_TIME := 0.25
const GLOW := 0.6
## Geister-Optik: Koerper halb durchsichtig, schwebt auf und ab, kippt in die Flugrichtung,
## der Schweif schwingt hinterher.
const GHOST_ALPHA := 0.72
const BODY_HEIGHT := 0.45
const HOVER_HEIGHT := 0.18
const HOVER_SPEED := 2.2
const LEAN_PER_MPS := 0.035
const MAX_LEAN := 0.5
const TAIL_SWAY := 0.18
## Defensiv: Heilung etwas hoeher (heal_to 0.6..0.65 + Bonus -> hoechstens 0.7).
const DEFENSIVE_HEAL_BONUS := 0.05

var state: State = State.FOLLOW_PROTECT
var spirit: SpiritData = null
## Fokus-Ziel vom Hard-Lock (Gegner oder LockPoint). null = kein Befehl.
var combat_target: Node3D = null
## Selbst gewaehltes Ziel im Bodyguard-Modus.
var guard_target: Node3D = null
var hits_dealt := 0
## Ziel, das der Guardian zuletzt gegrappelt oder getroffen hat (SUPPORT).
var engaged_target: Node3D = null
## Selbst gewaehltes Ziel in ADDS / DEFENSIVE / FREE.
var auto_target: Node3D = null

var _guardian: GuardianController
var _mat := StandardMaterial3D.new()
var _attack_cd := 0.0
var _lunge_t := 0.0
var _hit_this_lunge: Dictionary = {}
var _stuck_t := 0.0
var _stuck_from := Vector3.ZERO
## SpiritAbility -> verbleibender Cooldown (s)
var _cooldowns := {}
var _ability_turn := false
var _beat_target: Node3D = null
var _rotation := 0
var _clock := 0.0
var _lean := Vector2.ZERO

@onready var _visual: Node3D = $Visual
@onready var _hitbox: Area3D = $Hitbox
@onready var health: HealthComponent = $Health


func _ready() -> void:
	_guardian = get_node_or_null(guardian_path) as GuardianController
	_mat.emission_enabled = true
	_mat.emission_energy_multiplier = GLOW
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.rim_enabled = true
	_mat.rim = 1.0
	_mat.rim_tint = 0.2
	($Visual/Body as MeshInstance3D).material_override = _mat
	($Visual/Body/Tail as MeshInstance3D).material_override = _mat
	# Eigene Aura-/Partikel-Materialien je Instanz (Farbe = Spirit).
	_aura().material_override = (_aura().mesh.surface_get_material(0) as ShaderMaterial).duplicate()
	_wisps().process_material = _wisps().process_material.duplicate()
	if _guardian:
		_bind_guardian.call_deferred()  # Guardian (Eltern-Node) ist erst nach uns ready


func _bind_guardian() -> void:
	add_collision_exception_with(_guardian)
	_guardian.hard_lock_changed.connect(_on_hard_lock_changed)
	_guardian.knife.hit_landed.connect(_on_guardian_hit)
	var roster := _guardian.spirit_roster
	if roster:
		roster.field_spirit_changed.connect(set_spirit)
		set_spirit(roster.field_spirit())
	_place_next_to_guardian()


## Neuer Feld-Spirit: Farbe + Daten live tauschen, kurzer Scale-Pop.
func set_spirit(s: SpiritData) -> void:
	spirit = s
	visible = s != null
	if s == null:
		return
	_mat.albedo_color = Color(s.theme_color, GHOST_ALPHA)
	_mat.emission = s.theme_color
	(_aura().material_override as ShaderMaterial).set_shader_parameter("color", s.theme_color)
	(_wisps().process_material as ParticleProcessMaterial).color = s.theme_color
	($Visual/Glow as OmniLight3D).light_color = s.theme_color
	_visual.scale = Vector3.ONE * POP_SCALE
	create_tween().tween_property(_visual, "scale", Vector3.ONE, POP_TIME) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _aura() -> MeshInstance3D:
	return $Visual/Body/Aura


func _wisps() -> GPUParticles3D:
	return $Visual/Wisps


## Geister-Optik pro Frame (nur Visuals): Schweben, Neigung in Flugrichtung, Schweif schwingt nach.
func _process(delta: float) -> void:
	_clock += delta
	var body := $Visual/Body as Node3D
	body.position.y = BODY_HEIGHT + sin(_clock * HOVER_SPEED) * HOVER_HEIGHT
	var local_vel := global_basis.inverse() * velocity
	var goal := Vector2(local_vel.z, -local_vel.x) * LEAN_PER_MPS
	_lean = _lean.lerp(goal.limit_length(MAX_LEAN), 1.0 - exp(-5.0 * delta))
	body.rotation = Vector3(_lean.x, 0.0, _lean.y)
	($Visual/Body/Tail as Node3D).rotation = Vector3(sin(_clock * 3.1) * TAIL_SWAY * 0.5, 0.0,
			sin(_clock * 2.3) * TAIL_SWAY)


func _on_hard_lock_changed(target: Node3D) -> void:
	combat_target = target
	guard_target = null


## Messer-Treffer des Guardians: dieses Ziel bekommt in SUPPORT Unterstuetzung.
func _on_guardian_hit(target: Node, _damage: float, _info: Dictionary) -> void:
	if target is Node3D:
		engaged_target = target


func _unhandled_input(event: InputEvent) -> void:
	if input_enabled and event.is_action_pressed(&"spirit_command_next") and not event.is_echo():
		cycle_command()
		get_viewport().set_input_as_handled()


func set_command(c: Command) -> void:
	if c == command:
		return
	command = c
	auto_target = null
	guard_target = null
	command_changed.emit(c)


func cycle_command() -> void:
	set_command(posmod(command + 1, Command.size()) as Command)


func command_name() -> String:
	return COMMAND_NAMES[command]


## Aktuelles Ziel je Befehl. SUPPORT: Fokus-Befehl (Hard-Lock, nur in Grapple-Reichweite,
## sonst Rueckweg) > Ziel, das der Guardian grappelt/trifft > Bodyguard. Sonst auto_target.
func current_target() -> Node3D:
	if guardian_in_safe_zone():
		return null
	if command != Command.SUPPORT:
		return auto_target if _valid(auto_target) else null
	if _valid(combat_target):
		return combat_target if _guardian.hard_lock_in_range() else null
	if _valid(engaged_target) and _dist_to_guardian(engaged_target) <= _guardian.grapple_range:
		return engaged_target
	return guard_target if _valid(guard_target) else null


func _physics_process(delta: float) -> void:
	if _guardian == null or spirit == null:
		return
	_attack_cd -= delta
	_tick_cooldowns(delta)
	_try_heal()
	if _guardian.global_position.distance_to(global_position) > emergency_teleport_distance \
			or global_position.y < GuardianController.RESPAWN_Y or _is_stuck(delta):
		_place_next_to_guardian()
	_update_targets()
	var t := current_target()
	if t == null:
		state = State.FOLLOW_PROTECT
	else:
		state = State.ATTACK if _flat_dist(_target_point(t)) <= attack_range else State.CHASE
	if _lunge_t > 0.0:
		_process_lunge(delta)
	else:
		match state:
			State.FOLLOW_PROTECT:
				_process_follow(delta)
			State.CHASE:
				_run_towards(_target_point(t), _speed_for(_target_point(t)), delta)
			State.ATTACK:
				_process_attack(t, delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - gravity * delta
	move_and_slide()


# --- States ---------------------------------------------------------------
func _process_follow(delta: float) -> void:
	var gp := _guardian.global_position
	var d := _flat_dist(gp)
	if d > follow_max:
		_run_towards(gp, _speed_for(gp), delta)
	elif d < follow_min:
		# Zu nah: langsam zuruecktreten, Blick nach aussen (Rueckendeckung).
		_run_towards(global_position * 2.0 - gp, run_speed * BACKOFF_FACTOR, delta)
	else:
		_brake(delta)
		_face(gp, delta)


func _process_attack(t: Node3D, delta: float) -> void:
	_brake(delta)
	var p := _target_point(t)
	_face(p, delta)
	if _attack_cd <= 0.0:
		_attack_beat(t, p)


## Ein Angriffs-Takt: abwechselnd Basis-Lunge und naechste bereite Faehigkeit (Rotation).
## Ein neues Ziel wird immer mit der Basis-Lunge eroeffnet.
func _attack_beat(t: Node3D, p: Vector3) -> void:
	if t != _beat_target:
		_beat_target = t
		_ability_turn = false
	var ab := next_attack_ability() if _ability_turn else null
	_ability_turn = not _ability_turn
	if ab == null:
		_start_lunge(p)
		return
	_attack_cd = attack_interval
	use_ability(ab, t)


func _start_lunge(p: Vector3) -> void:
	_attack_cd = attack_interval
	_lunge_t = lunge_time
	_hit_this_lunge.clear()
	var dir := _flat_dir(p)
	velocity.x = dir.x * lunge_speed
	velocity.z = dir.z * lunge_speed
	# Ausfall: der Geist streckt sich nach vorne und federt zurueck.
	var tw := create_tween()
	tw.tween_property(_visual, "scale", Vector3(0.85, 0.85, 1.35), lunge_time * 0.5)
	tw.tween_property(_visual, "scale", Vector3.ONE, lunge_time)


func _process_lunge(delta: float) -> void:
	_lunge_t -= delta
	for body in _hitbox.get_overlapping_bodies():
		var rc := GuardianController.hit_receiver_of(body)
		if rc == null or rc == _guardian or _hit_this_lunge.has(rc.get_instance_id()):
			continue
		_hit_this_lunge[rc.get_instance_id()] = true
		_deal_hit(rc, _hit_position(rc))


## Trefferstelle = naechster Punkt des naechsten Koerperteils zur Hitbox-Mitte.
func _hit_position(receiver: Node) -> Vector3:
	var c := _hitbox.global_position
	var best := c
	var best_d := INF
	for cs in KnifeCombat.body_parts(receiver):
		var p := KnifeCombat.closest_point_on_part(cs, c)
		if p.distance_to(c) < best_d:
			best_d = p.distance_to(c)
			best = p
	return best


func _deal_hit(receiver: Node, hit_pos: Vector3) -> void:
	var mult := SpiritRosterComponent.pillar_factor_against(spirit.pillar, receiver) * essence_multiplier()
	var dmg := base_damage * mult
	receiver.take_hit(dmg, -global_basis.z, self)
	hits_dealt += 1
	hit_landed.emit(receiver, dmg, spirit.special_effect_tag, hit_pos)
	print("[SPIRIT] %s trifft %s: %.0f (x%.1f) [%s]" % [
			spirit.spirit_name, receiver.name, dmg, mult, spirit.special_effect_tag])


## Essenz-Bonus des eigenen Spirits (Boss besiegt, Essenz zurueckgewonnen).
func essence_multiplier() -> float:
	return _guardian.spirit_roster.essence_multiplier(spirit) if _guardian and _guardian.spirit_roster else 1.0


# --- Faehigkeiten ---------------------------------------------------------
func equipped_abilities() -> Array[SpiritAbility]:
	if spirit == null:
		return []
	return _guardian.spirit_roster.equipped_abilities(spirit) if _guardian and _guardian.spirit_roster \
			else spirit.default_loadout()


func is_ready(ab: SpiritAbility) -> bool:
	return _cooldowns.get(ab, 0.0) <= 0.0


func _tick_cooldowns(delta: float) -> void:
	for ab: SpiritAbility in _cooldowns.keys():
		_cooldowns[ab] -= delta


## Naechste bereite Angriffs-Faehigkeit in Slot-Reihenfolge ab der Rotations-Position.
func next_attack_ability() -> SpiritAbility:
	var list := equipped_abilities()
	for i in list.size():
		var idx := (_rotation + i) % list.size()
		var ab := list[idx]
		if ab.kind == SpiritAbility.Kind.ATTACK and is_ready(ab):
			_rotation = idx + 1
			return ab
	return null


## Faehigkeit auf `t` (+ Splash) ausloesen: Schaden, Status, ggf. Combo.
func use_ability(ab: SpiritAbility, t: Node3D) -> void:
	_cooldowns[ab] = ab.cooldown
	var center := _target_point(t)
	ability_used.emit(ab, t)
	for rc in _splash_receivers(GuardianController.hit_receiver_of(t), center, ab.splash_radius):
		_ability_hit(rc, ab, center)
	_visual.scale = Vector3.ONE * POP_SCALE
	create_tween().tween_property(_visual, "scale", Vector3.ONE, POP_TIME)


func _ability_hit(receiver: Node, ab: SpiritAbility, hit_pos: Vector3) -> void:
	var dmg := ab.damage * SpiritRosterComponent.pillar_factor_against(spirit.pillar, receiver) \
			* StatusEffects.damage_taken_mult(receiver) * essence_multiplier()
	var fx := StatusEffects.of(receiver)
	var combo := fx.apply(ab.status) if fx else {}
	dmg *= combo.get("mult", 1.0)
	receiver.take_hit(dmg, -global_basis.z, self)
	hits_dealt += 1
	hit_landed.emit(receiver, dmg, StatusEffects.NAMES[ab.status], hit_pos)
	if not combo.is_empty():
		combo_landed.emit(receiver, combo.name, dmg)
		print("[COMBO] %s: %s auf %s (%.0f)" % [ab.display_name, combo.name, receiver.name, dmg])


## Haupt-Empfaenger + alle weiteren Gegner im Splash-Radius (je Empfaenger einmal).
func _splash_receivers(primary: Node, center: Vector3, radius: float) -> Array[Node]:
	var out: Array[Node] = []
	if primary:
		out.append(primary)
	if radius <= 0.0:
		return out
	for n in get_tree().get_nodes_in_group("lock_target"):
		var rc := GuardianController.hit_receiver_of(n)
		if rc and rc != _guardian and not out.has(rc) and _valid(n as Node3D) \
				and _target_point(n as Node3D).distance_to(center) <= radius:
			out.append(rc)
	return out


## Heilen nur unter heal_threshold, auf heal_to (Defensiv: etwas mehr) – kein Dauer-Spam.
func _try_heal() -> void:
	var hc := weakest_health()
	if hc == null or hc.ratio() >= heal_threshold:
		return
	for ab in equipped_abilities():
		if ab.kind == SpiritAbility.Kind.HEAL and is_ready(ab):
			var goal := ab.heal_to + (DEFENSIVE_HEAL_BONUS if command == Command.DEFENSIVE else 0.0)
			var amount := hc.max_hp * goal - hc.hp
			_cooldowns[ab] = ab.cooldown
			hc.heal(amount)
			ability_used.emit(ab, hc.get_parent())
			healed.emit(hc, amount)
			return


## Schwaecheres Ziel (niedrigerer HP-Anteil) aus Guardian und Spirit.
func weakest_health() -> HealthComponent:
	var g := _guardian.health
	if g == null or (health.ratio() < g.ratio()):
		return health
	return g


# --- Ziele ----------------------------------------------------------------
func _update_targets() -> void:
	if not _valid(engaged_target):
		engaged_target = null
	_track_grapple_target()
	match command:
		Command.SUPPORT:
			_update_guard_target()
		Command.DEFENSIVE:
			auto_target = _pick(auto_target, guard_radius, guard_release_radius, _dist_to_guardian)
		Command.ADDS:
			auto_target = _pick(auto_target, adds_radius, adds_radius, _size_of)
		Command.FREE:
			auto_target = _pick(auto_target, free_radius, free_radius, _dist_to_guardian)


## Gegner am Combat-Seil des Guardians -> SUPPORT-Ziel.
func _track_grapple_target() -> void:
	var ch := _guardian.combat_hook()
	if ch and is_instance_valid(ch.target) and ch.target is Node3D:
		engaged_target = ch.target


## Sticky-Auswahl: aktuelles Ziel bleibt bis release, sonst Kandidat mit kleinstem `score`.
## cur untypisiert: ein gerade gestorbenes (freigegebenes) Ziel darf hinein, ohne dass der Aufruf crasht.
func _pick(cur, radius: float, release: float, score: Callable) -> Node3D:
	if guardian_in_safe_zone():
		return null
	if _valid(cur) and _dist_to_guardian(cur) <= release:
		return cur
	var best: Node3D = null
	var best_score := INF
	for t in _guardian._lockables_within(radius):
		var s: float = score.call(t)
		if s < best_score:
			best_score = s
			best = t
	return best


func _dist_to_guardian(t: Node3D) -> float:
	return _guardian.global_position.distance_to(_target_point(t))


## Groesse eines Ziels = Max-HP seines Empfaengers (Kleinvieh zuerst), Gleichstand -> naeher.
func _size_of(t: Node3D) -> float:
	var rc := GuardianController.hit_receiver_of(t)
	var hp: float = rc.get("max_hp") if rc and rc.get("max_hp") != null else INF
	return hp + _dist_to_guardian(t) * 0.01


# --- Ziele (Bodyguard) ------------------------------------------------------
## Bodyguard: naechsten Gegner im guard_radius um den Guardian waehlen,
## loslassen sobald er weiter als guard_release_radius weg ist.
func _update_guard_target() -> void:
	if _valid(combat_target) or guardian_in_safe_zone():
		guard_target = null
		return
	var gp := _guardian.global_position
	if _valid(guard_target) and gp.distance_to(_target_point(guard_target)) <= guard_release_radius:
		return
	guard_target = null
	var best := guard_radius
	for t in _guardian._lockables_within(guard_radius):
		var d := gp.distance_to(_target_point(t))
		if d <= best:
			best = d
			guard_target = t


func guardian_in_safe_zone() -> bool:
	for z in get_tree().get_nodes_in_group("safe_zone"):
		if (z as Area3D).overlaps_body(_guardian):
			return true
	return false


## Notfall-Erkennung: im FOLLOW_PROTECT weit vom Guardian und seit stuck_time kaum bewegt.
func _is_stuck(delta: float) -> bool:
	if state != State.FOLLOW_PROTECT or global_position.distance_to(_guardian.global_position) < stuck_distance \
			or global_position.distance_to(_stuck_from) > follow_min:
		_stuck_t = 0.0
		_stuck_from = global_position
		return false
	_stuck_t += delta
	return _stuck_t >= stuck_time


## t untypisiert: gemerkte Ziele koennen schon freigegeben sein (Tod durch Guardian oder Spirit) –
## ein typisierter Parameter wirft dann bereits beim Aufruf einen Fehler, vor is_instance_valid.
func _valid(t) -> bool:
	return is_instance_valid(t) and t is Node3D and _guardian._is_lockable(t)


func _target_point(t: Node3D) -> Vector3:
	return _guardian._lock_point_of(t)


# --- Bewegung -------------------------------------------------------------
func _speed_for(p: Vector3) -> float:
	return catchup_speed if _flat_dist(p) > catchup_distance else run_speed


func _run_towards(p: Vector3, speed: float, delta: float) -> void:
	var want := _flat_dir(p) * speed
	var h := Vector3(velocity.x, 0.0, velocity.z).move_toward(want, accel * delta)
	velocity.x = h.x
	velocity.z = h.z
	_face(p, delta)


func _brake(delta: float) -> void:
	var h := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, accel * delta)
	velocity.x = h.x
	velocity.z = h.z


func _face(p: Vector3, delta: float) -> void:
	var dir := _flat_dir(p)
	if dir != Vector3.ZERO:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(turn_speed * delta, 1.0))


func _flat_dir(p: Vector3) -> Vector3:
	var v := p - global_position
	v.y = 0.0
	return v.normalized()


func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


func _place_next_to_guardian() -> void:
	_stuck_t = 0.0
	global_position = _guardian.global_position + Basis(Vector3.UP, _guardian._yaw) * spawn_offset
	velocity = Vector3.ZERO
	reset_physics_interpolation()
