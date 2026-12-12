class_name BlacksmithStation
extends InteractionStation
## Schmiede der Basis: Ruine (0) -> Stufe 1 "Wiederaufgebaut" -> Stufe 2 "Ausgebaut".
## Sichtbarer Wandel: Truemmer weichen Amboss, gluehender Esse und warmem Schmiedelicht.
## Ab Stufe 1 schmiedet sie Messer, Haken und Ruestung auf Stufe 1 (GuardianProgress.upgrade_gear);
## Stufe 2 gibt +20 % auf alle Gear-Werte (GuardianProgress.gear_bonus).

signal notice(text: String)

const REBUILD_COST := {"erz_splitter": 6, "altes_holz": 4}
const EXPAND_COST := {"erz_splitter": 10, "altes_holz": 6, "glut_essenz": 3}
const EXPANDED_BONUS := 1.2
const GEAR_NAMES := {"knife": "Jagdmesser", "grapple": "Grappling Hook", "armor": "Ruestung"}
const STONE := Color("#3a3f48")
const IRON := Color("#23262c")
const FIRE := Color("#f97316")
const FORGE_LIGHT := 3.0

var level := 0

var _ruin: Node3D
var _built: Node3D
var _expanded: Node3D
var _light: OmniLight3D
var _t := 0.0


func _ready() -> void:
	super._ready()
	_ruin = _group("Ruin")
	_built = _group("Built")
	_expanded = _group("Expanded")
	_build_ruin()
	_build_forge()
	set_level(0)


func _group(n: String) -> Node3D:
	var g := Node3D.new()
	g.name = n
	add_child(g)
	return g


## Eingestuerzte Esse, umgekippter Amboss, Truemmer.
func _build_ruin() -> void:
	var stone := _mat(STONE, 0.0)
	_box(_ruin, Vector3(2.2, 0.9, 1.6), Vector3(0, 0.45, -1.2), Vector3(0, 0.2, 0.15), stone)
	_box(_ruin, Vector3(0.9, 2.2, 0.9), Vector3(1.6, 0.4, -1.8), Vector3(1.2, 0, 0.3), stone)
	_box(_ruin, Vector3(0.7, 0.4, 0.4), Vector3(-1.2, 0.2, 0.4), Vector3(0, 0.6, 1.5), _mat(IRON, 0.0))
	for i in 5:
		_box(_ruin, Vector3(0.5, 0.3, 0.4), Vector3(-1.5 + i * 0.8, 0.15, 1.2 - (i % 2) * 0.6), Vector3(0, i, 0), stone)


## Amboss, Esse mit Glut, Kamin; Stufe 2: zweite Esse + Waffenstaender.
func _build_forge() -> void:
	var stone := _mat(STONE, 0.0)
	var iron := _mat(IRON, 0.0)
	var glow := _mat(Color("#facc15"), 4.0)
	_box(_built, Vector3(2.4, 1.1, 1.6), Vector3(0, 0.55, -1.4), Vector3.ZERO, stone)
	_box(_built, Vector3(1.6, 0.25, 1.0), Vector3(0, 1.15, -1.4), Vector3.ZERO, glow)
	_box(_built, Vector3(1.0, 4.0, 1.0), Vector3(0, 3.1, -1.9), Vector3.ZERO, stone)
	_box(_built, Vector3(0.5, 0.7, 0.4), Vector3(0, 0.35, 0.6), Vector3.ZERO, iron)
	_box(_built, Vector3(1.0, 0.3, 0.45), Vector3(0, 0.85, 0.6), Vector3.ZERO, iron)
	_light = OmniLight3D.new()
	_light.light_color = FIRE
	_light.omni_range = 9.0
	_light.light_energy = FORGE_LIGHT
	_light.position = Vector3(0, 2.0, -0.6)
	_built.add_child(_light)
	_box(_expanded, Vector3(1.6, 0.9, 1.2), Vector3(2.2, 0.45, -1.2), Vector3.ZERO, stone)
	_box(_expanded, Vector3(1.0, 0.2, 0.7), Vector3(2.2, 0.95, -1.2), Vector3.ZERO, glow)
	for i in 3:
		_box(_expanded, Vector3(0.08, 1.4, 0.08), Vector3(-2.0, 0.7, -0.8 + i * 0.4), Vector3(0, 0, 0.1), _mat(Color("#cbd5e1"), 0.6))


func _mat(c: Color, glow: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 0.85
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = c if c != Color("#facc15") else FIRE
		mat.emission_energy_multiplier = glow
	return mat


func _box(parent: Node3D, size: Vector3, pos: Vector3, rot: Vector3, mat: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	box.material = mat
	var m := MeshInstance3D.new()
	m.mesh = box
	m.position = pos
	m.rotation = rot
	parent.add_child(m)


## Zustand setzen (Bau oder Spielstand): Ruine / Schmiede / Ausbau sichtbar, Hinweis-Text.
func set_level(lv: int) -> void:
	level = lv
	_ruin.visible = level == 0
	_built.visible = level >= 1
	_expanded.visible = level >= 2
	title = ["Schmiede (Ruine)", "Schmiede", "Schmiede (ausgebaut)"][clampi(level, 0, 2)]
	_prompt.text = "[F] Schmiede wiederaufbauen\n%s" % GuardianProgress.cost_text(REBUILD_COST) \
			if level == 0 else "[F] Schmieden"


## Faktor auf alle Gear-Werte fuer die aktuelle Stufe.
func gear_bonus() -> float:
	return EXPANDED_BONUS if level >= 2 else 1.0


func fill(w: StationWindow) -> void:
	var p := progress()
	if level == 0:
		var tab := w.add_tab("Wiederaufbau")
		w.add_row(tab, "Schmiede wiederaufbauen  (%s)" % GuardianProgress.cost_text(REBUILD_COST),
				[["Aufbauen", _rebuild, p.can_afford(REBUILD_COST)]])
	else:
		_fill_gear(w, p)
		var tab := w.add_tab("Schmiede")
		if level == 1:
			w.add_row(tab, "Ausbau Stufe 2: +20 %% auf alle Gear-Werte  (%s)" % GuardianProgress.cost_text(EXPAND_COST),
					[["Ausbauen", _expand, p.can_afford(EXPAND_COST)]])
		else:
			w.add_row(tab, "Ausgebaut (Stufe 2): +20 % auf alle Gear-Werte", [], Color(1, 0.8, 0.4))
	w.set_info(CampfireStation._stock_text(p) + "\n" + _stats_text())


func _fill_gear(w: StationWindow, p: GuardianProgress) -> void:
	var tab := w.add_tab("Ausruestung")
	for slot: String in GuardianProgress.GEAR_SLOTS:
		var cost := p.gear_cost(slot)
		var lv: int = p.gear_levels[slot]
		if cost.is_empty():
			w.add_row(tab, "%s  Lv. %d  (max)" % [GEAR_NAMES[slot], lv], [], Color(1, 0.8, 0.4))
			continue
		w.add_row(tab, "%s  Lv. %d -> %d:  %s\n      %s" % [GEAR_NAMES[slot], lv, lv + 1, _upgrade_text(slot),
				GuardianProgress.cost_text(cost)], [["Schmieden", _forge.bind(slot), p.can_afford(cost)]])


static func _upgrade_text(slot: String) -> String:
	var a: Dictionary = GuardianProgress.GEAR_STATS[slot][0]
	var b: Dictionary = GuardianProgress.GEAR_STATS[slot][1]
	match slot:
		"knife":
			return "Schaden %d -> %d, groesserer Slash-Bogen, gluehende Gravur" % [a.damage, b.damage]
		"grapple":
			return "Reichweite %d -> %d m, Einzug +25 %%, Cooldown -20 %%" % [a.range, b.range]
		_:
			return "Max-HP %d -> %d, %d %% Schadensreduktion" % [a.max_hp, b.max_hp, b.reduction * 100.0]


func _stats_text() -> String:
	var g := guardian
	return "Messer %d Schaden  ·  Haken %.0f m / %.2f s  ·  HP %d  ·  Reduktion %d %%" % [
			g.knife.min_damage, g.grapple_range, g.hook_cooldown, g.health.max_hp,
			roundi(g.health.damage_reduction * 100.0)]


func _rebuild() -> void:
	if progress().pay(REBUILD_COST):
		set_level(1)
		notice.emit("Die Schmiede steht wieder  –  Ausruestung verbessern")
	window.refresh()


func _expand() -> void:
	if progress().pay(EXPAND_COST):
		set_level(2)
		progress().gear_bonus = gear_bonus()
		progress().apply_gear()
		notice.emit("Schmiede ausgebaut  –  +20 % auf alle Gear-Werte")
	window.refresh()


func _forge(slot: String) -> void:
	if progress().upgrade_gear(slot):
		notice.emit("%s auf Stufe %d geschmiedet" % [GEAR_NAMES[slot], progress().gear_levels[slot]])
	window.refresh()


func _process(delta: float) -> void:
	if level == 0:
		return
	_t += delta
	_light.light_energy = FORGE_LIGHT * (0.9 + 0.1 * sin(_t * 7.0))
