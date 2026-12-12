class_name ResourcePickup
extends Area3D
## Sammelbares Basis-Material (Erzbrocken, Ruinenholz, Glut-Kristall) – im Areal platziert oder
## von Gegnern fallen gelassen. Guardian beruehrt -> Material ins GuardianProgress, kurzes Aufleuchten.
## node_id != "" = fester Knotenpunkt im Areal: bleibt eingesammelt (Spielstand: collected_nodes).

signal collected(pickup: ResourcePickup)

## Aussehen je Material: [Farbe, Leuchtkraft, Form-Groesse]
const LOOKS := {
	"erz_splitter": [Color("#cbd5e1"), 0.6, Vector3(0.55, 0.45, 0.5)],
	"altes_holz": [Color("#7c5a3a"), 0.0, Vector3(1.1, 0.25, 0.3)],
	"glut_essenz": [Color("#f97316"), 3.0, Vector3(0.35, 0.6, 0.35)],
}
const PICKUP_RADIUS := 1.4
const SPIN_SPEED := 1.2
const BOB_HEIGHT := 0.12
const FLASH_TIME := 0.25
## Leichter Hopser beim Fallenlassen (Gegner-Loot).
const DROP_HOP := 1.2

@export var material_id := "erz_splitter"
@export var amount := 1
@export var node_id := ""

var _visual: Node3D
var _taken := false
var _t := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	if node_id != "":
		add_to_group("resource_node")
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = PICKUP_RADIUS
	shape.shape = sphere
	add_child(shape)
	_build_visual()
	body_entered.connect(_on_body_entered)
	_t = randf() * TAU


func _build_visual() -> void:
	var look: Array = LOOKS.get(material_id, LOOKS.erz_splitter)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = (look[0] as Color).darkened(0.35)
	mat.roughness = 0.6
	if look[1] > 0.0:
		mat.emission_enabled = true
		mat.emission = look[0]
		mat.emission_energy_multiplier = look[1]
	_visual = Node3D.new()
	add_child(_visual)
	var size: Vector3 = look[2]
	# Zwei gekreuzte Stuecke: liest sich als Brocken/Holzstapel statt als Wuerfel.
	for i in 2:
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size
		box.material = mat
		m.mesh = box
		m.rotation = Vector3(0.4 * i, 0.9 * i, 0.25)
		m.position = Vector3(0, size.y * 0.5 + 0.15 * i, 0)
		_visual.add_child(m)
	if material_id == "glut_essenz":
		var light := OmniLight3D.new()
		light.light_color = look[0]
		light.omni_range = 3.0
		light.light_energy = 1.2
		light.position.y = 0.5
		_visual.add_child(light)


## Gegner-Loot: kleiner Bogen vom Gegner weg.
func pop_out(offset: Vector3) -> void:
	var tw := create_tween()
	tw.tween_property(self, "position", position + offset + Vector3.UP * DROP_HOP, 0.18)
	tw.tween_property(self, "position", position + offset, 0.22).set_ease(Tween.EASE_IN)


func _process(delta: float) -> void:
	_t += delta
	if not _taken:
		_visual.rotation.y += SPIN_SPEED * delta
		_visual.position.y = sin(_t * 2.0) * BOB_HEIGHT


func _on_body_entered(body: Node3D) -> void:
	var g := body as GuardianController
	if _taken or g == null or g.progress == null:
		return
	_taken = true
	g.progress.add_material(material_id, amount)
	collected.emit(self)
	set_deferred("monitoring", false)
	# Aufleuchten: kurz gross + hell, dann weg.
	var tw := create_tween()
	tw.tween_property(_visual, "scale", Vector3.ONE * 1.8, FLASH_TIME * 0.4)
	tw.tween_property(_visual, "scale", Vector3.ZERO, FLASH_TIME * 0.6)
	tw.tween_callback(queue_free)
