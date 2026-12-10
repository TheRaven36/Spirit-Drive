class_name ForgeStation
extends InteractionStation
## Schmied: Upgrades/Add-ons in drei Kategorien (Grappling Hook, Waffe, Ruestung/Set-Effekte),
## Herstellen von Waffen, Haken und Ruestungssets, direkter Blick in die Truhe.
## Ausbau (QuestLog "forge") schaltet Stufe fuer Stufe frei; Material zaehlt aus Rucksack + Truhe.

const TABS := {"hook": "Grappling Hook", "weapon": "Waffe", "armor": "Ruestung / Set"}


func fill(w: StationWindow) -> void:
	var p := progress()
	for cat: String in TABS:
		var tab := w.add_tab(TABS[cat])
		for id: String in GuardianProgress.UPGRADES:
			var u: Dictionary = GuardianProgress.UPGRADES[id]
			if u.category == cat:
				w.add_row(tab, "%s   Stufe %d/%d   (%d Gold)" % [u.name, p.upgrade_levels.get(id, 0),
						max_level(id), u.cost.gold], [["Schmieden", _forge.bind(id), can_forge(id)]])
	_fill_recipes(w, p)
	_fill_chest(w, p)
	var g := guardian
	w.set_info("Schmied-Stufe %d  ·  Gold %d  ·  Reichweite %.1f m  ·  Winde %.1f m/s  ·  Armor-Break x%.2f  ·  HP %d" % [
			tier(), p.gold(), g.grapple_range, g.reel_speed, g.knife.armor_break_multiplier,
			g.health.max_hp if g.health else 0])


## Hoechste Upgrade-Stufe beim aktuellen Schmied-Ausbau (stufenweise bessere Upgrades).
func max_level(id: String) -> int:
	return maxi(0, tier() - int(GuardianProgress.UPGRADES[id].tier) + 1)


func can_forge(id: String) -> bool:
	return progress().upgrade_levels.get(id, 0) < max_level(id) \
			and progress().can_afford(GuardianProgress.UPGRADES[id].cost)


func can_craft(id: String) -> bool:
	return tier() >= int(GuardianProgress.RECIPES[id].tier) and progress().can_afford(GuardianProgress.RECIPES[id].cost)


func _fill_recipes(w: StationWindow, p: GuardianProgress) -> void:
	var tab := w.add_tab("Herstellen")
	for id: String in GuardianProgress.RECIPES:
		var r: Dictionary = GuardianProgress.RECIPES[id]
		var need := "" if tier() >= r.tier else "   (ab Schmied-Stufe %d)" % r.tier
		w.add_row(tab, "%s   %s%s" % [p.item_name(id), p.cost_text(r.cost), need],
				[["Herstellen", _craft.bind(id), can_craft(id)]])


## Truhen-Zugriff: Inhalt von Rucksack und Truhe sehen und direkt anlegen.
func _fill_chest(w: StationWindow, p: GuardianProgress) -> void:
	var tab := w.add_tab("Truhe")
	for pair: Array in [["Rucksack", p.backpack], ["Truhe", p.stash]]:
		for id: String in pair[1]:
			var slot: String = GuardianProgress.ITEMS.get(id, {}).get("slot", "")
			w.add_row(tab, "%s   (%s)" % [p.item_name(id), pair[0]], [["Anlegen", _equip.bind(id), slot != ""]])


func _forge(id: String) -> void:
	if can_forge(id):
		progress().buy_upgrade(id)
	window.refresh()


func _craft(id: String) -> void:
	if can_craft(id):
		progress().craft(id)
	window.refresh()


func _equip(id: String) -> void:
	progress().equip(id)
	window.refresh()
