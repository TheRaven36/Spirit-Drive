class_name HarvestNode
extends Area3D
## Erntestelle draussen (Kraut, Erz, Kristall): Guardian steht davor -> "[F] Ernten" -> er hockt sich
## hin und schneidet mit dem Messer (GuardianController.start_harvest, ohne Klinge keine Ernte).
## Nach harvest_time landen AMOUNT Einheiten im Rucksack, ein Partikel-Stoss, die Stelle verschwindet.
## scatter() setzt beim Laden eines Sektors eine Stelle je Exit, tiefer im Sektor als die LootPickups.

const RADIUS := 2.2
const AMOUNT := 2
const PROMPT := "[F] Ernten"
const PROMPT_NO_BLADE := "Klinge noetig"
const PROMPT_HEIGHT := 1.8
## Abstand vom Exit-Marker ins Sektor-Innere (min, max) und seitliche Streuung (innerhalb CLEAR_RADIUS).
const INWARD := Vector2(15, 21)
const LATERAL := 8.0
const COLORS := {
	"heilkraut": Color(0.35, 0.85, 0.4), "windblatt": Color(0.6, 0.95, 0.9),
	"glutwurz": Color(1.0, 0.45, 0.15), "steinmoos": Color(0.5, 0.6, 0.4),
	"eisenerz": Color(0.55, 0.4, 0.35), "kristall": Color(0.55, 0.75, 1.0),
}

@export var item := "heilkraut"

var _guardian: GuardianController
var _prompt: Label3D
var _done := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var shape := SphereShape3D.new()
	shape.radius = RADIUS
	var col := CollisionShape3D.new()
	col.shape = shape
	add_child(col)
	add_child(_make_mesh())
	_prompt = Label3D.new()
	_prompt.position = Vector3.UP * PROMPT_HEIGHT
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.font_size = 36
	_prompt.outline_size = 10
	_prompt.visible = false
	add_child(_prompt)
	body_entered.connect(_on_body.bind(true))
	body_exited.connect(_on_body.bind(false))


## Kraut = flacher Busch, Erz/Kristall = Prisma (Kristall leuchtet).
func _make_mesh() -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLORS.get(item, Color.WHITE)
	var mi := MeshInstance3D.new()
	if GuardianProgress.ITEMS.get(item, {}).get("category", "") == "kraut":
		var bush := SphereMesh.new()
		bush.radius = 0.45
		bush.height = 0.5
		mi.mesh = bush
		mi.position.y = 0.2
	else:
		var rock := PrismMesh.new()
		rock.size = Vector3(0.7, 1.0, 0.6)
		mi.mesh = rock
		mi.position.y = 0.5
		mat.emission_enabled = item == "kristall"
		mat.emission = mat.albedo_color * 0.8
	mi.material_override = mat
	return mi


func _on_body(body: Node3D, entered: bool) -> void:
	if not body is GuardianController:
		return
	_guardian = body if entered else null
	_prompt.visible = entered and not _done
	if entered:
		_prompt.text = PROMPT if _guardian.has_tool("weapon") else PROMPT_NO_BLADE


func _process(_delta: float) -> void:
	if _done or _guardian == null or not Input.is_action_just_pressed("interact"):
		return
	harvest(_guardian)


## Ernte anstossen (auch fuer Tests). false = Guardian kann gerade nicht schneiden.
func harvest(g: GuardianController) -> bool:
	if _done or not g.start_harvest():
		return false
	_done = true
	_prompt.visible = false
	get_tree().create_timer(g.harvest_time, false, true).timeout.connect(_finish.bind(g))
	return true


func _finish(g: GuardianController) -> void:
	if g.progress != null:
		for i in AMOUNT:
			g.progress.add_item(item)
	_burst()
	queue_free()


## Kurzer Partikel-Stoss in der Material-Farbe (bleibt nach dem Verschwinden der Stelle stehen).
func _burst() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 24
	p.lifetime = 0.6
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.scale_amount_min = 0.06
	p.scale_amount_max = 0.12
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLORS.get(item, Color.WHITE)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box.material = mat
	p.mesh = box
	get_parent().add_child(p)
	p.global_position = global_position + Vector3.UP * 0.4
	p.emitting = true
	p.finished.connect(p.queue_free)


## Eine Erntestelle je Exit in einen geladenen Sektor setzen (reproduzierbar je seed).
static func scatter(sector: Node3D, items: Array, seed_value: int) -> void:
	var exits := sector.get_node_or_null("Exits")
	if items.is_empty() or exits == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for m: Node3D in exits.get_children():
		var h := HarvestNode.new()
		h.name = "Harvest_%s" % m.name
		h.item = items[rng.randi() % items.size()]
		h.position = m.position - m.basis.z * rng.randf_range(INWARD.x, INWARD.y) \
				+ m.basis.x * rng.randf_range(-LATERAL, LATERAL)
		sector.add_child(h)
