class_name GuardianProgress
extends Node
## Besitz und Fortschritt EINES Guardians (Komponente, Coop-ready): Materialien (Gold, spaeter
## Monster-Materialien), Rucksack, Lagertruhe, Ausruestung, Verbrauchsgueter, Schmiede-Upgrades.
## Die Homebase-Stationen lesen/aendern nur diese Daten; Upgrades wirken sofort auf den Guardian.

signal changed

## Gegenstaende: id -> {name, slot, power}. slot "" = Beute/Material ohne Ausruestungs-Platz.
## power (optional, Standard 1.0): Staerke eines Werkzeugs – Klinge -> Messer-Grundschaden, Haken -> Seil-Reichweite.
## Haken und Klinge sitzen am Guardian-Geschirr (slot "harness"): ohne Geschirr kein Werkzeug (has_tool).
## Material liegt als einzelne Eintraege in Rucksack/Truhe; Kosten zaehlen beides (Truhen-Zugriff).
const ITEMS := {
	"guardian_geschirr": {"name": "Guardian-Geschirr", "slot": "harness"},
	"altes_messer": {"name": "Altes Jagdmesser", "slot": "weapon", "power": 0.7},
	"alte_haken": {"name": "Alte Hueft-Haken", "slot": "hook", "power": 0.8},
	"jagdmesser": {"name": "Jagdmesser", "slot": "weapon"},
	"schwere_klinge": {"name": "Schwere Klinge", "slot": "weapon"},
	"leder_set": {"name": "Leder-Set", "slot": "armor"},
	"titan_set": {"name": "Titan-Set", "slot": "armor"},
	"standard_haken": {"name": "Standard-Haken", "slot": "hook"},
	"leicht_haken": {"name": "Leicht-Haken", "slot": "hook"},
	"riesen_splitter": {"name": "Riesen-Splitter (Beute)", "slot": ""},
	"holz": {"name": "Holz", "slot": ""},
	"stein": {"name": "Stein", "slot": ""},
	"dung": {"name": "Dung", "slot": ""},
	# Oekosystem: neutrale Fauna (Alltag/Garten) und Alpha-Predatoren (hochwertiger Jagd-Loot).
	"fell": {"name": "Fell", "slot": ""},
	"chitin": {"name": "Chitin", "slot": ""},
	"alpha_fell": {"name": "Alpha-Fell", "slot": ""},
	"alpha_horn": {"name": "Alpha-Horn", "slot": ""},
	"alpha_kern": {"name": "Alpha-Kern", "slot": ""},
	"feder": {"name": "Feder", "slot": ""},
	"portal_schluessel": {"name": "Portal-Schluessel", "slot": ""},
}
const SLOTS := ["harness", "weapon", "armor", "hook"]

## Schmiede: id -> {category, name, tier, cost {material: menge}}. Wirkung in _apply_upgrade().
## tier = Schmied-Stufe fuer die erste Upgrade-Stufe; jede weitere Schmied-Stufe erlaubt eine mehr.
const UPGRADES := {
	"hook_range": {"category": "hook", "name": "Seil-Reichweite +5 %", "tier": 1, "cost": {"gold": 100}},
	"hook_speed": {"category": "hook", "name": "Winden-Tempo +5 %", "tier": 1, "cost": {"gold": 100}},
	"armor_break": {"category": "weapon", "name": "Armor-Break +10 %", "tier": 1, "cost": {"gold": 150}},
	"vitality": {"category": "armor", "name": "Lebenspunkte +10 % (Set)", "tier": 2, "cost": {"gold": 150}},
}
## Schmiede-Rezepte: Ausruestung herstellen (landet in der Truhe). tier = noetige Schmied-Stufe.
const RECIPES := {
	"schwere_klinge": {"tier": 1, "cost": {"stein": 3, "holz": 1, "gold": 50}},
	"leicht_haken": {"tier": 2, "cost": {"stein": 2, "riesen_splitter": 1, "gold": 80}},
	"titan_set": {"tier": 3, "cost": {"stein": 4, "riesen_splitter": 2, "gold": 200}},
}
const HOOK_UPGRADE := 1.05
const ARMOR_BREAK_UPGRADE := 1.1
const VITALITY_UPGRADE := 1.1

## Haendler: id -> {tab, name, price}.
const GOODS := {
	"heal_potion": {"tab": "guardian", "name": "Heiltrank", "price": 50},
	"gas_booster": {"tab": "guardian", "name": "Gas-Kartusche (Boost)", "price": 80},
	"elemental_gel": {"tab": "spirit", "name": "Elementar-Gel", "price": 60},
	"spirit_injection": {"tab": "spirit", "name": "Spirit-Injektion", "price": 120},
}

@export var start_gold := 500

var materials := {}
# Ruinen-Start: nur Grundausruestung, Rest wird geschmiedet.
var backpack: Array[String] = ["riesen_splitter"]
var stash: Array[String] = []
var equipped := {"harness": "guardian_geschirr", "weapon": "jagdmesser", "armor": "leder_set", "hook": "standard_haken"}
var consumables := {}
var upgrade_levels := {}

@onready var _guardian := get_parent() as GuardianController


func _ready() -> void:
	materials["gold"] = start_gold


func gold() -> int:
	return materials.get("gold", 0)


func item_name(id: String) -> String:
	return ITEMS[id].name if ITEMS.has(id) else id


## Lesbare Kosten "Stein 2/3 · Gold 50/50" (vorhanden/benoetigt).
func cost_text(cost: Dictionary) -> String:
	var parts: PackedStringArray = []
	for m: String in cost:
		parts.append("%s %d/%d" % [item_name(m).capitalize(), count(m), cost[m]])
	return "  ·  ".join(parts)


## Vorrat eines Materials: Gold + Rucksack + Truhe (Stationen greifen direkt auf die Truhe zu).
func count(id: String) -> int:
	return materials.get(id, 0) + backpack.count(id) + stash.count(id)


## Aufgesammelte Beute landet im Rucksack.
func add_item(id: String) -> void:
	backpack.append(id)
	changed.emit()


# --- Lagertruhe ------------------------------------------------------------
## Gegenstand zwischen Rucksack und Truhe verschieben (Beute ablegen / holen).
func move_item(id: String, to_stash: bool) -> bool:
	var from := backpack if to_stash else stash
	var to := stash if to_stash else backpack
	if not from.has(id):
		return false
	from.erase(id)
	to.append(id)
	changed.emit()
	return true


## Ausruesten aus Rucksack oder Truhe; das bisherige Teil landet in derselben Liste.
func equip(id: String) -> bool:
	var slot: String = ITEMS.get(id, {}).get("slot", "")
	var source := backpack if backpack.has(id) else stash
	if slot == "" or not source.has(id):
		return false
	source.erase(id)
	var old: String = equipped.get(slot, "")
	if old != "":
		source.append(old)
	equipped[slot] = id
	_apply_power(slot, power_of(old) if old != "" else 1.0, power_of(id))
	changed.emit()
	return true


func power_of(id: String) -> float:
	return ITEMS.get(id, {}).get("power", 1.0)


## Werkzeug (Klinge "weapon" / Haken "hook") nutzbar: Geschirr angelegt und Werkzeug daran.
func has_tool(slot: String) -> bool:
	return equipped.get("harness", "") != "" and equipped.get(slot, "") != ""


## Prolog-Start: Geschirr, Klinge und Haken fehlen noch (leerer Slot = Staerke 1.0).
func strip_tools() -> void:
	for slot: String in ["harness", "weapon", "hook"]:
		_apply_power(slot, power_of(equipped[slot]), 1.0)
		equipped[slot] = ""
	changed.emit()


## Werkzeug-Staerke wechselt: Wert relativ umrechnen, damit Schmiede-Upgrades erhalten bleiben.
func _apply_power(slot: String, old_power: float, new_power: float) -> void:
	if _guardian == null or is_equal_approx(old_power, new_power):
		return
	match slot:
		"weapon":
			_guardian.knife.min_damage *= new_power / old_power
		"hook":
			_guardian.grapple_range *= new_power / old_power


# --- Schmiede / Haendler ---------------------------------------------------
func can_afford(cost: Dictionary) -> bool:
	for m: String in cost:
		if count(m) < cost[m]:
			return false
	return true


## Kosten bezahlen, falls bezahlbar (z. B. Lager-Bau ueber den WorldMapManager).
func spend(cost: Dictionary) -> bool:
	if not can_afford(cost):
		return false
	_pay(cost)
	changed.emit()
	return true


## Zuerst Gold/Materialien, dann Rucksack, dann Truhe.
func _pay(cost: Dictionary) -> void:
	for m: String in cost:
		var left: int = cost[m]
		var direct := mini(materials.get(m, 0), left)
		if direct > 0:
			materials[m] -= direct
			left -= direct
		for list: Array[String] in [backpack, stash]:
			while left > 0 and list.has(m):
				list.erase(m)
				left -= 1


func buy_upgrade(id: String) -> bool:
	var cost: Dictionary = UPGRADES[id].cost
	if not can_afford(cost):
		return false
	_pay(cost)
	upgrade_levels[id] = upgrade_levels.get(id, 0) + 1
	_apply_upgrade(id)
	changed.emit()
	return true


func _apply_upgrade(id: String) -> void:
	if _guardian == null:
		return
	match id:
		"hook_range":
			_guardian.grapple_range *= HOOK_UPGRADE
		"hook_speed":
			_guardian.reel_speed *= HOOK_UPGRADE
		"armor_break":
			_guardian.knife.armor_break_multiplier *= ARMOR_BREAK_UPGRADE
		"vitality":
			var h := _guardian.health
			if h:
				var extra := h.max_hp * (VITALITY_UPGRADE - 1.0)
				h.max_hp += extra
				h.heal(extra)  # neue Lebenspunkte gleich gefuellt


## Rezept schmieden: Kosten (aus Rucksack + Truhe) zahlen, Ergebnis in die Truhe.
func craft(id: String) -> bool:
	if not spend(RECIPES[id].cost):
		return false
	stash.append(id)
	changed.emit()
	return true


func buy_good(id: String) -> bool:
	var cost := {"gold": GOODS[id].price}
	if not can_afford(cost):
		return false
	_pay(cost)
	consumables[id] = consumables.get(id, 0) + 1
	changed.emit()
	return true
