class_name OreDeposit
extends StaticBody3D
## Erz-Ader (Struktur, kein Lock-Ziel): jeder Messer-Treffer schuerft eine Einheit `material`
## in den GuardianProgress des Schlagenden, nach `yield_count` Treffern ist die Ader leer und
## waechst nach regrow_time nach. Leuchtender Kristall = Loot-Akzent (Style-Regel 1).

const HIT_COOLDOWN := 0.25
const ACCENT := Color(0.55, 0.75, 1.0)

@export var material_id := "daemmererz"
@export var yield_count := 4
@export var regrow_time := 40.0

var left := 0
var _regrow := 0.0
var _hit_cd := 0.0
var _mesh: MeshInstance3D


func _ready() -> void:
	left = yield_count
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 1.8, 1.6)
	shape.shape = box
	shape.position.y = 0.9
	add_child(shape)
	_mesh = MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(1.4, 2.0, 1.4)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = ACCENT.darkened(0.5)
	mat.emission_enabled = true
	mat.emission = ACCENT
	prism.material = mat
	_mesh.mesh = prism
	_mesh.position.y = 1.0
	add_child(_mesh)


func take_hit(_damage: float, _dir: Vector3, source: Node) -> void:
	var g := Creature.owner_guardian(source)
	if left <= 0 or _hit_cd > 0.0 or g == null or g.progress == null:
		return
	_hit_cd = HIT_COOLDOWN
	left -= 1
	g.progress.add_material(material_id, 1)
	if g.quest_log:
		g.quest_log.register(material_id, 1)
	Creature.popup(self, global_position + Vector3.UP * 2.0, "+1 " + g.progress.material_name(material_id), ACCENT)
	if left <= 0:
		_mesh.visible = false
		_regrow = regrow_time


func _process(delta: float) -> void:
	_hit_cd = maxf(_hit_cd - delta, 0.0)
	if _regrow <= 0.0:
		return
	_regrow -= delta
	if _regrow <= 0.0:
		left = yield_count
		_mesh.visible = true
