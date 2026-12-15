class_name GuardianProgress
extends Node
## Besitz und Fortschritt EINES Guardians (Komponente, Coop-ready): Materialien (Gold, Erze,
## Monster-Teile, Essenzen), Rucksack, Lagertruhe, Ausruestung, Verbrauchsgueter, Schmiede-Upgrades,
## Guardian-Rang und Spirit-Wachstum (Level + Split-Fusion).
## Die Homebase-Stationen lesen/aendern nur diese Daten; Upgrades wirken sofort auf den Guardian.
##
## Core Loop: Starter-Gear (Rang 1) macht gegen Alpha-Praedatoren (Rang 2) nur TIER_PENALTY Schaden.
## Erst kleine Monster jagen + Erz schuerfen -> beim Schmied eine Rang-2-Waffe fertigen -> Alpha.
## Spirit-Level: Essenz fuellt XP; ein Spirit steigt nie ueber guardian_rank * LEVELS_PER_RANK. Am
## Deckel wird hoechstens EIN Level vorgemerkt -> nach dem Rang-Aufstieg kein Sprung ueber viele Level.

signal changed

## Gegenstaende: id -> {name, slot, tier, power/defense}. slot "" = Beute ohne Ausruestungs-Platz.
## tier = Ausruestungs-Rang (Waffe gegen Monster-Rang), power = Schadensfaktor, defense = Anteil
## des Monster-Schadens, der abgefangen wird.
const ITEMS := {
	"jagdmesser": {"name": "Starter-Jagdmesser", "slot": "weapon", "tier": 1, "power": 1.0},
	"schwere_klinge": {"name": "Schwere Klinge", "slot": "weapon", "tier": 1, "power": 1.15},
	"daemmer_klinge": {"name": "Daemmererz-Klinge", "slot": "weapon", "tier": 2, "power": 1.4},
	"leder_set": {"name": "Starter-Leder-Set", "slot": "armor", "defense": 0.0},
	"titan_set": {"name": "Titan-Set", "slot": "armor", "defense": 0.2},
	"knochen_set": {"name": "Krallenknochen-Set", "slot": "armor", "defense": 0.35},
	"standard_haken": {"name": "Starter-Haken", "slot": "hook"},
	"leicht_haken": {"name": "Leicht-Haken", "slot": "hook"},
	"riesen_splitter": {"name": "Riesen-Splitter (Beute)", "slot": ""},
}
## Schaden einer Waffe gegen ein Ziel mit hoeherem Rang (pro fehlender Stufe).
const TIER_PENALTY := 0.12

## Materialien (Anzeige-Namen). Gold kommt aus Quests, der Rest aus der Welt.
const MATERIALS := {
	"gold": "Gold",
	"daemmererz": "Daemmererz",
	"kralle": "Grabkrallen",
	"chitin": "Schleier-Chitin",
	"moos": "Sumpfmoos",
	"alpha_essenz": "Alpha-Essenz",
}

## Schmied – Fertigung: Item-id -> {cost}. Das Ergebnis landet im Rucksack.
const RECIPES := {
	"daemmer_klinge": {"cost": {"daemmererz": 6, "kralle": 4}},
	"knochen_set": {"cost": {"kralle": 6, "chitin": 3, "moos": 2}},
}

## Guardian-Rang und Spirit-Wachstum.
const LEVELS_PER_RANK := 5
## XP fuer den naechsten Level: XP_BASE * level.
const XP_BASE := 20
## Schadens-Bonus des Spirits pro Level ueber 1 (Waffen-Sockel + Feld-Spirit).
const LEVEL_DAMAGE_BONUS := 0.06
## Split-Fusion: Mindest-Level und Faktor auf den Spirit-Schaden danach.
const FUSION_MIN_LEVEL := 3
const FUSION_DAMAGE_MULT := 1.35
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
var guardian_rank := 1
## Spirit-Wachstum pro Element: {element: {"level", "xp"}}. Nicht in SpiritData (geteilte .tres).
var spirit_growth := {}
## Befreite Splitter (element -> true) und fusionierte Spirits (element -> true).
var spirit_shards := {}
var spirit_fused := {}

@onready var _guardian := get_parent() as GuardianController


func _ready() -> void:
	materials["gold"] = start_gold


func gold() -> int:
	return materials.get("gold", 0)


func item_name(id: String) -> String:
	return ITEMS[id].name if ITEMS.has(id) else id


func material_name(id: String) -> String:
	return MATERIALS.get(id, id)


func add_material(id: String, amount: int) -> void:
	materials[id] = materials.get(id, 0) + amount
	changed.emit()


# --- Ausruestungs-Werte -------------------------------------------------------
func _equipped_stat(slot: String, stat: String, fallback: float) -> float:
	return ITEMS.get(equipped[slot], {}).get(stat, fallback)


func weapon_tier() -> int:
	return int(_equipped_stat("weapon", "tier", 1))


## Faktor der angelegten Waffe gegen ein Ziel mit Rang target_tier (Starter vs. Alpha = winzig).
func weapon_factor(target_tier: int) -> float:
	var gap := maxi(target_tier - weapon_tier(), 0)
	return _equipped_stat("weapon", "power", 1.0) * pow(TIER_PENALTY, gap)


## Eingehender Monster-Schaden nach Ruestung.
func reduce_damage(amount: float) -> float:
	return amount * (1.0 - _equipped_stat("armor", "defense", 0.0))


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


## Schmied-Fertigung: Materialien -> Gegenstand im Rucksack.
func craft(id: String) -> bool:
	var cost: Dictionary = RECIPES[id].cost
	if not can_afford(cost):
		return false
	_pay(cost)
	backpack.append(id)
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


# --- Guardian-Rang & Spirit-Wachstum ---------------------------------------
## Hoechstes Spirit-Level, das der aktuelle Guardian-Rang erlaubt.
func spirit_level_cap() -> int:
	return guardian_rank * LEVELS_PER_RANK


func _growth(element: int) -> Dictionary:
	if not spirit_growth.has(element):
		spirit_growth[element] = {"level": 1, "xp": 0}
	return spirit_growth[element]


func spirit_level(element: int) -> int:
	return _growth(element).level


func spirit_xp(element: int) -> int:
	return _growth(element).xp


func xp_to_next(level: int) -> int:
	return XP_BASE * level


## Essenz (Nutzung, Monster) -> XP. Ein Level pro Schwelle; am Rang-Deckel bleibt hoechstens
## ein volles Level "vorgemerkt" (xp = Schwelle), der Rest verfaellt.
func add_spirit_essence(element: int, amount: int) -> void:
	var g := _growth(element)
	g.xp += amount
	_settle_growth(g)
	changed.emit()


func _settle_growth(g: Dictionary) -> void:
	while g.xp >= xp_to_next(g.level) and g.level < spirit_level_cap():
		g.xp -= xp_to_next(g.level)
		g.level += 1
	if g.level >= spirit_level_cap():
		g.xp = mini(g.xp, xp_to_next(g.level))


## Rang-Aufstieg (Quest-Belohnung): Spirits ziehen nach – je hoechstens EIN vorgemerktes Level.
func rank_up() -> void:
	guardian_rank += 1
	for g: Dictionary in spirit_growth.values():
		if g.xp >= xp_to_next(g.level):
			g.xp -= xp_to_next(g.level)
			g.level += 1
	changed.emit()


func free_shard(element: int) -> void:
	spirit_shards[element] = true
	changed.emit()


func can_fuse(element: int) -> bool:
	return spirit_shards.has(element) and not spirit_fused.has(element) \
			and spirit_level(element) >= FUSION_MIN_LEVEL


## Split-Fusion: Splitter mit dem Spirit vereinen -> naechste Entwicklungsstufe, mehr Schaden.
func fuse_spirit(element: int) -> bool:
	if not can_fuse(element):
		return false
	spirit_shards.erase(element)
	spirit_fused[element] = true
	changed.emit()
	return true


## Entwicklungsstufe (CORE, nach Fusion ASPIRANT).
func spirit_stage(element: int) -> SpiritData.EvolutionStage:
	return SpiritData.EvolutionStage.ASPIRANT if spirit_fused.has(element) else SpiritData.EvolutionStage.CORE


## Schadensfaktor eines Spirits aus Level und Fusion.
func spirit_power(element: int) -> float:
	var f := 1.0 + LEVEL_DAMAGE_BONUS * (spirit_level(element) - 1)
	return f * (FUSION_DAMAGE_MULT if spirit_fused.has(element) else 1.0)
