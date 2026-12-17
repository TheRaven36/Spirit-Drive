class_name BigMonster
extends TrainingGiant
## Grosses Monster des Oekosystems: Alpha-Predator (ALPHA) oder Spirit-Hauptboss (SPIRIT_BOSS).
## Erbt Koerper, Lock-Punkte, Element-Glow und Label vom TrainingGiant und ergaenzt:
##
## Ruestungszonen  data.armor_zones (Koerperteil -> Punkte). Ein Treffer geht in die Zone des
##                 getroffenen Lock-Punkts (Messer) bzw. in DEFAULT_ZONE (Spirit). Solange die Zone
##                 steht, prallen Elementar-Faktoren ab und reiner Stahl bricht sie mit Bonus
##                 (KnifeCombat.element_multiplier mit Punkt). Gebrochen -> Stelle liegt frei:
##                 Lock-Punkte EXPOSED_MULT, Saeulen-Vorteil/Combos des Spirits wirken voll, Teil glueht.
## Ruf             Im Kampf (nach CALL_MIN_FIGHT, Cooldown frei, Platz im Raum) Telegraph: Schrei
##                 (ROAR) oder In-sich-Gehen (MEDITATE) – die Elementar-Aura blueht in beiden Faellen
##                 sichtbar auf. Am Ende kommen bis zu adds_per_call Rudel-Adds, nie mehr als
##                 max_adds_in_room Rudel-Tiere im Raum. Schaden >= INTERRUPT_FRACTION der Max-HP oder
##                 ein Zonen-Bruch im Telegraph bricht den Ruf ab (verkuerzter Cooldown).
## Jagd            Alphas reissen alle HUNT_INTERVAL Sekunden ein neutrales Tier im Umkreis.
## Rueckzug        Unter RETREAT_RATIO HP: zum retreat_point (Ecosystem: Ausbuchtung im Revier oder Grenze
##                 Richtung naechster Schlafzone). Mit retreat_sector verlaesst es die Zone (retreated),
##                 sonst ruht es dort und regeneriert bis REST_HEAL_TO.
## Animation      GiantRig: Gang, Ausholen + Niederschmettern, Schrei/In-sich-Gehen, Ruhe, Treffer-Zucken
##                 (nur die Optik der Teile, Hitboxen bleiben stehen).

signal fight_started
signal call_started(style: CreatureData.CallStyle)
signal reinforcements_called(count: int)
signal call_interrupted
signal zone_broken(zone: String)
signal retreat_started
signal retreated(sector: StringName)
signal prey_killed(prey: Creature)

enum State { IDLE, HUNT, FIGHT, CALLING, SLAM, RETREAT, REST }

const AGGRO_RADIUS := 35.0
const LEASH_RADIUS := 90.0
const HUNT_INTERVAL := 25.0
const HUNT_RADIUS := 50.0
## Jagd-Sprint: schneller als fliehende Beute (Creature flieht mit move_speed x 1.6).
const HUNT_SPEED_MULT := 2.4
## Nahkampf-Schlag: Reichweite je size_scale, Ausholen (Telegraph), Cooldown, Hochschleudern.
const SLAM_RANGE := 7.0
const SLAM_WINDUP := 1.1
const SLAM_COOLDOWN := 3.0
const KNOCK_UP := 9.0
## So lange muss der Kampf laufen, bevor gerufen wird (erst kaempfen, dann Hilfe holen).
const CALL_MIN_FIGHT := 3.0
## Aura im Telegraph: Emissions-Energie und Licht am Ende des Ruf-Fensters.
const AURA_PEAK := 5.0
const AURA_LIGHT := 8.0
const INTERRUPT_FRACTION := 0.04
const INTERRUPT_COOLDOWN_MULT := 0.6
const RETREAT_RATIO := 0.3
const RETREAT_SPEED_MULT := 1.6
const RETREAT_DISTANCE := 60.0
const ARRIVE_DIST := 3.0
const REST_HEAL_TO := 0.7
## Regeneration im Ruhen (Anteil Max-HP pro Sekunde).
const REST_HEAL_RATE := 0.02
## Naeher als das weckt ein ruhendes Monster.
const WAKE_RADIUS := 10.0
const EXPOSED_MULT := 1.5
const DEFAULT_ZONE := "Torso"
const EXPOSED_ENERGY := 3.0

var data: CreatureData
var state := State.IDLE
var zone_armor := {}
var home := Vector3.ZERO
## Rueckzugsziel (global) und Sektor dahinter (leer = am Ziel ruhen statt den Sektor zu verlassen).
var retreat_point := Vector3.INF
var retreat_sector: StringName
var adds: Array[Creature] = []
var target: Node3D

var _add_data: CreatureData
var _call_cd := 0.0
var _channel_t := 0.0
var _channel_dmg := 0.0
var _fight_t := 0.0
var _slam_t := 0.0
var _slam_cd := 0.0
var _hunt_cd := HUNT_INTERVAL * 0.5
var _prey: Creature
var _has_retreated := false
var _aura: OmniLight3D
var _rig: GiantRig
## Gehtempo dieses Physik-Takts (fuer den Gang im Rig).
var _walk_speed := 0.0


static func create(d: CreatureData) -> BigMonster:
	var m := BigMonster.new()
	m.data = d
	m.name = String(d.id)
	m.max_hp = d.max_hp
	m.size_scale = d.size_scale
	m.element = d.element
	m.display_name = d.display_name
	m.respawn_time = INF  # kein Wieder-Auftauchen; Population/Story regeln das (Ecosystem)
	var total := 0.0
	for z: String in d.armor_zones:
		total += d.armor_zones[z]
	m.max_armor = total
	return m


func _ready() -> void:
	zone_armor = data.armor_zones.duplicate()
	super()
	home = global_position
	add_to_group("big_monster")
	_add_data = FaunaCatalog.load_default().get_creature(data.add_species)
	_aura = OmniLight3D.new()
	_aura.light_color = element_color()
	_aura.omni_range = 12.0 * size_scale
	_aura.light_energy = 0.0
	_aura.position.y = height() * 0.6
	add_child(_aura)
	_rig = GiantRig.create(self)


func is_boss() -> bool:
	return data.kind == CreatureData.Kind.SPIRIT_BOSS


func is_alive() -> bool:
	return hp > 0.0 and _down_t <= 0.0


## Wach und lebendig (Ruhende verscheuchen niemanden).
func is_active() -> bool:
	return is_alive() and state != State.REST


func is_fighting() -> bool:
	return is_alive() and state in [State.FIGHT, State.CALLING, State.SLAM]


func is_calling() -> bool:
	return state == State.CALLING


func hp_ratio() -> float:
	return hp / max_hp


func aura_energy() -> float:
	return _mat.emission_energy_multiplier


# --- Ruestungszonen -----------------------------------------------------------
func is_armored() -> bool:
	return zone_armor.get(DEFAULT_ZONE, 0.0) > 0.0


## Ruestung an genau diesem Lock-Punkt (Zone = Koerperteil, unter dessen Shape er haengt).
func is_point_armored(point: Node) -> bool:
	return zone_armor.get(zone_of_point(point), 0.0) > 0.0


func zone_of_point(point: Node) -> String:
	var shape := point.get_parent() if point != null else null
	return shape.name.trim_prefix("Shape_") if shape is CollisionShape3D else DEFAULT_ZONE


func is_zone_exposed(zone: String) -> bool:
	return data.armor_zones.has(zone) and zone_armor.get(zone, 0.0) <= 0.0


func armored_zone_count() -> int:
	return zone_armor.values().filter(func(v: float) -> bool: return v > 0.0).size()


## Zone des aktuellen Treffers: Messer -> Koerperteil des getroffenen Punkts, sonst DEFAULT_ZONE.
func _zone_of_hit(source: Node) -> String:
	if source is GuardianController:
		var label: String = (source as GuardianController).knife.last_hit.get("point", "")
		for p: Array in POINTS:
			if p[0] == label:
				return p[3]
	return DEFAULT_ZONE


func _break_zone(zone: String) -> void:
	var shape := _shapes.get(zone) as CollisionShape3D
	for lp in shape.get_children():
		if lp is LockPoint:
			(lp as LockPoint).damage_mult = EXPOSED_MULT
	var exposed := _mat.duplicate() as StandardMaterial3D
	exposed.emission = element_color()
	exposed.emission_energy_multiplier = EXPOSED_ENERGY
	(get_node(zone) as MeshInstance3D).material_override = exposed
	zone_broken.emit(zone)
	if armored_zone_count() == 0:
		armor_broken.emit()
	if state == State.CALLING:
		interrupt_call()


# --- Treffer -----------------------------------------------------------------------
func take_hit(damage: float, _dir: Vector3, source: Node) -> void:
	if not is_alive():
		return
	var zone := _zone_of_hit(source)
	var absorbed := minf(damage, zone_armor.get(zone, 0.0))
	if absorbed > 0.0:
		zone_armor[zone] -= absorbed
		if zone_armor[zone] <= 0.0:
			_break_zone(zone)
	armor_integrity = zone_armor.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	hp -= damage - absorbed
	hits_taken += 1
	last_damage = damage
	last_point = zone
	_flash = FLASH_TIME
	_dmg_show = DMG_SHOW_TIME
	_rig.hit()
	if hp <= 0.0:
		_defeat()
		return
	_on_damaged(damage)
	_update_label()


func _on_damaged(damage: float) -> void:
	if state == State.CALLING:
		_channel_dmg += damage
		if _channel_dmg >= max_hp * INTERRUPT_FRACTION:
			interrupt_call()
	elif state in [State.IDLE, State.HUNT, State.REST]:
		start_fight(_nearest_guardian(LEASH_RADIUS))


func _defeat() -> void:
	hp = 0.0
	_down_t = respawn_time
	collision_layer = 0
	_set_visible(false)
	_aura.light_energy = 0.0
	for item in data.loot:
		_drop(item)
	_update_label()
	defeated.emit()


func _drop(item: String) -> void:
	LootPickup.drop(get_parent(), item, global_position + Vector3.UP)


# --- Ablauf --------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if not is_alive():
		return
	_call_cd = maxf(_call_cd - delta, 0.0)
	_slam_cd = maxf(_slam_cd - delta, 0.0)
	_hunt_cd = maxf(_hunt_cd - delta, 0.0)
	_walk_speed = 0.0
	match state:
		State.IDLE: _think_idle(delta)
		State.HUNT: _think_hunt(delta)
		State.FIGHT: _think_fight(delta)
		State.CALLING: _tick_call(delta)
		State.SLAM: _tick_slam(delta)
		State.RETREAT: _tick_retreat(delta)
		State.REST: _tick_rest(delta)


func _set_state(s: State) -> void:
	state = s
	_update_label()


func _think_idle(delta: float) -> void:
	var g := _nearest_guardian(AGGRO_RADIUS)
	if g != null:
		start_fight(g)
	elif data.kind == CreatureData.Kind.ALPHA and _hunt_cd <= 0.0:
		_prey = _nearest_prey()
		_hunt_cd = HUNT_INTERVAL
		if _prey != null:
			_set_state(State.HUNT)
	elif _flat_dist(home) > ARRIVE_DIST:
		_walk_to(home, data.move_speed, delta)


func start_fight(g: Node3D) -> void:
	if g == null or not is_alive():
		return
	target = g
	if not is_fighting():
		_fight_t = 0.0
		_set_state(State.FIGHT)
		fight_started.emit()


## Alpha-Jagd: echtes Reissen eines neutralen Tiers (die Rudel verscheuchen nur).
func _think_hunt(delta: float) -> void:
	var g := _nearest_guardian(AGGRO_RADIUS)
	if g != null:
		start_fight(g)
		return
	if _prey == null or not is_instance_valid(_prey) or not _prey.is_alive():
		_set_state(State.IDLE)
		return
	if _flat_dist(_prey.global_position) > _reach():
		_walk_to(_prey.global_position, data.move_speed * HUNT_SPEED_MULT, delta)
		return
	var prey := _prey
	_prey = null
	prey.take_hit(prey.hp + 1.0, prey.global_position - global_position, self)
	prey_killed.emit(prey)
	_set_state(State.IDLE)


func _nearest_prey() -> Creature:
	var best: Creature = null
	for c in get_tree().get_nodes_in_group("creature"):
		var cr := c as Creature
		var d := _flat_dist(cr.global_position)
		if cr.is_neutral() and cr.is_alive() and d <= HUNT_RADIUS \
				and (best == null or d < _flat_dist(best.global_position)):
			best = cr
	return best


func _think_fight(delta: float) -> void:
	if target == null or not is_instance_valid(target) or home.distance_to(target.global_position) > LEASH_RADIUS:
		target = null
		_set_state(State.IDLE)
		return
	_fight_t += delta
	if hp_ratio() <= RETREAT_RATIO and not _has_retreated:
		start_retreat()
	elif can_call():
		start_call()
	elif _flat_dist(target.global_position) <= _reach() * 1.1:
		if _slam_cd <= 0.0:
			_slam_t = SLAM_WINDUP
			_set_state(State.SLAM)
	else:
		_walk_to(target.global_position, data.move_speed, delta)


func _reach() -> float:
	return SLAM_RANGE * size_scale


func _tick_slam(delta: float) -> void:
	_slam_t -= delta
	if _slam_t > 0.0:
		return
	_slam_cd = SLAM_COOLDOWN
	if is_instance_valid(target) and _flat_dist(target.global_position) <= _reach() * 1.3:
		Creature.hurt_guardian(target, data.attack_damage)
		if target is CharacterBody3D:
			(target as CharacterBody3D).velocity.y = KNOCK_UP
	_set_state(State.FIGHT)


# --- Ruf / Verstaerkung -------------------------------------------------------------
func can_call() -> bool:
	return _add_data != null and _call_cd <= 0.0 and _fight_t >= CALL_MIN_FIGHT and room_space() > 0


## Freie Add-Plaetze: max_adds_in_room minus alle lebenden Rudel-Tiere in diesem Raum (Sektor).
func room_space() -> int:
	var room := get_parent()
	var n := 0
	for c in get_tree().get_nodes_in_group("pack_creature"):
		if (c as Creature).is_alive() and room.is_ancestor_of(c):
			n += 1
	return maxi(data.max_adds_in_room - n, 0)


func start_call() -> void:
	_channel_t = data.call_channel_time
	_channel_dmg = 0.0
	_set_state(State.CALLING)
	call_started.emit(data.call_style)


func interrupt_call() -> void:
	_call_cd = data.call_cooldown * INTERRUPT_COOLDOWN_MULT
	_set_state(State.FIGHT)
	call_interrupted.emit()


func _tick_call(delta: float) -> void:
	_channel_t -= delta
	if _channel_t > 0.0:
		return
	var n := mini(data.adds_per_call, room_space())
	for i in n:
		_spawn_add(i, n)
	_call_cd = data.call_cooldown
	_set_state(State.FIGHT)
	reinforcements_called.emit(n)


func _spawn_add(i: int, n: int) -> void:
	var c := Creature.create(_add_data)
	_adds_container().add_child(c)
	var ring := (_reach() + 3.0)
	c.global_position = global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / n) * ring + Vector3.UP * 0.5
	c.home = c.global_position
	c.engage()
	adds.append(c)


func _adds_container() -> Node3D:
	var cname := "Adds_" + name
	var box := get_parent().get_node_or_null(cname) as Node3D
	if box == null:
		box = Node3D.new()
		box.name = cname
		get_parent().add_child(box)
	return box


# --- Rueckzug / Ruhe ----------------------------------------------------------------
func start_retreat() -> void:
	_has_retreated = true
	if retreat_point == Vector3.INF:
		var away := global_position - (target.global_position if is_instance_valid(target) else home)
		retreat_point = global_position + Vector3(away.x, 0, away.z).normalized() * RETREAT_DISTANCE
	_set_state(State.RETREAT)
	retreat_started.emit()


func _tick_retreat(delta: float) -> void:
	if _flat_dist(retreat_point) > ARRIVE_DIST:
		_walk_to(retreat_point, data.move_speed * RETREAT_SPEED_MULT, delta)
		return
	if retreat_sector != &"":
		retreated.emit(retreat_sector)
		queue_free()
		return
	start_resting()


## Schlafen/Ruhen: regeneriert bis REST_HEAL_TO, wacht bei Treffern oder naher Annaeherung auf.
func start_resting() -> void:
	home = global_position
	target = null
	_set_state(State.REST)


func _tick_rest(delta: float) -> void:
	if hp_ratio() < REST_HEAL_TO:
		hp = minf(hp + max_hp * REST_HEAL_RATE * delta, max_hp * REST_HEAL_TO)
		if hp_ratio() >= REST_HEAL_TO:
			_has_retreated = false
		_update_label()
	var g := _nearest_guardian(WAKE_RADIUS * size_scale)
	if g != null:
		start_fight(g)


# --- Hilfen ----------------------------------------------------------------------------
func _walk_to(p: Vector3, speed: float, delta: float) -> void:
	var to := Vector3(p.x - global_position.x, 0.0, p.z - global_position.z)
	if to.length() < 0.01:
		return
	var step := minf(speed * delta, to.length())
	global_position += to.normalized() * step
	rotation.y = atan2(to.x, to.z)
	_walk_speed = step / delta


func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


func _nearest_guardian(radius: float) -> Node3D:
	var best: Node3D = null
	for g in get_tree().get_nodes_in_group("guardian"):
		var d := global_position.distance_to((g as Node3D).global_position)
		if d <= radius and (best == null or d < global_position.distance_to(best.global_position)):
			best = g
	return best


func _process(delta: float) -> void:
	super(delta)
	var k := 0.0
	if state == State.CALLING:
		k = 1.0 - _channel_t / maxf(data.call_channel_time, 0.01)
	_mat.emission_energy_multiplier = lerpf(GLOW_ENERGY, AURA_PEAK, k)
	_aura.light_energy = AURA_LIGHT * k
	_animate_rig(delta)


## Pose aus dem Zustand: Ausholen zum Schlag, Ruf (Schrei/In-sich-Gehen), Ruhe; sonst Gang/Atmen.
func _animate_rig(delta: float) -> void:
	var pose := GiantRig.Pose.IDLE
	var progress := 0.0
	match state:
		State.SLAM:
			pose = GiantRig.Pose.SLAM
			progress = 1.0 - _slam_t / SLAM_WINDUP
		State.CALLING:
			var roar := data.call_style == CreatureData.CallStyle.ROAR
			pose = GiantRig.Pose.ROAR if roar else GiantRig.Pose.MEDITATE
			progress = 1.0 - _channel_t / maxf(data.call_channel_time, 0.01)
		State.REST:
			pose = GiantRig.Pose.REST
	_rig.animate(delta, _walk_speed, pose, progress)


func _update_label() -> void:
	if _label == null:
		return
	_bar.set_ratio(hp / max_hp)
	if not is_alive():
		_label.text = display_name + "  – BESIEGT"
		return
	var t := display_name
	if armored_zone_count() > 0:
		t += "\nRUESTUNG %d (%d Zonen)" % [armor_integrity, armored_zone_count()]
	t += _state_text()
	if _dmg_show > 0.0:
		t += "\n-%d %s" % [last_damage, last_point]
	_label.text = t


func _state_text() -> String:
	match state:
		State.CALLING:
			return "\n!! RUFT DAS RUDEL !!" if data.call_style == CreatureData.CallStyle.ROAR \
					else "\n~ sammelt sich ~"
		State.SLAM:
			return "\n! HOLT AUS !"
		State.RETREAT:
			return "\nzieht sich zurueck"
		State.REST:
			return "\nZzz"
	return ""
