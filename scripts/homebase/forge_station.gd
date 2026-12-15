class_name ForgeStation
extends InteractionStation
## Schmied: Upgrades in drei Kategorien (Grappling Hook, Waffe, Ruestung/Set-Effekte).
## Kosten als Material-Dictionary. Tab "Fertigung": neue Ausruestung aus Erz + Monster-Teilen
## (Core Loop: Rang-2-Waffe gegen Alpha-Praedatoren).

const TABS := {"hook": "Grappling Hook", "weapon": "Waffe", "armor": "Ruestung / Set"}


func fill(w: StationWindow) -> void:
	var p := progress()
	for cat: String in TABS:
		var tab := w.add_tab(TABS[cat])
		for id: String in GuardianProgress.UPGRADES:
			var u: Dictionary = GuardianProgress.UPGRADES[id]
			if u.category != cat:
				continue
			w.add_row(tab, "%s   Stufe %d   (%d Gold)" % [u.name, p.upgrade_levels.get(id, 0), u.cost.gold],
					[["Schmieden", _forge.bind(id), p.can_afford(u.cost)]])
	var craft := w.add_tab("Fertigung")
	for id: String in GuardianProgress.RECIPES:
		var cost: Dictionary = GuardianProgress.RECIPES[id].cost
		w.add_row(craft, "%s   (%s)" % [p.item_name(id), cost_text(p, cost)],
				[["Fertigen", _craft.bind(id), p.can_afford(cost)]])
	w.add_row(craft, "Material: " + cost_text(p, p.materials))
	var g := guardian
	w.set_info("Gold %d  ·  Reichweite %.1f m  ·  Winde %.1f m/s  ·  Armor-Break x%.2f  ·  HP %d" % [
			p.gold(), g.grapple_range, g.reel_speed, g.knife.armor_break_multiplier,
			g.health.max_hp if g.health else 0])


func _forge(id: String) -> void:
	progress().buy_upgrade(id)
	window.refresh()


## "6 Daemmererz, 4 Grabkrallen" – Kosten bzw. Bestand lesbar.
static func cost_text(p: GuardianProgress, cost: Dictionary) -> String:
	var parts: PackedStringArray = []
	for m: String in cost:
		parts.append("%d %s" % [cost[m], p.material_name(m)])
	return ", ".join(parts)


func _craft(id: String) -> void:
	progress().craft(id)
	window.refresh()
