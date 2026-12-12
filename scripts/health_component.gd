class_name HealthComponent
extends Node
## Lebenspunkte als eigenstaendige Komponente (Guardian, spaeter Spirits/Mobs).
## Pro Besitzer eine Instanz -> Coop-ready, das HUD bindet sich per Signal.

signal health_changed(hp: float, max_hp: float)
signal damaged(amount: float)
signal died

@export var max_hp := 100.0
## Anteil, den die Ruestung von jedem Treffer abfaengt (0.15 = 15 %).
@export_range(0.0, 0.9) var damage_reduction := 0.0

var hp := 0.0


func _ready() -> void:
	hp = max_hp


func ratio() -> float:
	return hp / max_hp if max_hp > 0.0 else 0.0


func is_dead() -> bool:
	return hp <= 0.0


func take_damage(amount: float) -> void:
	if amount <= 0.0 or is_dead():
		return
	amount *= 1.0 - damage_reduction
	hp = maxf(hp - amount, 0.0)
	damaged.emit(amount)
	health_changed.emit(hp, max_hp)
	if is_dead():
		died.emit()


func heal(amount: float) -> void:
	if amount <= 0.0:
		return
	hp = minf(hp + amount, max_hp)
	health_changed.emit(hp, max_hp)


## Direkt setzen (Spielstand laden) – ohne damaged-Signal.
func set_hp(value: float) -> void:
	hp = clampf(value, 0.0, max_hp)
	health_changed.emit(hp, max_hp)


func reset() -> void:
	hp = max_hp
	health_changed.emit(hp, max_hp)
