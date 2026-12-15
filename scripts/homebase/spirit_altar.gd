class_name SpiritAltar
extends InteractionStation
## Spirit-Altar: 3er-Roster frei aus allen 9 Spirits zusammenstellen (jede Kombination
## erlaubt, nur keine Duplikate). "Uebernehmen" setzt das Roster des Guardians.
## Tab "Wachstum": Level / Deckel (Guardian-Rang) je Roster-Spirit und Split-Fusion mit befreiten Splittern.

var selection: Array[SpiritData] = []


func _on_open() -> void:
	selection.assign(guardian.spirit_roster.spirits)


func fill(w: StationWindow) -> void:
	var tab := w.add_tab("Spirits")
	for s in SpiritLibrary.load_all():
		var picked := selection.has(s)
		var can_pick := picked or selection.size() < SpiritRosterComponent.ROSTER_SIZE
		w.add_row(tab, "%s   %s" % [s.spirit_name, s.pillar_name()],
				[["Abwaehlen" if picked else "Waehlen", toggle_spirit.bind(s), can_pick]], s.theme_color)
	var names := selection.map(func(s: SpiritData) -> String: return s.spirit_name)
	w.add_row(tab, "Roster: " + " / ".join(PackedStringArray(names)),
			[["Uebernehmen", apply_selection, SpiritRosterComponent.is_valid_roster(selection)]])
	_fill_growth(w)
	w.set_info("Waehle 3 verschiedene Spirits – jede Saeulen-Kombination ist erlaubt.")


func _fill_growth(w: StationWindow) -> void:
	var p := progress()
	var tab := w.add_tab("Wachstum")
	w.add_row(tab, "Guardian-Rang %d  ·  Spirit-Level max. %d" % [p.guardian_rank, p.spirit_level_cap()])
	for s in guardian.spirit_roster.spirits:
		var e := s.element
		var stage: String = SpiritData.EvolutionStage.keys()[p.spirit_stage(e)]
		var text := "%s  Lv %d  (%d/%d XP)  %s" % [s.spirit_name, p.spirit_level(e), p.spirit_xp(e),
				p.xp_to_next(p.spirit_level(e)), stage]
		if p.spirit_shards.has(e):
			text += "  · Splitter befreit"
		w.add_row(tab, text, [["Fusion", fuse.bind(e), p.can_fuse(e)]], s.theme_color)


## Split-Fusion am Altar.
func fuse(element: int) -> bool:
	var ok := progress().fuse_spirit(element)
	window.refresh()
	return ok


func toggle_spirit(s: SpiritData) -> void:
	if selection.has(s):
		selection.erase(s)
	elif selection.size() < SpiritRosterComponent.ROSTER_SIZE:
		selection.append(s)
	window.refresh()


## Auswahl ins Roster des Guardians uebernehmen. false = keine 3 verschiedenen Spirits.
func apply_selection() -> bool:
	var ok := guardian.spirit_roster.set_roster(selection.duplicate())
	window.refresh()
	return ok
