class_name QuestLog
extends Node
## Quests EINES Guardians (Komponente neben GuardianProgress): annehmen, Fortschritt, abgeben.
## Fortschritt kommt ueber register(tag, menge) – Kreaturen melden ihre CreatureData.id,
## Erz-Adern ihre Material-id. Die Belohnung geht an GuardianProgress (Gold, Rang-Aufstieg).
## Das Quest-Board (QuestBoard) zeigt nur diese Daten an.

signal changed

## id -> {title, text, tag, count, reward {gold, rank}}
const QUESTS := {
	"q_grabkrallen": {"title": "Grabkrallen-Plage", "text": "Erlege 4 Grabkrallen im Vorhof der Kathedrale.",
			"tag": "grabkralle", "count": 4, "reward": {"gold": 150}},
	"q_erz": {"title": "Erz fuer die Esse", "text": "Schuerfe 6 Daemmererz am Pilgerpfad oder im Geroell.",
			"tag": "daemmererz", "count": 6, "reward": {"gold": 100}},
	"q_stecher": {"title": "Stiche im Nebel", "text": "Erlege 3 Sumpfstecher unten am Wasser.",
			"tag": "sumpfstecher", "count": 3, "reward": {"gold": 120}},
	"q_alpha": {"title": "ALPHA: Der Moorschlund", "text": "Jage den Alpha im Sumpf. Nur mit geschmiedeter Waffe!",
			"tag": "moorschlund", "count": 1, "reward": {"gold": 400, "rank": 1}},
}

## Angenommene Quests: id -> erreichter Zaehler.
var active := {}
var done := {}

@onready var _progress: GuardianProgress = get_node_or_null("../Progress") as GuardianProgress


func is_active(id: String) -> bool:
	return active.has(id)


func accept(id: String) -> bool:
	if active.has(id) or done.has(id) or not QUESTS.has(id):
		return false
	active[id] = 0
	changed.emit()
	return true


func register(tag: String, amount: int) -> void:
	for id: String in active:
		if QUESTS[id].tag == tag:
			active[id] = mini(active[id] + amount, QUESTS[id].count)
	changed.emit()


func count_of(id: String) -> int:
	return active.get(id, QUESTS[id].count if done.has(id) else 0)


## Abgabebereit (Ziel erreicht, noch nicht abgegeben) -> Gold-Schrift am Board.
func is_ready(id: String) -> bool:
	return active.has(id) and active[id] >= QUESTS[id].count


func turn_in(id: String) -> bool:
	if not is_ready(id):
		return false
	active.erase(id)
	done[id] = true
	var reward: Dictionary = QUESTS[id].reward
	if _progress:
		_progress.add_material("gold", reward.get("gold", 0))
		for i in reward.get("rank", 0):
			_progress.rank_up()
	changed.emit()
	return true
