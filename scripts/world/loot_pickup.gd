class_name LootPickup
extends Area3D
## Aufsammelbares Material draussen (Holz, Stein, Dung, Riesen-Splitter): Guardian beruehrt es ->
## eine Einheit in den Rucksack. scatter() verteilt Pickups beim Laden eines Sektors in die
## saeulenfreien Zonen vor den Exits (WhiteboxSector haelt dort CLEAR_RADIUS frei).

const RADIUS := 1.2
const SIZE := 0.6
const HEIGHT := 0.8
const PER_EXIT := 2
## Abstand vom Exit-Marker ins Sektor-Innere (min, max) und seitliche Streuung.
const INWARD := Vector2(6, 14)
const LATERAL := 6.0
const COLORS := {
	"holz": Color(0.6, 0.4, 0.2), "stein": Color(0.6, 0.62, 0.66),
	"dung": Color(0.35, 0.25, 0.12), "riesen_splitter": Color(0.6, 0.85, 1.0),
	"fell": Color(0.7, 0.6, 0.45), "chitin": Color(0.25, 0.35, 0.3),
	"alpha_fell": Color(0.9, 0.55, 0.3), "alpha_horn": Color(0.95, 0.9, 0.75), "alpha_kern": Color(1.0, 0.3, 0.6),
	"feder": Color(0.95, 0.9, 0.8),
}

@export var item := "holz"


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var shape := SphereShape3D.new()
	shape.radius = RADIUS
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)
	var box := BoxMesh.new()
	box.size = Vector3.ONE * SIZE
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLORS.get(item, Color.WHITE)
	mat.emission_enabled = true
	mat.emission = mat.albedo_color * 0.4
	box.material = mat
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	add_child(mesh)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body is GuardianController and (body as GuardianController).progress != null:
		(body as GuardianController).progress.add_item(item)
		queue_free()


## Pickups aus items in einen geladenen Sektor streuen (reproduzierbar je seed).
static func scatter(sector: Node3D, items: Array, seed_value: int) -> void:
	var exits := sector.get_node_or_null("Exits")
	if items.is_empty() or exits == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for m: Node3D in exits.get_children():
		for k in PER_EXIT:
			var p := LootPickup.new()
			p.name = "Loot_%s_%d" % [m.name, k]
			p.item = items[rng.randi() % items.size()]
			# +Z des Markers zeigt aus dem Sektor -> -Z ist innen.
			p.position = m.position - m.basis.z * rng.randf_range(INWARD.x, INWARD.y) \
					+ m.basis.x * rng.randf_range(-LATERAL, LATERAL) + Vector3.UP * HEIGHT
			sector.add_child(p)
