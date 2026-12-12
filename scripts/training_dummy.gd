class_name TrainingDummy
extends StaticBody3D
## Trainings-Ziel fuer Target-Lock, Combat-Grapple und Messer.
## Gruppen: "lock_target" (Auto-Aim) und "damageable".

signal defeated

const FLASH_TIME := 0.15
const DMG_SHOW_TIME := 1.2
const BAR_SIZE := Vector2(1.4, 0.22)
const BAR_HEIGHT := 1.4

@export var max_hp := 300.0
@export var respawn_time := 3.0

var hp := 300.0
var hits_taken := 0
var last_damage := 0.0
var _dmg_show := 0.0

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _shape: CollisionShape3D = $Shape
@onready var _label: Label3D = $HpLabel
var _bar: HealthBar3D
var _mat: StandardMaterial3D
var _flash := 0.0
var _down_t := 0.0
var _base_color := Color(0.95, 0.45, 0.25)


func _ready() -> void:
	add_to_group("lock_target")
	add_to_group("damageable")
	hp = max_hp
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = _base_color
	_mat.emission_enabled = true
	_mesh.material_override = _mat
	_bar = HealthBar3D.create(BAR_SIZE.x, BAR_SIZE.y)
	_bar.position.y = BAR_HEIGHT
	add_child(_bar)
	_update_label()


## Lock-/Grapple-Punkt = Mitte der Kollisions-Kapsel (nicht Mesh-Origin + Versatz).
func get_lock_point() -> Vector3:
	return _shape.global_position


func get_lock_radius() -> float:
	var c := _shape.shape as CapsuleShape3D
	return c.height * 0.5 if c else 1.0


func is_lockable() -> bool:
	return _down_t <= 0.0


func take_hit(damage: float, _dir: Vector3, _source: Node) -> void:
	if _down_t > 0.0:
		return
	hits_taken += 1
	hp -= damage
	last_damage = damage
	_dmg_show = DMG_SHOW_TIME
	_flash = FLASH_TIME
	if hp <= 0.0:
		_down_t = respawn_time
		_mesh.visible = false
		defeated.emit()
	_update_label()


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	_mat.emission = Color.WHITE * (_flash / FLASH_TIME) * 2.0
	if _dmg_show > 0.0:
		_dmg_show -= delta
		if _dmg_show <= 0.0:
			_update_label()
	if _down_t > 0.0:
		_down_t -= delta
		if _down_t <= 0.0:
			hp = max_hp
			_mesh.visible = true
			_update_label()


func _update_label() -> void:
	_bar.set_ratio(hp / max_hp)
	_bar.visible = _down_t <= 0.0
	var t := "" if _down_t <= 0.0 else "..."
	if _dmg_show > 0.0:
		t += "-%d" % last_damage
	_label.text = t
