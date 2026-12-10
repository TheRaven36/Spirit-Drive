class_name Garden
extends Node
## Beete der Basis (Welt-Zustand, Gruppe "garden", ein Knoten in world.tscn -> ueberlebt das
## Entladen des HQ; die GardenStation im Camp zeigt ihn nur an).
##
## Takt: Eine Pflanze ist nach QUESTS_TO_RIPEN abgeschlossenen Auftraegen reif (Haupt oder Neben).
## Freie Jagd: Ist der Guardian ohne aktiven Auftrag ausserhalb einer SafeZone, zaehlt die Zeit im
##   Tag-/Nacht-Zyklus: outdoor_days_per_quest Tage draussen = ein Auftrag.
## Dung: entweder Ertrag (+FERTILIZER_YIELD) oder Tempo (+FERTILIZER_GROWTH), einmal pro Pflanzung.

signal changed

enum Stage { EMPTY, SEEDED, SPROUT, GROWING, RIPE }

## Saat -> Ernte als Verbrauchsgut (Alternative zum Haendler).
const CROPS := {
	"heilkraut": {"name": "Heilkraut", "good": "heal_potion", "yield": 2},
	"glutbeere": {"name": "Glutbeere", "good": "elemental_gel", "yield": 2},
}
const QUESTS_TO_RIPEN := 2.0
const MAX_PLOTS := 2
const FERTILIZER := "dung"
const FERTILIZER_YIELD := 2
const FERTILIZER_GROWTH := 1.0
## Was der Gaertner je Stadium sagt (in-world statt Zaehler).
const LINES := {
	Stage.EMPTY: ["Das Beet ist frei. Was soll rein?"],
	Stage.SEEDED: ["Gerade erst eingesetzt, das braucht noch ein wenig.",
		"Frisch in der Erde. Geh ruhig los, das hier laeuft nicht weg."],
	Stage.SPROUT: ["Die ersten Triebe sind durch. Noch etwas Geduld.",
		"Es keimt. Ein, zwei Ausfluege noch."],
	Stage.GROWING: ["Wir sind schon gut dabei, bald koennen wir ernten.",
		"Sieht kraeftig aus. Nicht mehr lange."],
	Stage.RIPE: ["Schau dir das an – reif! Lass uns ernten.",
		"Erntezeit. Besser wird es nicht."],
}

## Tage (Tag-/Nacht-Zyklus) draussen ohne Auftrag, die einem abgeschlossenen Auftrag entsprechen.
@export var outdoor_days_per_quest := 0.5
@export var quest_log_path: NodePath
@export var cycle_path: NodePath
@export var world_map_path: NodePath
@export var guardian_path: NodePath

## Je Beet: {crop, growth (in Auftraegen), bonus, fertilized}.
var plots: Array[Dictionary] = []

@onready var _quests := get_node_or_null(quest_log_path) as QuestLog
@onready var _cycle := get_node_or_null(cycle_path) as DayNightCycle
@onready var _world_map := get_node_or_null(world_map_path) as WorldMapManager
@onready var _guardian := get_node_or_null(guardian_path) as Node3D


func _init() -> void:
	for i in MAX_PLOTS:
		plots.append(_empty_plot())


func _ready() -> void:
	if _quests != null:
		_quests.quest_completed.connect(func(_id: String) -> void: add_growth(1.0))
	if _cycle != null:
		_cycle.ticked.connect(_on_ticked)


func _empty_plot() -> Dictionary:
	return {"crop": "", "growth": 0.0, "bonus": 0, "fertilized": false}


## Nutzbare Beete = Garten-Ausbau (QuestLog "garden"); ohne QuestLog alle.
func plot_count() -> int:
	return MAX_PLOTS if _quests == null else mini(_quests.level("garden"), MAX_PLOTS)


func stage(i: int) -> Stage:
	var p := plots[i]
	if p.crop == "":
		return Stage.EMPTY
	if p.growth >= QUESTS_TO_RIPEN:
		return Stage.RIPE
	if p.growth >= QUESTS_TO_RIPEN * 0.5:
		return Stage.GROWING
	return Stage.SPROUT if p.growth > 0.0 else Stage.SEEDED


func gardener_line(i: int) -> String:
	var lines: Array = LINES[stage(i)]
	return lines[i % lines.size()]


func plant(i: int, crop: String) -> bool:
	if i >= plot_count() or stage(i) != Stage.EMPTY or not CROPS.has(crop):
		return false
	plots[i].crop = crop
	changed.emit()
	return true


## Ein Dung aus Rucksack/Truhe: speed = true beschleunigt, sonst mehr Ertrag.
func fertilize(i: int, speed: bool, progress: GuardianProgress) -> bool:
	var p := plots[i]
	if stage(i) in [Stage.EMPTY, Stage.RIPE] or p.fertilized or not progress.spend({FERTILIZER: 1}):
		return false
	p.fertilized = true
	if speed:
		p.growth = minf(p.growth + FERTILIZER_GROWTH, QUESTS_TO_RIPEN)
	else:
		p.bonus += FERTILIZER_YIELD
	changed.emit()
	return true


## Reife Pflanze ernten -> Verbrauchsgueter; Beet wird frei.
func harvest(i: int, progress: GuardianProgress) -> int:
	if stage(i) != Stage.RIPE:
		return 0
	var crop: Dictionary = CROPS[plots[i].crop]
	var amount: int = crop.yield + plots[i].bonus
	progress.consumables[crop.good] = progress.consumables.get(crop.good, 0) + amount
	progress.changed.emit()
	plots[i] = _empty_plot()
	changed.emit()
	return amount


## Wachstum in "Auftraegen" fuer alle bepflanzten Beete.
func add_growth(quests_done: float) -> void:
	for p in plots:
		if p.crop != "":
			p.growth = minf(p.growth + quests_done, QUESTS_TO_RIPEN)
	changed.emit()


## Freie Jagd: Zeit draussen ohne aktiven Auftrag zaehlt anteilig.
func counts_outdoor_time() -> bool:
	if _guardian == null or _quests == null or _quests.has_active_quests():
		return false
	return _world_map == null or not _world_map.is_in_safe_zone(_guardian)


func _on_ticked(days: float) -> void:
	if counts_outdoor_time() and plots.any(func(p: Dictionary) -> bool: return p.crop != ""):
		add_growth(days / outdoor_days_per_quest)
