class_name StatusEffects
extends Node3D
## Elementar-Zustaende am Ziel (Komponente, haengt als Kind "StatusEffects" am Gegner).
##
## Statt dauerhafter Boden-Flaechen legen Treffer/Splash zeitlich begrenzte Zustaende auf das Ziel.
## Trifft ein neuer Zustand auf einen passenden vorhandenen, loest das eine Combo aus
## (Bonus-Faktor auf den ausloesenden Treffer, beide Zustaende werden verbraucht).
##
## Lesbarkeit ohne UI: pro aktivem Zustand ein kleiner CPUParticles3D-Emitter um das Ziel
## (Tropfen, Glut, Flocken, Funken, Schwaden) plus leichte Einfaerbung der Ziel-Materialien.
## Wenige Partikel, Emitter nur solange der Zustand lebt -> performance-schonend.
##
## Lazy: StatusEffects.of(ziel) legt die Komponente beim ersten Treffer an – Gegner brauchen
## keine Szenen-Aenderung (Coop-ready, keine Singletons).

signal status_applied(status: Status)
signal status_expired(status: Status)
signal combo_triggered(combo_name: String, mult: float)

enum Status { NONE, WET, BURNING, FROST, CHARGED, WEAKENED }

const NODE_NAME := "StatusEffects"
const NAMES := ["", "Durchnaesst", "Brennend", "Unterkuehlt", "Geladen", "Geschwaecht"]
const DURATION := 6.0
## Brennend: Schaden pro Sekunde am Ziel.
const BURN_DPS := 8.0
## Geschwaecht: eingehender Schaden x diesen Faktor.
const WEAKENED_TAKEN := 1.25

## Combos: [Zustand A, Zustand B, Name, Bonus-Faktor] – Reihenfolge egal (A liegt, B kommt oder umgekehrt).
const COMBOS := [
	[Status.WET, Status.CHARGED, "Kurzschluss", 2.0],
	[Status.BURNING, Status.FROST, "Thermoschock", 1.8],
	[Status.BURNING, Status.CHARGED, "Ueberladung", 1.6],
	[Status.WET, Status.FROST, "Schockfrost", 1.5],
	[Status.BURNING, Status.WET, "Verdampfen", 1.3],
]

## Visuals je Zustand: [Partikel-Farbe, Albedo-Tint, Tint-Staerke, Schwerkraft-Y, Lebensdauer]
const LOOK := {
	Status.WET: [Color(0.35, 0.6, 1.0), Color(0.15, 0.25, 0.55), 0.45, -9.0, 0.6],
	Status.BURNING: [Color(1.0, 0.45, 0.1), Color(0.6, 0.15, 0.05), 0.3, 3.0, 0.9],
	Status.FROST: [Color(0.85, 0.95, 1.0), Color(0.75, 0.9, 1.0), 0.45, -1.0, 1.4],
	Status.CHARGED: [Color(1.0, 0.95, 0.3), Color(1.0, 1.0, 0.6), 0.0, 0.0, 0.2],
	Status.WEAKENED: [Color(0.55, 0.2, 0.75), Color(0.1, 0.05, 0.15), 0.35, 1.5, 1.2],
}
const PARTICLES := 16
const BURN_TICK := 0.5

## Status -> Restzeit (s)
var active := {}

var _emitters := {}
var _materials: Array[StandardMaterial3D] = []
var _base_albedo: Array[Color] = []
var _burn_t := 0.0


## Komponente eines Ziels holen (und beim ersten Mal anlegen). null fuer Nicht-3D-Ziele.
static func of(target: Node, create := true) -> StatusEffects:
	if target == null:
		return null
	var fx := target.get_node_or_null(NODE_NAME) as StatusEffects
	if fx == null and create and target is Node3D:
		fx = StatusEffects.new()
		fx.name = NODE_NAME
		target.add_child(fx)
	return fx


## Faktor auf eingehenden Schaden (Geschwaecht), fuer Ziele ohne Komponente 1.0.
static func damage_taken_mult(target: Node) -> float:
	var fx := of(target, false)
	return WEAKENED_TAKEN if fx and fx.has(Status.WEAKENED) else 1.0


static func combo_for(a: Status, b: Status) -> Array:
	for c: Array in COMBOS:
		if (c[0] == a and c[1] == b) or (c[0] == b and c[1] == a):
			return c
	return []


func _ready() -> void:
	_collect_materials()


func has(s: Status) -> bool:
	return active.has(s)


func names() -> PackedStringArray:
	var out := PackedStringArray()
	for s: int in active:
		out.append(NAMES[s])
	return out


## Zustand auflegen. Rueckgabe: Combo {name, mult} oder {} (dann liegt der Zustand neu/aufgefrischt).
func apply(s: Status, duration := DURATION) -> Dictionary:
	if s == Status.NONE:
		return {}
	for other: int in active.keys():
		var c := combo_for(other, s)
		if c.is_empty():
			continue
		_remove(other)
		combo_triggered.emit(c[2], c[3])
		_burst(c[2])
		return {"name": c[2], "mult": c[3]}
	var fresh := not active.has(s)
	active[s] = maxf(active.get(s, 0.0), duration)
	if fresh:
		_spawn_emitter(s)
		_update_tint()
		status_applied.emit(s)
	return {}


func clear() -> void:
	for s: int in active.keys():
		_remove(s)


func _physics_process(delta: float) -> void:
	if active.is_empty():
		return
	_tick_burn(delta)
	for s: int in active.keys():
		active[s] -= delta
		if active[s] <= 0.0:
			_remove(s)


## Brennend: alle BURN_TICK s ein kleiner Schadens-Tick am Ziel.
func _tick_burn(delta: float) -> void:
	if not active.has(Status.BURNING):
		_burn_t = 0.0
		return
	_burn_t += delta
	if _burn_t < BURN_TICK:
		return
	_burn_t -= BURN_TICK
	var owner_node := get_parent()
	if owner_node and owner_node.has_method("take_hit"):
		owner_node.take_hit(BURN_DPS * BURN_TICK, Vector3.ZERO, null)


func _remove(s: Status) -> void:
	if not active.has(s):
		return
	active.erase(s)
	if _emitters.has(s):
		(_emitters[s] as Node).queue_free()
		_emitters.erase(s)
	_update_tint()
	status_expired.emit(s)


# --- Visuals --------------------------------------------------------------
## Eigene StandardMaterial3D-Overrides des Ziels (direkte Mesh-Kinder) merken – fuer den Tint.
func _collect_materials() -> void:
	for c in get_parent().get_children():
		var mi := c as MeshInstance3D
		var m := mi.material_override as StandardMaterial3D if mi else null
		if m and not _materials.has(m):
			_materials.append(m)
			_base_albedo.append(m.albedo_color)


## Nass = dunkler/gesaettigter, Frost = heller/blaeulich usw. – Tints mischen sich.
func _update_tint() -> void:
	for i in _materials.size():
		var col := _base_albedo[i]
		for s: int in active:
			col = col.lerp(LOOK[s][1], LOOK[s][2])
		_materials[i].albedo_color = col


## Ausdehnung des Ziels (lokale AABB der direkten Mesh-Kinder) fuer die Emitter-Box.
func _owner_bounds() -> AABB:
	var box := AABB()
	var first := true
	for c in get_parent().get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var b := mi.transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box if not first else AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)


func _make_emitter(col: Color, gravity_y: float, lifetime: float, one_shot: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var box := _owner_bounds()
	p.position = box.get_center()
	p.amount = PARTICLES
	p.lifetime = lifetime
	p.one_shot = one_shot
	p.explosiveness = 1.0 if one_shot else 0.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box.size * 0.5
	p.gravity = Vector3(0, gravity_y, 0)
	p.initial_velocity_max = 2.0 if one_shot else 0.6
	p.spread = 180.0
	p.scale_amount_min = 0.08
	p.scale_amount_max = 0.18
	p.color = col
	var quad := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	quad.material = mat
	p.mesh = quad
	p.emitting = true
	return p


func _spawn_emitter(s: Status) -> void:
	var look: Array = LOOK[s]
	var p := _make_emitter(look[0], look[3], look[4], false)
	p.name = "FX_" + NAMES[s]
	add_child(p)
	_emitters[s] = p


## Combo: einmaliger heller Funken-Stoss, raeumt sich selbst auf.
func _burst(combo_name: String) -> void:
	var p := _make_emitter(Color(1, 1, 1), 0.0, 0.4, true)
	p.name = "Combo_" + combo_name
	add_child(p)
	p.finished.connect(p.queue_free)
