class_name SpiritStatue
extends Area3D
## Statue im Prolog-Areal, in der ein Start-Spirit (Feuer, Wasser, Terra) gebunden ist.
## Naehert sich ein Guardian MIT angelegtem Guardian-Geschirr, beginnt sie zu leuchten und laesst sich
## mit [F] aktivieren. Die Statue meldet nur den Wunsch (activation_requested); ob befreit wird und
## welche Konfrontation folgt, entscheidet der Prologue (set_freed()).

signal activation_requested(statue: SpiritStatue, guardian: GuardianController)

const RADIUS := 6.0
const PLINTH_SIZE := Vector3(3.0, 0.6, 3.0)
const BODY_SIZE := Vector3(1.4, 3.6, 1.4)
const PROMPT := "[F] Statue aktivieren"
const PROMPT_HEIGHT := 5.2
## Leuchten: schlafend / erwacht (Guardian mit Geschirr nah) / befreit (Spirit draussen, Restglut).
const GLOW_DORMANT := 0.0
const GLOW_AWAKE := 3.0
const GLOW_FREED := 0.6
const LIGHT_AWAKE := 4.0
const STONE_COLOR := Color(0.5, 0.5, 0.52)

@export var element: SpiritData.Element = SpiritData.Element.FIRE

var freed := false
## Guardian im Trigger (Coop: der zuletzt eingetretene).
var guardian: GuardianController = null

var _mat: StandardMaterial3D
var _light: OmniLight3D
var _prompt: Label3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var trigger := CollisionShape3D.new()
	trigger.shape = SphereShape3D.new()
	(trigger.shape as SphereShape3D).radius = RADIUS
	add_child(trigger)
	_build_body()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _build_body() -> void:
	var color := spirit().theme_color
	var body := StaticBody3D.new()
	add_child(body)
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = STONE_COLOR.lerp(color, 0.25)
	_mat.emission_enabled = true
	_mat.emission = color
	for part: Vector3 in [PLINTH_SIZE, BODY_SIZE]:
		var y := PLINTH_SIZE.y * 0.5 if part == PLINTH_SIZE else PLINTH_SIZE.y + BODY_SIZE.y * 0.5
		var col := CollisionShape3D.new()
		col.shape = BoxShape3D.new()
		(col.shape as BoxShape3D).size = part
		col.position.y = y
		body.add_child(col)
		var mesh := MeshInstance3D.new()
		mesh.mesh = BoxMesh.new()
		(mesh.mesh as BoxMesh).size = part
		mesh.material_override = _mat
		mesh.position.y = y
		add_child(mesh)
	_light = OmniLight3D.new()
	_light.light_color = color
	_light.omni_range = RADIUS * 2.0
	_light.position.y = PLINTH_SIZE.y + BODY_SIZE.y
	add_child(_light)
	_prompt = _make_prompt()
	_update_glow()


func _make_prompt() -> Label3D:
	var l := Label3D.new()
	l.text = PROMPT
	l.position.y = PROMPT_HEIGHT
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 40
	l.outline_size = 10
	add_child(l)
	return l


func spirit() -> SpiritData:
	return SpiritLibrary.get_spirit(element)


## Leuchtet und ist aktivierbar: noch gebunden und ein Guardian mit Geschirr steht davor.
func is_awake() -> bool:
	return not freed and guardian != null and guardian.has_tool("harness")


## [F] bzw. direkt (Tests): Aktivierung anfragen. false = nicht erwacht.
func try_activate() -> bool:
	if not is_awake():
		return false
	activation_requested.emit(self, guardian)
	return true


func set_freed() -> void:
	freed = true
	_update_glow()


func _unhandled_input(event: InputEvent) -> void:
	if is_awake() and event.is_action_pressed("interact"):
		try_activate()
		get_viewport().set_input_as_handled()


# Leuchten haengt am Geschirr des Guardians -> pro Frame nachziehen (nur Visuals).
func _process(_delta: float) -> void:
	_update_glow()


func _update_glow() -> void:
	var awake := is_awake()
	_mat.emission_energy_multiplier = GLOW_AWAKE if awake else (GLOW_FREED if freed else GLOW_DORMANT)
	_light.light_energy = LIGHT_AWAKE if awake else 0.0
	_prompt.visible = awake


func _on_body_entered(body: Node3D) -> void:
	if body is GuardianController:
		guardian = body


func _on_body_exited(body: Node3D) -> void:
	if body == guardian:
		guardian = null
