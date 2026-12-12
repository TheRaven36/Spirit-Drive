class_name StoryHUD
extends CanvasLayer
## Welt-HUD oben mittig: Tag-/Nacht-Uhr (DayClock), darunter der aktuelle Auftrag – solange das
## Prolog-Areal (Gruppe "prologue") laeuft, dessen aktuelles Ziel.
## Beim Start laeuft einmal der Prolog (Erwachen): ein paar Zeilen blenden nacheinander ein und aus.
## Sperrt keine Steuerung und schluckt keine Eingaben.

const PROLOG := [
	"... Stille. Nur Wind ueber Gras und Stein.",
	"Du weisst nicht, wie du hierher gekommen bist.",
	"Irgendwo im Norden ragt eine alte Ruine auf.",
]
const LINE_FADE := 0.8
const LINE_HOLD := 2.6
const TRACKER_COLOR := Color(1, 1, 1, 0.85)

@export var quest_log_path: NodePath
@export var cycle_path: NodePath

var clock: DayClock
var tracker: Label
var prolog_label: Label

var _prologue: Prologue

@onready var _quests := get_node_or_null(quest_log_path) as QuestLog


func _ready() -> void:
	layer = 2
	clock = DayClock.new()
	clock.cycle = get_node_or_null(cycle_path) as DayNightCycle
	clock.set_anchors_preset(Control.PRESET_CENTER_TOP)
	clock.position = Vector2(-DayClock.SIZE.x * 0.5, 8)
	add_child(clock)
	tracker = _label(16, TRACKER_COLOR)
	tracker.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tracker.position = Vector2(-300, DayClock.SIZE.y + 12)
	tracker.size = Vector2(600, 24)
	add_child(tracker)
	prolog_label = _label(26, Color.WHITE)
	prolog_label.modulate.a = 0.0
	prolog_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prolog_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(prolog_label)
	if _quests != null:
		_quests.quest_changed.connect(_refresh_tracker.unbind(2))
	_prologue = get_tree().get_first_node_in_group("prologue") as Prologue
	if _prologue != null:
		_prologue.step_changed.connect(_refresh_tracker.unbind(1))
		_prologue.tree_exited.connect(_refresh_tracker)
	_refresh_tracker()
	_play_prolog()


## Aktiver Auftrag (Hauptauftrag zuerst).
func _refresh_tracker() -> void:
	tracker.text = ""
	if is_instance_valid(_prologue) and _prologue.is_inside_tree():
		tracker.text = "Prolog: " + _prologue.objective()
		return
	if _quests == null:
		return
	var active := _quests.active_quests()
	active.sort_custom(func(a: String, b: String) -> bool:
		return QuestLog.QUESTS[a].kind < QuestLog.QUESTS[b].kind)
	if not active.is_empty():
		var q: Dictionary = QuestLog.QUESTS[active[0]]
		tracker.text = "Auftrag: %s – %s" % [q.name, q.text]


func _play_prolog() -> void:
	var tw := create_tween()
	for line: String in PROLOG:
		tw.tween_callback(func() -> void: prolog_label.text = line)
		tw.tween_property(prolog_label, "modulate:a", 1.0, LINE_FADE).from(0.0)
		tw.tween_interval(LINE_HOLD)
		tw.tween_property(prolog_label, "modulate:a", 0.0, LINE_FADE)


func _label(font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	return l
