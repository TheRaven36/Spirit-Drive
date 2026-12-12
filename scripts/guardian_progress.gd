class_name GuardianProgress
extends Node
## Besitz und Fortschritt EINES Guardians (Komponente, Coop-ready): Materialien (Gold, spaeter
## Monster-Materialien), Rucksack, Lagertruhe, Ausruestung, Verbrauchsgueter, Schmiede-Upgrades.
## Die Homebase-Stationen lesen/aendern nur diese Daten; Upgrades wirken sofort auf den Guardian.
## Vertical Slice: Basis-Materialien + Ausruestungs-Stufen (Messer/Haken/Ruestung). Die Stufen-Werte
## setzt apply_gear() – nur wer es aufruft (VerticalSlice), bekommt sie; die Sandbox bleibt unberuehrt.

signal changed
## Material eingesammelt (HUD-Feedback).
signal material_added(id: String, amount: int)

## Anzeigenamen der Materialien.
const MATERIAL_NAMES := {
	"erz_splitter": "Erzsplitter", "altes_holz": "Altes Holz", "glut_essenz": "Glut-Essenz", "gold": "Gold",
}
## Basis-Materialien des Vertical Slice (Reihenfolge = HUD/Spielstand).
const BASE_MATERIALS := ["erz_splitter", "altes_holz", "glut_essenz"]
const GEAR_SLOTS := ["knife", "grapple", "armor"]
## Werte je Ausruestungs-Stufe (Index = Stufe). Stufe 0 = "Verschlissen".
const GEAR_STATS := {
	"knife": [{"damage": 10.0, "hit_radius": 1.4}, {"damage": 18.0, "hit_radius": 1.7}],
	"grapple": [{"range": 18.0, "reel_speed": 18.0, "cooldown": 0.8},
			{"range": 26.0, "reel_speed": 22.5, "cooldown": 0.64}],
	"armor": [{"max_hp": 100.0, "reduction": 0.0}, {"max_hp": 140.0, "reduction": 0.15}],
}
## Kosten fuer Stufe i -> i + 1 (Index = aktuelle Stufe).
const GEAR_COSTS := {
	"knife": [{"erz_splitter": 4, "glut_essenz": 1}],
	"grapple": [{"erz_splitter": 4, "altes_holz": 2}],
	"armor": [{"erz_splitter": 5, "glut_essenz": 1}],
}
## Leuchtkraft der geschmiedeten Gravur je Messer-Stufe.
const BLADE_GLOW_PER_LEVEL := 1.5

## Gegenstaende: id -> {name, slot}. slot "" = Beute/Material ohne Ausruestungs-Platz.
const ITEMS := {
	"jagdmesser": {"name": "Jagdmesser", "slot": "weapon"},
	"schwere_klinge": {"name": "Schwere Klinge", "slot": "weapon"},
	"leder_set": {"name": "Leder-Set", "slot": "armor"},
	"titan_set": {"name": "Titan-Set", "slot": "armor"},
	"standard_haken": {"name": "Standard-Haken", "slot": "hook"},
	"leicht_haken": {"name": "Leicht-Haken", "slot": "hook"},
	"riesen_splitter": {"name": "Riesen-Splitter (Beute)", "slot": ""},
}
const SLOTS := ["weapon", "armor", "hook"]

## Schmiede: id -> {category, name, cost {material: menge}}. Wirkung in _apply_upgrade().
const UPGRADES := {
	"hook_range": {"category": "hook", "name": "Seil-Reichweite +5 %", "cost": {"gold": 100}},
	"hook_speed": {"category": "hook", "name": "Winden-Tempo +5 %", "cost": {"gold": 100}},
	"armor_break": {"category": "weapon", "name": "Armor-Break +10 %", "cost": {"gold": 150}},
	"vitality": {"category": "armor", "name": "Lebenspunkte +10 % (Set)", "cost": {"gold": 150}},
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
var backpack: Array[String] = ["schwere_klinge", "riesen_splitter"]
var stash: Array[String] = ["titan_set", "leicht_haken"]
var equipped := {"weapon": "jagdmesser", "armor": "leder_set", "hook": "standard_haken"}
var consumables := {}
var upgrade_levels := {}
var gear_levels := {"knife": 0, "grapple": 0, "armor": 0}
## Faktor auf alle Gear-Werte (ausgebaute Schmiede: 1.2 = +20 %).
var gear_bonus := 1.0

@onready var _guardian := get_parent() as GuardianController


func _ready() -> void:
	materials["gold"] = start_gold


func gold() -> int:
	return materials.get("gold", 0)


func material_name(id: String) -> String:
	return MATERIAL_NAMES.get(id, id)


## "6x Erzsplitter, 4x Altes Holz"
static func cost_text(cost: Dictionary) -> String:
	var parts: PackedStringArray = []
	for m: String in cost:
		parts.append("%dx %s" % [cost[m], MATERIAL_NAMES.get(m, m)])
	return ", ".join(parts)


func add_material(id: String, amount: int) -> void:
	materials[id] = materials.get(id, 0) + amount
	material_added.emit(id, amount)
	changed.emit()


## Bezahlen, falls genug da ist.
func pay(cost: Dictionary) -> bool:
	if not can_afford(cost):
		return false
	_pay(cost)
	changed.emit()
	return true


func item_name(id: String) -> String:
	return ITEMS[id].name if ITEMS.has(id) else id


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
	source.append(equipped[slot])
	equipped[slot] = id
	changed.emit()
	return true


# --- Schmiede / Haendler ---------------------------------------------------
func can_afford(cost: Dictionary) -> bool:
	for m: String in cost:
		if materials.get(m, 0) < cost[m]:
			return false
	return true


func _pay(cost: Dictionary) -> void:
	for m: String in cost:
		materials[m] -= cost[m]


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


# --- Ausruestungs-Stufen (Vertical Slice) ----------------------------------
## Kosten der naechsten Stufe ({} = Maximum erreicht).
func gear_cost(slot: String) -> Dictionary:
	var costs: Array = GEAR_COSTS[slot]
	var lv: int = gear_levels[slot]
	return costs[lv] if lv < costs.size() else {}


func gear_stats(slot: String) -> Dictionary:
	return GEAR_STATS[slot][gear_levels[slot]]


func upgrade_gear(slot: String) -> bool:
	var cost := gear_cost(slot)
	if cost.is_empty() or not pay(cost):
		return false
	gear_levels[slot] += 1
	apply_gear()
	return true


## Stufen-Werte (x gear_bonus) auf Messer, Haken und Ruestung schreiben.
func apply_gear() -> void:
	if _guardian == null:
		return
	var k := gear_stats("knife")
	_guardian.knife.min_damage = k.damage * gear_bonus
	_guardian.knife.hit_radius = k.hit_radius
	_guardian.knife.blade_glow = BLADE_GLOW_PER_LEVEL * gear_levels.knife
	_guardian.knife.refresh_blade()
	var g := gear_stats("grapple")
	_guardian.grapple_range = g.range * gear_bonus
	_guardian.reel_speed = g.reel_speed * gear_bonus
	_guardian.set_hook_cooldown(g.cooldown / gear_bonus)
	var h := _guardian.health
	if h:
		var a := gear_stats("armor")
		var old_max := h.max_hp
		h.max_hp = a.max_hp * gear_bonus
		h.damage_reduction = a.reduction * gear_bonus
		h.set_hp(h.hp + maxf(h.max_hp - old_max, 0.0))  # neue Lebenspunkte gleich gefuellt
	changed.emit()


func buy_good(id: String) -> bool:
	var cost := {"gold": GOODS[id].price}
	if not can_afford(cost):
		return false
	_pay(cost)
	consumables[id] = consumables.get(id, 0) + 1
	changed.emit()
	return true
