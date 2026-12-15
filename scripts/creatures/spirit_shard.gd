class_name SpiritShard
extends StaticBody3D
## Kristall-Gefaengnis eines abgesplitterten Spirit-Gegenstuecks (Split-Fusion).
## `hits_needed` Messer-Treffer brechen den Kristall -> GuardianProgress.free_shard(element);
## am Spirit-Altar kann der Splitter dann mit dem Spirit fusioniert werden. Einmalig.

const PULSE_HZ := 0.6

@export var element: SpiritData.Element = SpiritData.Element.FIRE
@export var hits_needed := 5

var hits := 0
var freed := false
var _mat: StandardMaterial3D
var _mesh: MeshInstance3D


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 1.0
	capsule.height = 4.0
	shape.shape = capsule
	shape.position.y = 2.0
	add_child(shape)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = color().darkened(0.4)
	_mat.emission_enabled = true
	_mat.emission = color()
	_mesh = MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(1.8, 4.0, 1.8)
	prism.material = _mat
	_mesh.mesh = prism
	_mesh.position.y = 2.0
	add_child(_mesh)
	var light := OmniLight3D.new()
	light.light_color = color()
	light.omni_range = 9.0
	light.position.y = 2.0
	add_child(light)


func color() -> Color:
	return SpiritLibrary.get_spirit(element).theme_color


func take_hit(_damage: float, _dir: Vector3, source: Node) -> void:
	var g := Creature.owner_guardian(source)
	if freed or g == null or g.progress == null:
		return
	hits += 1
	_mesh.scale = Vector3.ONE * (1.0 - 0.08 * hits)
	if hits < hits_needed:
		return
	freed = true
	g.progress.free_shard(element)
	Creature.popup(self, global_position + Vector3.UP * 4.0,
			"Splitter befreit: " + SpiritLibrary.get_spirit(element).spirit_name, color())
	queue_free()


func _process(_delta: float) -> void:
	_mat.emission_energy_multiplier = 1.5 + sin(Time.get_ticks_msec() * 0.001 * TAU * PULSE_HZ)
