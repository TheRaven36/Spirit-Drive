class_name Prologue
extends Node3D
## Prolog-Areal (Greybox unter Areas/): fuehrt organisch in die Welt, das rohe Basis-Equipment und
## Boden-/Luftkampf ein. Einzelspieler-Einstieg: gefuehrt wird der erste Guardian der Gruppe "guardian".
##
## Ablauf (Step):
##   WANDER   orientierungslos umherstreifen. Naehe zu "KeyDrop": ein helles Portal blitzt kurz auf
##            (Rueckbezug fuer das spaetere Zeit-Paradoxon) und ein Schluessel faellt vor dem Spieler zu Boden.
##   KEY      Schluessel aufheben (Rucksack).
##   RUIN     mit dem Schluessel das Sued-Tor der Ruine oeffnen (Schluessel wird verbraucht).
##   HARNESS  auf den Sockeln: Guardian-Geschirr, altes Jagdmesser, alte Hueft-Haken (schwache Erstausfuehrung).
##            Erst mit allen dreien oeffnet sich das Nord-Tor zum Aussenbereich.
##   STATUES  drei SpiritStatues: mit Geschirr leuchten sie und lassen sich aktivieren -> Start-Spirit frei
##            + kurze Konfrontation (WAVES nach Zahl der Befreiungen: erst Boden-Adds, dann Luft-Fernkampf,
##            dann Sturzflieger). Immer nur eine Konfrontation zur Zeit.
##   DONE     Lichtimpuls -> der Chronist zieht in die Basis (QuestLog-Infrastruktur CHRONICLER). Das Portal
##            im Norden fuehrt an den Startpunkt der Welt zurueck; danach entlaedt sich das Areal.
##
## Ort: ein ummauerter Ruinenhof weit vor der Kueste (eigener Boden, Umfassungsmauer, unsichtbare Decke) –
## bewusst abgeschlossen, der Prolog ist kein Teil der offenen Welt. Die Ruine ist ein Durchgang in einer
## Querwand ueber die ganze Hofbreite (so hoch wie die Umfassungsmauer): der Nord-Teil mit Statuen und
## Grapple-Pfeilern ist nur durch die Ruine erreichbar.
## start_active = false (world.tscn, bestehende Tests): das Areal entfernt sich sofort. main.tscn startet damit.

signal step_changed(step: Step)
signal portal_flashed
signal spirit_freed(spirit: SpiritData)
signal light_pulse
signal finished(guardian: GuardianController)

enum Step { WANDER, KEY, RUIN, HARNESS, STATUES, DONE }

const KEY_ITEM := "portal_schluessel"
const GEAR: Array[String] = ["guardian_geschirr", "altes_messer", "alte_haken"]
const CHRONICLER := "chronicler"
## Konfrontation je Befreiung (Index = schon befreite Spirits): Art-ID + Anzahl.
const WAVES := [
	[{"id": &"felskraller", "count": 3}],
	[{"id": &"felskraller", "count": 2}, {"id": &"nebelschwinge", "count": 2}],
	[{"id": &"funkenspeier", "count": 2}, {"id": &"aschenfalke", "count": 2}, {"id": &"nebelschwinge", "count": 1}],
]
const WAVE_RADIUS := 10.0
const KEY_TRIGGER := 10.0
const PORTAL_HEIGHT := 3.0
const PORTAL_RADIUS := 1.8
const PORTAL_FLASH := 0.35
const KEY_FALL := 0.6
const PICKUP_RADIUS := 1.3
const PICKUP_SIZE := 0.5
const SPAWN_LIFT := 1.2
const PULSE_TIME := 2.5
const PULSE_HEIGHT := 120.0
const LIGHT_COLOR := Color(1.0, 0.92, 0.6)
const RUIN_COLOR := Color(0.42, 0.4, 0.37)
## Hof: Kantenlaenge, Hoehe und Staerke der Umfassungsmauer.
const FIELD_SIZE := 220.0
const WALL_HEIGHT := 60.0
const WALL_THICKNESS := 2.0
## Boden-Toenung (Tint auf RUIN_COLOR): moosig gruen.
const GROUND_TINT := Color(0.95, 1.15, 0.9)
## Ruine: Mitte (z), Tiefe, Hallen-Breite/-Hoehe; Sockel quer in der Halle.
const RUIN_Z := 20.0
const RUIN_DEPTH := 16.0
const HALL_WIDTH := 16.0
const HALL_HEIGHT := 8.0
const PEDESTAL_X := [-4.0, 0.0, 4.0]
const PEDESTAL_SIZE := Vector3(1.2, 1.0, 1.2)
## Grapple-Pfeiler (x, z, Hoehe): im Nord-Teil fuer den Luftkampf, zwei im Sueden als Landmarken.
const ANCHORS := [
	Vector3(-30, -10, 22), Vector3(30, -10, 22), Vector3(-80, -50, 30), Vector3(80, -50, 30),
	Vector3(-25, -45, 26), Vector3(25, -45, 26), Vector3(-15, -90, 28), Vector3(15, -90, 28),
	Vector3(-70, 60, 14), Vector3(70, 60, 14),
]
const OBJECTIVES := {
	Step.WANDER: "Wo bin ich? Sieh dich um.",
	Step.KEY: "Etwas ist vor dir zu Boden gefallen.",
	Step.RUIN: "Der Schluessel passt zur Ruine im Norden.",
	Step.HARNESS: "Nimm Geschirr und Werkzeuge von den Sockeln.",
	Step.STATUES: "Befreie die Spirits aus den Statuen (%d/3).",
	Step.DONE: "Folge dem Licht durch das Portal im Norden.",
}

@export var start_active := false
@export var catalog: FaunaCatalog

var step := Step.WANDER
var guardian: GuardianController
var freed_count := 0
## Lebende Adds der laufenden Konfrontation.
var wave: Array[Creature] = []

var _return_point := Vector3.ZERO
var _exit_portal: Node3D


func _ready() -> void:
	if not start_active:
		queue_free()
		return
	add_to_group("prologue")
	if catalog == null:
		catalog = FaunaCatalog.load_default()
	_build_field()
	_build_ruin()
	_build_gear()
	_build_exit()
	for st in statues():
		st.activation_requested.connect(activate_statue)
	_begin.call_deferred()  # Guardian ist nach uns ready (spaeter im Baum)


## Guardian ins Areal holen: ohne Geschirr/Werkzeuge, alle Spirits noch in ihren Statuen.
func _begin() -> void:
	guardian = get_tree().get_first_node_in_group("guardian") as GuardianController
	if guardian == null:
		return
	_return_point = guardian.global_position
	_place(guardian, ($Spawn as Node3D).global_position + Vector3.UP * SPAWN_LIFT)
	guardian.set_spawn_point(guardian.global_position)
	guardian.progress.strip_tools()
	guardian.spirit_roster.clear_spirits()


func statues() -> Array[SpiritStatue]:
	var out: Array[SpiritStatue] = []
	out.assign($Statues.get_children().filter(func(n: Node) -> bool: return n is SpiritStatue))
	return out


func objective() -> String:
	if step == Step.STATUES and not wave.is_empty():
		return "Wehre die Angreifer ab (%d uebrig)." % wave.size()
	var text: String = OBJECTIVES[step]
	return text % freed_count if step == Step.STATUES else text


func _set_step(s: Step) -> void:
	step = s
	step_changed.emit(s)


func _physics_process(_delta: float) -> void:
	if step == Step.WANDER and guardian != null and _flat_dist(guardian.global_position,
			($KeyDrop as Node3D).global_position) <= KEY_TRIGGER:
		drop_key()


# --- Schluessel + Portal-Blitz -------------------------------------------------------
func drop_key() -> void:
	var drop := ($KeyDrop as Node3D).global_position
	_flash_portal(drop + Vector3.UP * PORTAL_HEIGHT)
	var key := _make_pickup("Key", drop + Vector3.UP * PORTAL_HEIGHT, _on_key_taken)
	create_tween().tween_property(key, "global_position", drop + Vector3.UP * PEDESTAL_SIZE.y, KEY_FALL) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_set_step(Step.KEY)


## Nur ein Aufblitzen: waechst auf, verschwindet sofort wieder.
func _flash_portal(at: Vector3) -> void:
	var portal := _glow_mesh(SphereMesh.new(), Color.WHITE.lerp(Color(0.6, 0.8, 1.0), 0.5))
	(portal.mesh as SphereMesh).radius = PORTAL_RADIUS
	(portal.mesh as SphereMesh).height = PORTAL_RADIUS * 2.0
	portal.name = "PortalFlash"
	var light := OmniLight3D.new()
	light.light_energy = 8.0
	light.omni_range = 20.0
	portal.add_child(light)
	add_child(portal)
	portal.global_position = at
	portal.scale = Vector3.ONE * 0.1
	var tw := portal.create_tween()
	tw.tween_property(portal, "scale", Vector3.ONE, PORTAL_FLASH * 0.5)
	tw.tween_property(portal, "scale", Vector3.ONE * 0.01, PORTAL_FLASH * 0.5)
	tw.tween_callback(portal.queue_free)
	portal_flashed.emit()


func _on_key_taken(g: GuardianController) -> bool:
	if step != Step.KEY:
		return false
	g.progress.add_item(KEY_ITEM)
	_set_step(Step.RUIN)
	return true


# --- Hof + Ruine -----------------------------------------------------------------------
## Boden (Oberkante y = 0), Umfassungsmauer und unsichtbare Decke (nur Weltgrenze, Haken frei).
func _build_field() -> void:
	var outer := FIELD_SIZE + WALL_THICKNESS * 2.0
	var boxes: Array[Dictionary] = [BoxCluster.box(Vector3(0, -1, 0), Vector3(outer, 2, outer), GROUND_TINT)]
	for i in 4:
		var turn := Basis(Vector3.UP, PI * 0.5 * i)
		boxes.append(BoxCluster.box(turn * Vector3(0, WALL_HEIGHT * 0.5, (FIELD_SIZE + WALL_THICKNESS) * 0.5),
				Vector3(outer, WALL_HEIGHT, WALL_THICKNESS), Color.WHITE, turn))
	BoxCluster.add(self, "Field", boxes, RUIN_COLOR)
	BoxCluster.add_boundary(self, [BoxCluster.box(Vector3(0, WALL_HEIGHT + 0.5, 0), Vector3(outer, 1, outer), Color.WHITE)])


## Querwand mit Halle (Durchgang), Sockel und Grapple-Pfeiler als ein Cluster; die Tore extra.
func _build_ruin() -> void:
	var h := WALL_HEIGHT
	var half := FIELD_SIZE * 0.5 + WALL_THICKNESS
	var side := half - HALL_WIDTH * 0.5
	var boxes: Array[Dictionary] = []
	for dir: float in [-1.0, 1.0]:
		boxes.append(_box(Vector3(dir * (HALL_WIDTH * 0.5 + side * 0.5), h * 0.5, RUIN_Z), Vector3(side, h, RUIN_DEPTH)))
	boxes.append(_box(Vector3(0, (HALL_HEIGHT + h) * 0.5, RUIN_Z), Vector3(HALL_WIDTH, h - HALL_HEIGHT, RUIN_DEPTH)))
	for x: float in PEDESTAL_X:
		boxes.append(_box(Vector3(x, PEDESTAL_SIZE.y * 0.5, RUIN_Z), PEDESTAL_SIZE))
	for a: Vector3 in ANCHORS:
		boxes.append(_box(Vector3(a.x, a.z * 0.5, a.y), Vector3(3, a.z, 3)))
	BoxCluster.add(self, "Ruin", boxes, RUIN_COLOR)
	for gate: String in ["SouthGate", "NorthGate"]:
		var z := RUIN_Z + RUIN_DEPTH * 0.5 * (1.0 if gate == "SouthGate" else -1.0)
		BoxCluster.add(self, gate, [_box(Vector3(0, HALL_HEIGHT * 0.5, z),
				Vector3(HALL_WIDTH, HALL_HEIGHT, 1.0))], RUIN_COLOR.darkened(0.3))
	var lock := Area3D.new()
	lock.name = "GateLock"
	lock.collision_layer = 0
	lock.collision_mask = 1
	lock.position = Vector3(0, 1, RUIN_Z + RUIN_DEPTH * 0.5 + 2.0)
	lock.add_child(_sphere_shape(4.0))
	lock.body_entered.connect(_on_gate_reached)
	add_child(lock)


func _on_gate_reached(body: Node3D) -> void:
	var g := body as GuardianController
	if step != Step.RUIN or g == null or g.progress.count(KEY_ITEM) == 0:
		return
	g.progress.spend({KEY_ITEM: 1})
	_open_gate("SouthGate")
	_set_step(Step.HARNESS)


func is_gate_open(gate: String) -> bool:
	return get_node_or_null(gate) == null or (get_node(gate) as Node).is_queued_for_deletion()


func _open_gate(gate: String) -> void:
	for n: String in [gate, gate + "Mesh"]:
		if has_node(n):
			get_node(n).queue_free()


# --- Guardian-Geschirr + Basis-Werkzeuge ------------------------------------------------
func _build_gear() -> void:
	for i in GEAR.size():
		var pos := global_transform * Vector3(PEDESTAL_X[i], PEDESTAL_SIZE.y + PICKUP_SIZE, RUIN_Z)
		_make_pickup("Gear_" + GEAR[i], pos, _on_gear_taken.bind(GEAR[i]))


func _on_gear_taken(g: GuardianController, id: String) -> bool:
	if step != Step.HARNESS:
		return false
	g.progress.add_item(id)
	g.progress.equip(id)
	if GEAR.all(func(x: String) -> bool: return g.progress.equipped.values().has(x)):
		_open_gate("NorthGate")
		_set_step(Step.STATUES)
	return true


# --- Statuen + Konfrontationen ---------------------------------------------------------
## Signal der Statue: Spirit befreien und die Konfrontation dieser Stufe starten.
func activate_statue(statue: SpiritStatue, g: GuardianController) -> void:
	if step != Step.STATUES or statue.freed or not wave.is_empty():
		return
	statue.set_freed()
	g.spirit_roster.add_spirit(statue.spirit())
	spirit_freed.emit(statue.spirit())
	_spawn_wave(WAVES[freed_count], statue.global_position)
	freed_count += 1
	_set_step(Step.STATUES)


func _spawn_wave(entries: Array, center: Vector3) -> void:
	var box := Node3D.new()
	box.name = "Wave%d" % freed_count
	add_child(box)
	var total: int = entries.reduce(func(n: int, e: Dictionary) -> int: return n + e.count, 0)
	for e: Dictionary in entries:
		for k in e.count:
			var c := Creature.create(catalog.get_creature(e.id))
			var ring := Vector3.FORWARD.rotated(Vector3.UP, TAU * wave.size() / total) * WAVE_RADIUS
			var lift := Creature.FLY_HEIGHT if c.is_flying() else 0.5
			c.position = box.to_local(center + ring + Vector3.UP * lift)
			box.add_child(c)
			c.died.connect(_on_add_died)
			wave.append(c)
			c.engage()


func _on_add_died(c: Creature, _killer: Node) -> void:
	wave.erase(c)
	if wave.is_empty() and freed_count == WAVES.size():
		_complete_statues(c.global_position)
	else:
		_set_step(step)  # Ziel-Text aktualisieren


## Erstes Dreier-Set komplett: Lichtimpuls, der Chronist findet den Weg in die Basis.
func _complete_statues(at: Vector3) -> void:
	_pulse(at)
	var quests := get_tree().get_first_node_in_group("quest_log") as QuestLog
	if quests != null:
		quests.raise_level(CHRONICLER, 1)
	_exit_portal.visible = true
	light_pulse.emit()
	_set_step(Step.DONE)


func _pulse(at: Vector3) -> void:
	var beam := _glow_mesh(CylinderMesh.new(), LIGHT_COLOR)
	(beam.mesh as CylinderMesh).height = PULSE_HEIGHT
	beam.name = "LightPulse"
	add_child(beam)
	beam.global_position = Vector3(at.x, global_position.y + PULSE_HEIGHT * 0.5, at.z)
	var tw := beam.create_tween()
	tw.tween_property(beam, "scale", Vector3(6, 1, 6), PULSE_TIME).from(Vector3(0.2, 1, 0.2))
	tw.tween_callback(beam.queue_free)


# --- Ausgang ------------------------------------------------------------------------------
func _build_exit() -> void:
	var exit := $Exit as Node3D
	_exit_portal = _glow_mesh(SphereMesh.new(), LIGHT_COLOR)
	_exit_portal.position = Vector3.UP * PORTAL_HEIGHT
	_exit_portal.visible = false
	exit.add_child(_exit_portal)
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 1
	area.position = Vector3.UP * PORTAL_HEIGHT
	area.add_child(_sphere_shape(PORTAL_RADIUS * 2.0))
	area.body_entered.connect(_on_exit_entered)
	exit.add_child(area)


func _on_exit_entered(body: Node3D) -> void:
	if step == Step.DONE and body == guardian:
		finish()


## Zurueck an den Startpunkt der Welt; das Prolog-Areal wird entladen.
func finish() -> void:
	_place(guardian, _return_point)
	guardian.set_spawn_point(_return_point)
	finished.emit(guardian)
	queue_free()


# --- Hilfen ---------------------------------------------------------------------------------
## Leuchtendes Pickup; on_take(guardian) -> true = aufgenommen (Pickup verschwindet).
func _make_pickup(pickup_name: String, pos: Vector3, on_take: Callable) -> Area3D:
	var p := Area3D.new()
	p.name = pickup_name
	p.collision_layer = 0
	p.collision_mask = 1
	p.add_child(_sphere_shape(PICKUP_RADIUS))
	var mesh := _glow_mesh(BoxMesh.new(), LIGHT_COLOR)
	(mesh.mesh as BoxMesh).size = Vector3.ONE * PICKUP_SIZE
	p.add_child(mesh)
	p.body_entered.connect(func(body: Node3D) -> void:
		if body is GuardianController and on_take.call(body):
			p.queue_free())
	add_child(p)
	p.global_position = pos
	return p


func _glow_mesh(mesh: PrimitiveMesh, color: Color) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 4.0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	return mi


static func _sphere_shape(radius: float) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.shape = SphereShape3D.new()
	(cs.shape as SphereShape3D).radius = radius
	return cs


static func _box(pos: Vector3, box_size: Vector3) -> Dictionary:
	return {"xf": Transform3D(Basis(), pos), "size": box_size, "color": Color.WHITE}


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _place(g: GuardianController, pos: Vector3) -> void:
	for h in g.hooks:
		h.release()
	g.velocity = Vector3.ZERO
	g.global_position = pos
	g.reset_physics_interpolation()
