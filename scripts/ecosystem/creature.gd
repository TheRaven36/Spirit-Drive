class_name Creature
extends CharacterBody3D
## Kleines Tier des Oekosystems (Greybox): neutrale Fauna oder Mitglied eines spirit-gepraegten Rudels.
## Daten aus CreatureData; jedes Rudel hat genau EIN Verhaltensprofil (data.behavior).
##
## NEUTRAL     grast um seinen Heimpunkt, flieht vor Rudeln, Gross-Monstern und Guardians,
##             hinterlaesst ab und zu Dung (hoechstens MAX_DROPS), erlegt -> Material (Fell/Chitin/Dung).
## PACK idle   bedraengt neutrale Tiere in der Naehe (verscheucht sie, kein Schaden – die echte Jagd
##             bleibt den Alphas). Ein Treffer alarmiert das ganze Rudel (Geschwister im selben Knoten).
##   RANGED      haelt Abstand (RANGED_BAND) und schiesst mit Telegraph auf den vorausberechneten
##               Guardian-Punkt: wenig Schaden, aber in der Luft/am Seil kostet ein Treffer Momentum.
##   WALL_CLING  rueckt ein Gross-Monster an (und kaempft es noch nicht), klettert es an die naechste
##               Wand und wartet; sobald das Monster kaempft, springt es ab und greift gezielt ein.
##   DEFENSIVE   haelt die Stellung (Heimpunkt bzw. beim Gross-Monster) und greift erst an, wenn das
##               Monster kaempft, der Guardian die Stellung betritt oder das Rudel angegriffen wird.
## FLYER (Luft-Add, keine Schwerkraft) kreist im Luftraum ueber seinem Heimpunkt bzw. ueber dem Guardian.
##   DIVE        kreist hoch ueber dem Ziel, leuchtet auf und stuerzt auf einer festen Bahn auf den
##               vorausberechneten Punkt: Treffer = Schaden + Stoss. Ausweichen laesst es in den Boden
##               krachen, ein Treffer im Sturz holt es herunter -> kurz betaeubt am Boden (Konter-Fenster).
##   AIR_RANGED  haelt Hoehe und Abstand (AIR_HEIGHT/AIR_ORBIT) und stoert aus der Luft mit Momentum-Schuessen.
##   Haengt ein Guardian-Seil am Flieger (riskantes Grapple-Ziel), greift er sofort an.
## Schaden am Guardian toetet vorerst nicht (stoppt bei 1 HP, wie das Klima – es gibt noch keinen Tod).

signal died(creature: Creature, killer: Node)
signal shot_fired(target: Node3D)
signal dive_started(target: Node3D)

enum State { IDLE, FLEE, HARASS, ENGAGE, CLING, HOLD, DIVE }

const GRAVITY := 25.0
const WANDER_RADIUS := 10.0
const WANDER_PAUSE := Vector2(1.5, 4.0)
## Neutral: Fluchtradius vor Rudel-Tieren/Guardian; vor Gross-Monstern doppelt so weit.
const FLEE_RADIUS := 9.0
const HARASS_RADIUS := 16.0
const HARASS_DIST := 3.0
const AGGRO_RADIUS := 22.0
## Weiter als das vom Heimpunkt -> Kampf abbrechen, zurueck.
const LEASH_RADIUS := 45.0
const MELEE_RANGE := 2.0
const MELEE_COOLDOWN := 1.3
const KNOCKBACK := 4.0
const FLASH_TIME := 0.12
const MAX_DROPS := 2
## Fernkampf: Wunsch-Abstand (min, max), Schussweite, Takt, Telegraph-Dauer, Projektil.
const RANGED_BAND := Vector2(10.0, 18.0)
const SHOT_RANGE := 30.0
const SHOT_INTERVAL := 2.4
const SHOT_TELEGRAPH := 0.35
const SHOT_SPEED := 45.0
const SHOT_HIT_RADIUS := 1.4
const SHOT_LIFETIME := 1.5
## Anteil der Geschwindigkeit, der einem Guardian in der Luft/am Seil nach einem Treffer bleibt.
const MOMENTUM_KEEP := 0.55
## Wandklammern: Bedrohungs-Radius um ein Gross-Monster, Wand-Suche, Kletterhoehe, Tempo.
const THREAT_RADIUS := 28.0
const WALL_SEARCH := 22.0
const WALL_RAYS := 12
const CLING_HEIGHT := 5.0
const CLIMB_SPEED := 4.0
## Defensiv: Stellungs-Radius; Gross-Monster im Umkreis von GUARD_LINK_RADIUS werden bewacht.
const DEFEND_RADIUS := 9.0
const GUARD_LINK_RADIUS := 45.0
## Flieger: Flughoehe ueber dem Heimpunkt (Spawn), Lenk-Traegheit, Kreis-Tempo um das Ziel (rad/s).
const FLY_HEIGHT := 9.0
const AIR_ACCEL := 4.0
const ORBIT_SPEED := 0.6
## Sturzflug: Kreis ueber dem Ziel (Hoehe, Radius), Takt, Telegraph, Tempo, Dauer, Treffer, Stoss, Betaeubung.
const DIVE_HEIGHT := 12.0
const DIVE_ORBIT := 7.0
const DIVE_INTERVAL := 3.5
const DIVE_TELEGRAPH := 0.5
const DIVE_SPEED := 30.0
const DIVE_MAX_TIME := 1.2
const DIVE_HIT_RADIUS := 2.0
const DIVE_KNOCKBACK := 12.0
const DIVE_STUN := 1.5
## Lebensbalken: Breite relativ zur Koerpergroesse, Abstand ueber dem Koerper (m).
const BAR_WIDTH := 1.2
const BAR_MIN_WIDTH := 0.9
const BAR_THICKNESS := 0.22
const BAR_GAP := 0.5
## Luft-Beschuss: Hoehe ueber dem Ziel und Kreis-Radius (liegt im RANGED_BAND).
const AIR_HEIGHT := 10.0
const AIR_ORBIT := 14.0
## Koerper aus facettierten Brocken statt Kasten/Kugel (Einheitsgroesse, body_size skaliert):
## je Teil [Ausdehnung (Breite, Hoehe, Laenge), Mitte]; vorne = +z. Neutral: Leib + Kopf; Rudel: Leib,
## Kopf, Rueckenstacheln; Flieger: schlanker Leib + zwei flache Fluegel.
const BODY_PARTS := {
	"neutral": [[Vector3(0.8, 0.75, 1.2), Vector3.ZERO], [Vector3(0.45, 0.4, 0.55), Vector3(0, 0.2, 0.65)]],
	"pack": [[Vector3(0.9, 0.8, 1.1), Vector3.ZERO], [Vector3(0.5, 0.45, 0.5), Vector3(0, 0.15, 0.6)],
			[Vector3(0.14, 0.5, 0.14), Vector3(0, 0.45, 0.1)], [Vector3(0.12, 0.4, 0.12), Vector3(0, 0.42, -0.25)]],
	"flyer": [[Vector3(0.4, 0.35, 1.1), Vector3.ZERO], [Vector3(0.9, 0.08, 0.6), Vector3(0.55, 0.05, 0)],
			[Vector3(0.9, 0.08, 0.6), Vector3(-0.55, 0.05, 0)]],
}
const BODY_SEGMENTS := 7
const BODY_ROUGHNESS := 0.25
## Hoehe des Einheits-Brockens (OrganicMesh.boulder: Hoehe = 1,4 x Radius, Radius 0.5).
const BOULDER_HEIGHT := 0.7

@export var data: CreatureData

var hp := 1.0
var max_hp := 1.0
var state := State.IDLE
var home := Vector3.ZERO
## Sichtweiten-Faktor (DayNightCycle.monster_modifiers().sight), vom Ecosystem gesetzt.
var sight_mult := 1.0
var drops_left := MAX_DROPS
var target: Node3D

var _wander_to := Vector3.ZERO
var _wander_t := 0.0
var _melee_t := 0.0
var _shot_t := SHOT_INTERVAL * 0.5
var _telegraph_t := -1.0
var _drop_t := 0.0
var _flash := 0.0
var _wall_point := Vector3.ZERO
var _wall_normal := Vector3.ZERO
var _climbing := false
var _orbit := 0.0
var _dive_cd := DIVE_INTERVAL * 0.5
var _dive_left := 0.0
var _dive_dir := Vector3.ZERO
var _stun_t := 0.0
var _mat: StandardMaterial3D
var _visual: MeshInstance3D
var _bar: HealthBar3D

static var _bodies := {}


## Neues Tier aus Daten an pos (global, erst nach add_child gesetzt).
static func create(d: CreatureData) -> Creature:
	var c := Creature.new()
	c.data = d
	c.name = String(d.id)
	return c


func _ready() -> void:
	max_hp = data.max_hp
	hp = max_hp
	home = global_position
	_wander_to = home
	_drop_t = data.drop_interval
	add_to_group("creature")
	if not is_neutral():
		add_to_group("pack_creature")
	_build_body()
	_add_health_bar()


func _build_body() -> void:
	var s := data.body_size
	var shape := SphereShape3D.new()
	shape.radius = s * 0.5
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = s * 0.5
	add_child(cs)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = data.color.darkened(0.3) if not is_neutral() else data.color
	_mat.emission_enabled = not is_neutral()
	_mat.emission = data.color
	_visual = MeshInstance3D.new()
	_visual.mesh = _body_mesh(_body_kind())
	_visual.scale = Vector3.ONE * s
	_visual.material_override = _mat
	_visual.position.y = s * 0.5
	add_child(_visual)
	if not is_neutral():
		var lp := LockPoint.new()
		lp.label = data.display_name
		lp.radius = s * 0.6
		lp.center_on_shape = true
		cs.add_child(lp)


func _body_kind() -> String:
	if is_neutral():
		return "neutral"
	return "flyer" if is_flying() else "pack"


## Koerper aus facettierten Brocken (je Art einmal gebaut, von allen Tieren geteilt).
static func _body_mesh(kind: String) -> ArrayMesh:
	if not _bodies.has(kind):
		var parts := []
		var shapes: Array = BODY_PARTS[kind]
		for i in shapes.size():
			var extent: Vector3 = shapes[i][0]
			var mesh := OrganicMesh.boulder(0.5, BODY_ROUGHNESS, 20 + i, Color.WHITE, BODY_SEGMENTS)
			var xf := Transform3D(Basis.from_scale(Vector3(extent.x, extent.y / BOULDER_HEIGHT, extent.z)), shapes[i][1])
			parts.append([mesh, xf])
		_bodies[kind] = OrganicMesh.merged(parts)
	return _bodies[kind]


## Lebensbalken ueber dem Koerper; neutrale Tiere zeigen ihn erst nach dem ersten Treffer.
func _add_health_bar() -> void:
	var s := data.body_size
	_bar = HealthBar3D.create(maxf(s * BAR_WIDTH, BAR_MIN_WIDTH), BAR_THICKNESS)
	_bar.position.y = s + BAR_GAP
	_bar.visible = not is_neutral()
	add_child(_bar)


func is_neutral() -> bool:
	return data.kind == CreatureData.Kind.NEUTRAL


func is_alive() -> bool:
	return hp > 0.0


func is_lockable() -> bool:
	return is_alive()


func is_clinging() -> bool:
	return state == State.CLING and _climbing


## Neutrale Tiere zaehlen als NATURE (kein Spirit), Rudel nach ihrem Element.
func get_spirit_pillar() -> SpiritData.Pillar:
	return SpiritData.ELEMENT_PILLAR[data.element] if not is_neutral() else SpiritData.Pillar.NATURE


func take_hit(damage: float, dir: Vector3, source: Node) -> void:
	if not is_alive():
		return
	if is_diving():
		_end_dive(DIVE_STUN)  # im Sturz erwischt -> abgefangen
	hp -= damage
	_bar.set_ratio(hp / max_hp)
	_bar.visible = true
	_flash = FLASH_TIME
	velocity += Vector3(dir.x, 0.0, dir.z).normalized() * KNOCKBACK
	if hp <= 0.0:
		_die(source)
		return
	if not is_neutral():
		_alert_pack()


## Ganzes Rudel (Geschwister mit derselben Art) greift den naechsten Guardian an.
func _alert_pack() -> void:
	for c in get_parent().get_children():
		if c is Creature and (c as Creature).data == data and (c as Creature).is_alive():
			(c as Creature).engage()


func engage() -> void:
	var g := nearest_guardian(LEASH_RADIUS)
	if g == null:
		return
	target = g
	_climbing = false
	state = State.ENGAGE
	_orbit = atan2(global_position.z - g.global_position.z, global_position.x - g.global_position.x)


func _die(killer: Node) -> void:
	hp = 0.0
	# Von einem Alpha gerissen -> keine Beute fuer den Spieler.
	if not (killer is BigMonster):
		for item in data.loot:
			_drop(item)
	died.emit(self, killer)
	queue_free()


func _drop(item: String) -> void:
	LootPickup.drop(get_parent(), item, global_position + Vector3.UP)


# --- Ablauf -------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	if not is_alive():
		return
	_tick(delta)
	if is_neutral():
		_think_neutral(delta)
	elif is_flying():
		_think_air(delta)
	else:
		_think_pack(delta)
	_move(delta)


func _tick(delta: float) -> void:
	_melee_t = maxf(_melee_t - delta, 0.0)
	_stun_t = maxf(_stun_t - delta, 0.0)
	_wander_t -= delta
	if data.drop_interval > 0.0 and drops_left > 0:
		_drop_t -= delta
		if _drop_t <= 0.0:
			_drop_t = data.drop_interval
			drops_left -= 1
			_drop(data.drop_item)


func _move(delta: float) -> void:
	if not is_clinging() and (not is_flying() or is_stunned()):
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if is_diving() and get_slide_collision_count() > 0:
		_dive_collided(get_slide_collision(0).get_collider())


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	var telegraph := 3.0 if _telegraph_t >= 0.0 else 0.0
	_mat.emission_energy_multiplier = 1.0 + telegraph + _flash / FLASH_TIME * 4.0
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length() > 0.5:
		_visual.rotation.y = atan2(flat.x, flat.z)


# --- Neutral --------------------------------------------------------------------
func _think_neutral(delta: float) -> void:
	var threat := _nearest_threat()
	if threat != null:
		state = State.FLEE
		_steer(global_position + _flat(global_position - threat.global_position), data.move_speed * 1.6, delta)
		return
	state = State.IDLE
	_wander(delta)


## Rudel-Tier/Guardian in FLEE_RADIUS oder Gross-Monster im doppelten Radius.
func _nearest_threat() -> Node3D:
	for n in get_tree().get_nodes_in_group("pack_creature") + get_tree().get_nodes_in_group("guardian"):
		if _dist(n as Node3D) <= FLEE_RADIUS:
			return n
	for m in get_tree().get_nodes_in_group("big_monster"):
		if (m as BigMonster).is_active() and _dist(m as Node3D) <= FLEE_RADIUS * 2.0:
			return m
	return null


func _wander(delta: float) -> void:
	if _wander_t <= 0.0:
		_wander_t = randf_range(WANDER_PAUSE.x, WANDER_PAUSE.y)
		_wander_to = home + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * WANDER_RADIUS
	_steer(_wander_to, data.move_speed * 0.4, delta)


# --- Rudel ------------------------------------------------------------------------
func _think_pack(delta: float) -> void:
	match data.behavior:
		CreatureData.Behavior.WALL_CLING:
			if _think_cling(delta):
				return
		CreatureData.Behavior.DEFENSIVE:
			if _think_defensive(delta):
				return
	if state == State.ENGAGE:
		_fight(delta)
		return
	var g := nearest_guardian(AGGRO_RADIUS * sight_mult)
	if g != null and data.behavior != CreatureData.Behavior.DEFENSIVE:
		engage()
		return
	_harass_or_wander(delta)


func _harass_or_wander(delta: float) -> void:
	var prey := _nearest_neutral(HARASS_RADIUS)
	if prey == null:
		state = State.IDLE
		_wander(delta)
		return
	state = State.HARASS
	if _dist(prey) > HARASS_DIST:
		_steer(prey.global_position, data.move_speed * 0.7, delta)
	else:
		_brake(delta)


func _nearest_neutral(radius: float) -> Creature:
	var best: Creature = null
	for c in get_tree().get_nodes_in_group("creature"):
		var cr := c as Creature
		if cr.is_neutral() and cr.is_alive() and _dist(cr) <= radius and (best == null or _dist(cr) < _dist(best)):
			best = cr
	return best


## Kampf gegen target; Abbruch, wenn es weg ist oder der Heimpunkt zu weit entfernt liegt.
func _fight(delta: float) -> void:
	if _target_lost():
		return
	if data.behavior == CreatureData.Behavior.RANGED:
		_fight_ranged(delta)
	else:
		_fight_melee(delta)


func _fight_melee(delta: float) -> void:
	if _dist(target) > MELEE_RANGE:
		_steer(target.global_position, data.move_speed, delta)
		return
	_brake(delta)
	if _melee_t <= 0.0:
		_melee_t = MELEE_COOLDOWN
		hurt_guardian(target, data.attack_damage)


# --- Fernkampf ----------------------------------------------------------------------
func _fight_ranged(delta: float) -> void:
	var d := _dist(target)
	if d < RANGED_BAND.x:
		_steer(global_position + _flat(global_position - target.global_position), data.move_speed, delta)
	elif d > RANGED_BAND.y:
		_steer(target.global_position, data.move_speed, delta)
	else:
		_brake(delta)
	_tick_shot(delta)


## Takt -> Telegraph (Aufleuchten) -> Schuss, nur mit freier Schusslinie in Reichweite.
func _tick_shot(delta: float) -> void:
	if _telegraph_t >= 0.0:
		_telegraph_t -= delta
		if _telegraph_t < 0.0:
			fire_at(target)
		return
	_shot_t -= delta
	if _shot_t <= 0.0 and global_position.distance_to(target.global_position) <= SHOT_RANGE:
		_shot_t = SHOT_INTERVAL
		_telegraph_t = SHOT_TELEGRAPH


## Schuss auf den vorausberechneten Punkt (treffsicher auch gegen schwingende Guardians).
func fire_at(t: Node3D) -> void:
	var from := global_position + Vector3.UP * data.body_size
	var aim := _lead_point(t, from, SHOT_SPEED)
	if not _line_free(from, aim, t):
		return
	var shot := MomentumShot.new()
	shot.shooter = self
	shot.target = t
	shot.damage = data.attack_damage
	shot.direction = (aim - from).normalized()
	shot.color = data.color
	get_parent().add_child(shot)
	shot.global_position = from
	shot_fired.emit(t)


## Punkt, an dem t sein wird, wenn etwas mit speed von from aus ankommt (Vorhalt).
static func _lead_point(t: Node3D, from: Vector3, speed: float) -> Vector3:
	var aim := t.global_position
	if t is CharacterBody3D:
		aim += (t as CharacterBody3D).velocity * from.distance_to(aim) / speed
	return aim


func _line_free(from: Vector3, to: Vector3, t: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.collider == t


# --- Wandklammern ----------------------------------------------------------------------
## true = Zug erledigt (klettert/haengt/springt ab).
func _think_cling(delta: float) -> bool:
	var m := _nearest_big_monster(THREAT_RADIUS)
	if m == null or m.is_fighting():
		if state == State.CLING:
			# Monster kaempft -> abspringen und gezielt eingreifen; Monster weg -> herunter.
			_climbing = false
			state = State.IDLE
			if m != null:
				engage()
		return false
	if state != State.CLING:
		var wall := _find_wall()
		if wall.is_empty():
			return false
		_wall_point = wall.position
		_wall_normal = wall.normal
		state = State.CLING
	_cling_step(delta)
	return true


func _cling_step(delta: float) -> void:
	if not _climbing:
		_steer(_wall_point, data.move_speed * 1.3, delta)
		if _flat(_wall_point - global_position).length() <= data.body_size + 0.6:
			_climbing = true
		return
	velocity = -_wall_normal * 0.5
	velocity.y = CLIMB_SPEED if global_position.y < _wall_point.y + CLING_HEIGHT else 0.0


## Naechste senkrechte Flaeche (Fels/Saeule/Wand, kein Monster) im Umkreis WALL_SEARCH.
func _find_wall() -> Dictionary:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.5
	var best := {}
	for i in WALL_RAYS:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / WALL_RAYS)
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * WALL_SEARCH)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty() or absf(hit.normal.y) > 0.3 or not (hit.collider is StaticBody3D) \
				or (hit.collider as Node).is_in_group("big_monster"):
			continue
		if best.is_empty() or from.distance_to(hit.position) < from.distance_to(best.position):
			best = hit
	return best


# --- Defensiv ---------------------------------------------------------------------------
## true = Zug erledigt (haelt Stellung). Greift an, sobald das bewachte Monster kaempft oder
## der Guardian die Stellung betritt; ein Treffer am Rudel loest engage() direkt aus.
func _think_defensive(delta: float) -> bool:
	if state == State.ENGAGE:
		return false
	var m := _nearest_big_monster(GUARD_LINK_RADIUS, home)
	var post := home if m == null else m.global_position.lerp(home, 0.5)
	var g := nearest_guardian(AGGRO_RADIUS * sight_mult)
	if (m != null and m.is_fighting()) or (g != null and _flat(g.global_position - post).length() <= DEFEND_RADIUS):
		engage()
		return false
	state = State.HOLD
	if _flat(post - global_position).length() > 2.0:
		_steer(post, data.move_speed * 0.6, delta)
	else:
		_brake(delta)
	return true


# --- Flieger ------------------------------------------------------------------------------
func is_flying() -> bool:
	return data.kind == CreatureData.Kind.FLYER


func is_diving() -> bool:
	return state == State.DIVE


func is_stunned() -> bool:
	return _stun_t > 0.0


func _think_air(delta: float) -> void:
	if is_stunned():
		_brake(delta)
		return
	if is_diving():
		_dive_step(delta)
		return
	if state != State.ENGAGE:
		if nearest_guardian(AGGRO_RADIUS * sight_mult) != null or is_hooked():
			engage()
		else:
			_wander_air(delta)
		return
	if _target_lost():
		return
	if is_hooked():
		# Riskantes Grapple-Ziel: wer sich anhaengt, provoziert den naechsten Angriff sofort.
		_dive_cd = minf(_dive_cd, 0.0)
		_shot_t = minf(_shot_t, 0.0)
	if data.behavior == CreatureData.Behavior.DIVE:
		_fight_dive(delta)
	else:
		_fly_to(_orbit_point(AIR_HEIGHT, AIR_ORBIT, delta), data.move_speed, delta)
		_tick_shot(delta)


## Haengt gerade ein Guardian-Seil an diesem Tier?
func is_hooked() -> bool:
	for g in get_tree().get_nodes_in_group("guardian"):
		var hooks: Array = g.get("hooks") if g.get("hooks") is Array else []
		for h in hooks:
			if h.active and h.target == self:
				return true
	return false


func _wander_air(delta: float) -> void:
	state = State.IDLE
	if _wander_t <= 0.0:
		_wander_t = randf_range(WANDER_PAUSE.x, WANDER_PAUSE.y)
		_wander_to = home + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * WANDER_RADIUS
	_fly_to(_wander_to, data.move_speed * 0.4, delta)


## Kreisbahn um das Ziel in height Metern Hoehe (folgt dem Guardian auch in die Vertikale).
func _orbit_point(height: float, radius: float, delta: float) -> Vector3:
	_orbit += ORBIT_SPEED * delta
	return target.global_position + Vector3(cos(_orbit) * radius, height, sin(_orbit) * radius)


## Frei im Raum lenken; bremst kurz vor dem Ziel ab (Geschwindigkeit <= Restweg pro Sekunde).
func _fly_to(p: Vector3, speed: float, delta: float) -> void:
	velocity = velocity.move_toward((p - global_position).limit_length(speed), speed * AIR_ACCEL * delta)


func _fight_dive(delta: float) -> void:
	if _telegraph_t >= 0.0:
		velocity = velocity.move_toward(Vector3.ZERO, data.move_speed * AIR_ACCEL * delta)
		_telegraph_t -= delta
		if _telegraph_t < 0.0:
			start_dive()
		return
	_fly_to(_orbit_point(DIVE_HEIGHT, DIVE_ORBIT, delta), data.move_speed, delta)
	_dive_cd -= delta
	if _dive_cd <= 0.0 and _line_free(_center(), target.global_position, target):
		_dive_cd = DIVE_INTERVAL
		_telegraph_t = DIVE_TELEGRAPH


## Sturzflug auf den vorausberechneten Punkt – die Bahn steht fest, Ausweichen lohnt sich.
func start_dive() -> void:
	_dive_dir = (_lead_point(target, _center(), DIVE_SPEED) - _center()).normalized()
	_dive_left = DIVE_MAX_TIME
	velocity = _dive_dir * DIVE_SPEED
	state = State.DIVE
	dive_started.emit(target)


func _dive_step(delta: float) -> void:
	_dive_left -= delta
	velocity = _dive_dir * DIVE_SPEED
	if is_instance_valid(target) and _center().distance_to(target.global_position) <= DIVE_HIT_RADIUS:
		_dive_hit()
	elif _dive_left <= 0.0:
		_end_dive(0.0)


## Kollision im Sturz: das Ziel = Treffer, alles andere (Boden, Saeule) = Absturz mit Betaeubung.
func _dive_collided(collider: Object) -> void:
	if collider == target:
		_dive_hit()
	else:
		_end_dive(DIVE_STUN)


func _dive_hit() -> void:
	disrupt_momentum(target, data.attack_damage)
	if target is CharacterBody3D:
		(target as CharacterBody3D).velocity += _dive_dir * DIVE_KNOCKBACK
	_end_dive(0.0)


func _end_dive(stun: float) -> void:
	state = State.ENGAGE if is_instance_valid(target) else State.IDLE
	_stun_t = stun
	velocity = Vector3.ZERO if stun > 0.0 else Vector3.UP * data.move_speed


func _center() -> Vector3:
	return global_position + Vector3.UP * data.body_size * 0.5


# --- Hilfen --------------------------------------------------------------------------------
## Ziel weg oder zu weit vom Heimpunkt -> Kampf abbrechen (true).
func _target_lost() -> bool:
	if target != null and is_instance_valid(target) and home.distance_to(target.global_position) <= LEASH_RADIUS:
		return false
	target = null
	state = State.IDLE
	return true


func nearest_guardian(radius: float) -> Node3D:
	var best: Node3D = null
	for g in get_tree().get_nodes_in_group("guardian"):
		if _dist(g as Node3D) <= radius and (best == null or _dist(g as Node3D) < _dist(best)):
			best = g
	return best


func _nearest_big_monster(radius: float, from := Vector3.INF) -> BigMonster:
	var p := global_position if from == Vector3.INF else from
	var best: BigMonster = null
	for m in get_tree().get_nodes_in_group("big_monster"):
		var bm := m as BigMonster
		var d := p.distance_to(bm.global_position)
		if bm.is_active() and d <= radius and (best == null or d < p.distance_to(best.global_position)):
			best = bm
	return best


func _steer(p: Vector3, speed: float, delta: float) -> void:
	var v := _flat(p - global_position).normalized() * speed
	velocity.x = move_toward(velocity.x, v.x, speed * 6.0 * delta)
	velocity.z = move_toward(velocity.z, v.z, speed * 6.0 * delta)


func _brake(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, data.move_speed * 6.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, data.move_speed * 6.0 * delta)


func _dist(n: Node3D) -> float:
	return global_position.distance_to(n.global_position)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Schaden am Guardian (0 HP = Tod, Wiedereinstieg macht der GuardianController).
static func hurt_guardian(g: Node, damage: float) -> void:
	var hc := g.get("health") as HealthComponent
	if hc != null:
		hc.take_damage(damage)


## Treffer eines Fernkampf-Schusses: wenig Schaden, aber in der Luft/am Seil bleibt nur MOMENTUM_KEEP.
static func disrupt_momentum(g: Node, damage: float) -> void:
	hurt_guardian(g, damage)
	var body := g as CharacterBody3D
	if body != null and not body.is_on_floor():
		body.velocity *= MOMENTUM_KEEP
