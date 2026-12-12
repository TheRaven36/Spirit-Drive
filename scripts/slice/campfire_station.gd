class_name CampfireStation
extends InteractionStation
## Basis-Kern / Lagerfeuer. Stufe 0: kalte Feuerstelle -> [F] Fenster "Entzuenden" (Materialkosten).
## Stufe 1: brennt – waermeres Licht in der Basis, Respawn-/Checkpoint-Punkt.
##          [F] = Ausruhen ohne Fenster: volle Heilung, Checkpoint, Gegner kehren zurueck.

signal notice(text: String)
signal rested

const BUILD_COST := {"altes_holz": 5, "erz_splitter": 3}
const FIRE := Color("#f97316")
const STONE := Color("#3a3f48")
const WOOD := Color("#4a3624")
const LIGHT_ENERGY := 3.5
const LIGHT_RANGE := 16.0
const RING_STONES := 9
## Respawn neben dem Feuer (nicht hinein).
const RESPAWN_OFFSET := Vector3(0, 1.2, 2.5)

var level := 0

var _fire_root: Node3D
var _light: OmniLight3D
var _t := 0.0


func _ready() -> void:
	super._ready()
	_build_pit()
	_build_fire()
	set_level(0)


func _build_pit() -> void:
	var stone := _mat(STONE, 0.0)
	for i in RING_STONES:
		var a := TAU * i / RING_STONES
		_mesh(BoxMesh.new(), Vector3(0.45, 0.3, 0.35), Vector3(cos(a), 0.15, sin(a)) * Vector3(1.1, 1, 1.1), Vector3(0, -a, 0), stone)
	var wood := _mat(WOOD, 0.0)
	for i in 3:
		_mesh(BoxMesh.new(), Vector3(1.3, 0.16, 0.16), Vector3(0, 0.15, 0), Vector3(0, i * PI / 3.0, 0.3), wood)


func _build_fire() -> void:
	_fire_root = Node3D.new()
	add_child(_fire_root)
	var flame := _mat(Color("#facc15"), 5.0)
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cone := PrismMesh.new()
	cone.size = Vector3(0.7, 1.2, 0.7)
	cone.material = flame
	var m := MeshInstance3D.new()
	m.mesh = cone
	m.position.y = 0.75
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fire_root.add_child(m)
	_light = OmniLight3D.new()
	_light.light_color = FIRE
	_light.omni_range = LIGHT_RANGE
	_light.light_energy = LIGHT_ENERGY
	_light.shadow_enabled = true
	_light.position.y = 1.4
	_fire_root.add_child(_light)


func _mat(c: Color, glow: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 0.9
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = FIRE
		mat.emission_energy_multiplier = glow
	return mat


func _mesh(mesh: PrimitiveMesh, size: Vector3, pos: Vector3, rot: Vector3, mat: Material) -> void:
	mesh.set("size", size)
	mesh.material = mat
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	m.rotation = rot
	add_child(m)


func is_lit() -> bool:
	return level >= 1


## Zustand setzen (Bau oder Spielstand): Feuer an/aus, Hinweis-Text.
func set_level(lv: int) -> void:
	level = lv
	_fire_root.visible = is_lit()
	_prompt.text = "[F] Ausruhen  (Heilen + Checkpoint)" if is_lit() \
			else "[F] Lagerfeuer entzuenden\n%s" % GuardianProgress.cost_text(BUILD_COST)


func respawn_point() -> Vector3:
	return global_position + RESPAWN_OFFSET


## [F]: brennt es, sofort ausruhen – sonst Bau-Fenster.
func open() -> void:
	if guardian == null:
		return
	if is_lit():
		rest()
	else:
		super.open()


func rest() -> void:
	guardian.health.reset()
	guardian.set_spawn_point(respawn_point())
	get_tree().call_group("shade_enemy", "respawn")
	notice.emit("Ausgeruht  –  volle Heilung, Checkpoint gesetzt")
	rested.emit()


func fill(w: StationWindow) -> void:
	var tab := w.add_tab("Lagerfeuer")
	var p := progress()
	w.add_row(tab, "Entzuenden: Licht, Heilung, Checkpoint  (%s)" % GuardianProgress.cost_text(BUILD_COST),
			[["Entzuenden", _build, p.can_afford(BUILD_COST)]])
	w.set_info(_stock_text(p))


func _build() -> void:
	if not progress().pay(BUILD_COST):
		return
	set_level(1)
	close()
	rest()
	notice.emit("Das Lagerfeuer brennt wieder  –  Checkpoint gesetzt")


static func _stock_text(p: GuardianProgress) -> String:
	var parts: PackedStringArray = []
	for id: String in GuardianProgress.BASE_MATERIALS:
		parts.append("%s %d" % [p.material_name(id), p.materials.get(id, 0)])
	return "Vorrat:  " + "  ·  ".join(parts)


func _process(delta: float) -> void:
	if not is_lit():
		return
	_t += delta
	# Flackern: zwei ueberlagerte Sinus statt Rauschen.
	_light.light_energy = LIGHT_ENERGY * (0.85 + 0.1 * sin(_t * 11.0) + 0.05 * sin(_t * 23.0))
