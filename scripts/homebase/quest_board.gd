class_name QuestBoard
extends InteractionStation
## Auftragstafel der Basis: Haupt- und Nebenauftraege (inkl. Haendler-/Gaertner-Auftraege) annehmen
## und abgeben. Lieferungen zaehlen Rucksack + Truhe. Daten: QuestLog (Welt-Zustand).

const TABS := {QuestLog.Kind.MAIN: "Hauptauftraege", QuestLog.Kind.SIDE: "Nebenauftraege"}
const DONE_COLOR := Color(1, 1, 1, 0.45)


func fill(w: StationWindow) -> void:
	var q := quests()
	if q == null:
		w.set_info("Kein Auftragsbuch in dieser Welt.")
		return
	for kind: QuestLog.Kind in TABS:
		var tab := w.add_tab(TABS[kind])
		for id in q.quests_of(kind):
			_add_quest_row(w, tab, q, id)
	w.set_info("Gold %d  ·  Material zaehlt aus Rucksack und Truhe" % progress().gold())


func _add_quest_row(w: StationWindow, tab: VBoxContainer, q: QuestLog, id: String) -> void:
	var d: Dictionary = QuestLog.QUESTS[id]
	var head: String = d.name if d.giver == "" else "%s  [%s]" % [d.name, d.giver]
	match q.state(id):
		QuestLog.State.AVAILABLE:
			w.add_row(tab, "%s – %s" % [head, d.text], [["Annehmen", _accept.bind(id), true]])
		QuestLog.State.ACTIVE:
			var need: String = progress().cost_text(d.deliver) if d.has("deliver") else d.text
			w.add_row(tab, "%s – %s" % [head, need],
					[["Abgeben", _turn_in.bind(id), q.can_turn_in(id, progress())]] if d.has("deliver") else [])
		QuestLog.State.DONE:
			w.add_row(tab, "Erledigt: " + d.name, [], DONE_COLOR)


func _accept(id: String) -> void:
	quests().accept(id)
	window.refresh()


func _turn_in(id: String) -> void:
	quests().turn_in(id, progress())
	window.refresh()
