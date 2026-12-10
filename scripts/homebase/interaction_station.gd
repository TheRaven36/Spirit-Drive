class_name InteractionStation
extends Area3D
## Gemeinsame Interaktions-Logik aller Homebase-Stationen:
## Guardian im Trigger -> Hinweis "[F] Interagieren" -> F oeffnet das StationWindow
## (Maus frei, Bewegung pausiert) -> F oder ESC schliesst. Inhalt liefert fill().
## Coop: bedient den Guardian, der gerade im Trigger steht (kein Singleton).
## Ruine: solange der Ausbau `requires` (QuestLog-Infrastruktur) fehlt, ist "Prop" versteckt,
## ein Truemmerhaufen steht da und die Station oeffnet nicht. Ohne QuestLog im Baum: immer nutzbar.

const PROMPT := "[F] Interagieren"
const RUIN_PROMPT := "Verfallen – siehe Auftragstafel"
const PROMPT_HEIGHT := 2.6
const RUBBLE_SIZE := Vector3(2.2, 0.5, 1.6)
const RUBBLE_COLOR := Color(0.38, 0.36, 0.34)

@export var title := "Station"
@export var window_path := NodePath("../StationWindow")
## Infrastruktur aus QuestLog, die die Station freischaltet ("" = immer da).
@export var requires := ""

var guardian: GuardianController = null

var _prompt: Label3D
var _rubble: MeshInstance3D
var _quests: QuestLog
@onready var window: StationWindow = get_node(window_path)


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_prompt = Label3D.new()
	_prompt.text = PROMPT
	_prompt.position = Vector3(0, PROMPT_HEIGHT, 0)
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.font_size = 40
	_prompt.outline_size = 10
	_prompt.visible = false
	add_child(_prompt)
	_quests = get_tree().get_first_node_in_group("quest_log") as QuestLog
	if _quests != null:
		_quests.infrastructure_changed.connect(_on_infrastructure_changed.unbind(2))
	_apply_unlock()


## Ausbaustufe der Station (0 = Ruine). Ohne QuestLog gilt die hoechste Stufe.
func tier() -> int:
	if requires == "" or _quests == null:
		return 99
	return _quests.level(requires)


func is_unlocked() -> bool:
	return tier() > 0


func quests() -> QuestLog:
	return _quests


func _on_infrastructure_changed() -> void:
	_apply_unlock()
	if is_open():
		window.refresh()


func _apply_unlock() -> void:
	var ok := is_unlocked()
	_prompt.text = PROMPT if ok else RUIN_PROMPT
	var prop := get_node_or_null("Prop") as Node3D
	if prop != null:
		prop.visible = ok
		for c: CollisionShape3D in prop.find_children("*", "CollisionShape3D", true, false):
			c.disabled = not ok
	if not ok and _rubble == null:
		_rubble = _make_rubble()
	if _rubble != null:
		_rubble.visible = not ok


func _make_rubble() -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = RUBBLE_SIZE
	var mat := StandardMaterial3D.new()
	mat.albedo_color = RUBBLE_COLOR
	box.material = mat
	var m := MeshInstance3D.new()
	m.name = "Rubble"
	m.mesh = box
	m.position.y = RUBBLE_SIZE.y * 0.5
	m.rotation = Vector3(0.08, 0.5, -0.06)  # schief, wie eingestuerzt
	add_child(m)
	return m


func _on_body_entered(body: Node3D) -> void:
	if body is GuardianController:
		guardian = body
		_prompt.visible = not is_open()


func _on_body_exited(body: Node3D) -> void:
	if body == guardian and not is_open():
		guardian = null
		_prompt.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if guardian == null:
		return
	if event.is_action_pressed("interact"):
		if is_open():
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif is_open() and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func is_open() -> bool:
	return window.is_open() and window.station == self


func open() -> void:
	if guardian == null or window.is_open() or not is_unlocked():
		return
	_on_open()
	window.open(self)
	guardian.set_controls_locked(true)
	_prompt.visible = false


func close() -> void:
	if not is_open():
		return
	window.close()
	guardian.set_controls_locked(false)
	_prompt.visible = overlaps_body(guardian)


## Unterklassen: Zustand beim Oeffnen vorbereiten.
func _on_open() -> void:
	pass


## Unterklassen: Tabs + Zeilen ins Fenster schreiben.
func fill(_w: StationWindow) -> void:
	pass


func progress() -> GuardianProgress:
	return guardian.progress if guardian else null
