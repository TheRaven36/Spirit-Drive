class_name MomentumShot
extends Node3D
## Projektil eines Fernkampf-Rudels: fliegt gerade, trifft den Guardian im Umkreis SHOT_HIT_RADIUS
## (Distanz-Pruefung statt Physik-Kontakt -> verfehlt bei hohem Tempo nicht) und nimmt ihm Momentum
## (Creature.disrupt_momentum). Verfliegt nach SHOT_LIFETIME.

var shooter: Node
var target: Node3D
var damage := 2.0
var direction := Vector3.FORWARD
var color := Color.WHITE

var _life := Creature.SHOT_LIFETIME


func _ready() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.25
	mesh.height = 0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.0
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add_child(mi)


func _physics_process(delta: float) -> void:
	global_position += direction * Creature.SHOT_SPEED * delta
	_life -= delta
	if is_instance_valid(target) and global_position.distance_to(target.global_position) <= Creature.SHOT_HIT_RADIUS:
		Creature.disrupt_momentum(target, damage)
		queue_free()
	elif _life <= 0.0:
		queue_free()
