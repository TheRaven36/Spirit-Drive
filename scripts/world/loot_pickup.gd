class_name LootPickup
extends Area3D
## Aufsammelbares Material draussen (Holz, Stein, Dung, Riesen-Splitter): Guardian beruehrt es ->
## eine Einheit in den Rucksack. scatter() verteilt Pickups beim Aktivieren einer Zone auf freie
## Bodenpunkte (WorldMapManager.spots).
## drop() wirft Beute von Monstern hoch: sie faellt mit Schwerkraft, prallt kurz ab und bleibt
## HEIGHT ueber dem Boden liegen (auch wenn ein Flieger in der Luft stirbt).

const RADIUS := 1.2
const SIZE := 0.6
## Brocken-Form: wenige Segmente = kantig; hochkant gestreckt und geneigt -> Splitter statt Bohne.
const CHUNK_SEGMENTS := 4
const CHUNK_SHAPE := Vector3(0.75, 1.6, 0.75)
const CHUNK_TILT := 0.3
const HEIGHT := 0.8
const PER_ZONE := 6
const COLORS := {
	"holz": Color(0.6, 0.4, 0.2), "stein": Color(0.6, 0.62, 0.66),
	"dung": Color(0.35, 0.25, 0.12), "riesen_splitter": Color(0.6, 0.85, 1.0),
	"fell": Color(0.7, 0.6, 0.45), "chitin": Color(0.25, 0.35, 0.3),
	"alpha_fell": Color(0.9, 0.55, 0.3), "alpha_horn": Color(0.95, 0.9, 0.75), "alpha_kern": Color(1.0, 0.3, 0.6),
	"feder": Color(0.95, 0.9, 0.8),
}

## Beute-Wurf: Hoch-Impuls, seitliche Streuung, Schwerkraft, Abprall-Faktor, Mindest-Tempo fuer Abprall.
const POP_UP := Vector2(4.0, 7.0)
const POP_SIDE := 3.0
const GRAVITY := 25.0
const BOUNCE := 0.35
const BOUNCE_MIN := 4.0
## Ohne Boden (Abgrund) nach dieser Fallzeit entfernen.
const FALL_MAX := 8.0
## Liegend: Drehung (rad/s) und Wippen (Hoehe, Frequenz).
const SPIN := 1.6
const BOB := Vector2(0.12, 2.2)

@export var item := "holz"
## Ein facettierter Brocken fuer alle Pickups (Farbe je Material), einmal gebaut.
static var _chunk: Mesh

var velocity := Vector3.ZERO
var falling := false
var _mesh: MeshInstance3D
var _t := randf() * TAU
var _fall_t := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var shape := SphereShape3D.new()
	shape.radius = RADIUS
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLORS.get(item, Color.WHITE)
	mat.emission_enabled = true
	mat.emission = mat.albedo_color * 0.4
	_mesh = MeshInstance3D.new()
	_mesh.mesh = _chunk_mesh()
	_mesh.material_override = mat
	_mesh.scale = CHUNK_SHAPE
	_mesh.rotation.z = CHUNK_TILT
	add_child(_mesh)
	body_entered.connect(_on_body_entered)


static func _chunk_mesh() -> Mesh:
	if _chunk == null:
		_chunk = OrganicMesh.boulder(SIZE * 0.55, 0.25, 4, Color.WHITE, CHUNK_SEGMENTS)
	return _chunk


## Beute an pos fallen lassen: springt hoch und faellt auf den Boden.
static func drop(parent: Node, item_name: String, pos: Vector3) -> LootPickup:
	var p := LootPickup.new()
	p.item = item_name
	p.falling = true
	var side := Vector2.from_angle(randf() * TAU) * randf_range(0.5, 1.0) * POP_SIDE
	p.velocity = Vector3(side.x, randf_range(POP_UP.x, POP_UP.y), side.y)
	parent.add_child(p)
	p.global_position = pos
	return p


func _physics_process(delta: float) -> void:
	if not falling:
		return
	velocity.y -= GRAVITY * delta
	_fall_t += delta
	if _fall_t > FALL_MAX:
		queue_free()
		return
	var step := velocity * delta
	var hit := _ground_below(step)
	if hit.is_empty() or velocity.y > 0.0:
		global_position += step
		return
	global_position = hit.position + Vector3.UP * HEIGHT
	if -velocity.y > BOUNCE_MIN:
		velocity = Vector3(velocity.x * 0.5, -velocity.y * BOUNCE, velocity.z * 0.5)
	else:
		falling = false


## Boden unter dem naechsten Schritt (Strahl bis HEIGHT unter die Unterkante); Figuren ignorieren.
func _ground_below(step: Vector3) -> Dictionary:
	var from := global_position + Vector3(step.x, 0.0, step.z)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (HEIGHT - step.y))
	var space := get_world_3d().direct_space_state
	for i in 4:
		var hit := space.intersect_ray(q)
		if hit.is_empty() or not (hit.collider is CharacterBody3D):
			return hit
		q.exclude = q.exclude + [hit.rid]
	return {}


## Liegende Beute dreht sich und wippt, damit sie auffaellt.
func _process(delta: float) -> void:
	_t += delta
	_mesh.rotation.y = _t * SPIN
	_mesh.position.y = 0.0 if falling else sin(_t * BOB.y) * BOB.x


func _on_body_entered(body: Node3D) -> void:
	if body is GuardianController and (body as GuardianController).progress != null:
		(body as GuardianController).progress.add_item(item)
		queue_free()


## Pickups aus items auf spots (Welt-Bodenpunkte) einer aktiven Zone streuen (reproduzierbar je seed).
static func scatter(zone: Node3D, items: Array, spots: Array[Vector3], seed_value: int) -> void:
	if items.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in spots.size():
		var p := LootPickup.new()
		p.name = "Loot_%d" % i
		p.item = items[rng.randi() % items.size()]
		p.position = spots[i] - zone.position + Vector3.UP * HEIGHT
		zone.add_child(p)
