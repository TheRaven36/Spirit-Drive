class_name StoryHUD
extends CanvasLayer
## Welt-HUD oben rechts: kompakte Tag-/Nacht-Uhr (DayClock), darunter der aktuelle Auftrag (rechtsbuendig,
## wie ein Ziel-Tracker) – solange das Prolog-Areal (Gruppe "prologue") laeuft, dessen aktuelles Ziel.
## Beim Start laeuft einmal der Prolog (Erwachen): ein paar Zeilen blenden nacheinander ein und aus.
## Darunter: Zustand des Liefer-Auftrags (z. B. "Stein 2/3 · Holz 1/1 ✓"); abgabebereite Auftraege rutschen
## nach vorn und leuchten gold. Beute-Meldungen "+1 Stein (11)": gleiche Gegenstaende kurz hintereinander
## aktualisieren dieselbe Zeile, jede Zeile blendet nach LOOT_HOLD aus.
## Tod des Guardians: kurze Zeile in der Bildmitte ("Du bist gefallen ...").
## Sperrt keine Steuerung und schluckt keine Eingaben.

const PROLOG := [
	"... Stille. Nur Wind ueber Gras und Stein.",
	"Du weisst nicht, wie du hierher gekommen bist.",
	"Irgendwo im Norden ragt eine alte Ruine auf.",
]
const DEATH_LINE := "Du bist gefallen ... das Licht holt dich zurueck."
const LINE_FADE := 0.8
const LINE_HOLD := 2.6
const TRACKER_COLOR := Color(1, 1, 1, 0.85)
const READY_COLOR := Color(1.0, 0.82, 0.3)
const STATUS_COLOR := Color(1, 1, 1, 0.65)
## Beute-Meldung: Standzeit vor dem Ausblenden, Ausblenddauer (s), hoechstens so viele Zeilen.
const LOOT_HOLD := 3.0
const LOOT_FADE := 0.6
const LOOT_MAX := 5
const LOOT_COLOR := Color(0.85, 0.95, 1.0)
## Abstand zum Bildrand oben rechts und Breite des Auftrags-Trackers (px).
const MARGIN := 16.0
const TRACKER_WIDTH := 380.0
## Erzaehl-Zeilen sitzen so weit ueber der Bildmitte (px).
const PROLOG_RAISE := 150.0

@export var quest_log_path: NodePath
@export var cycle_path: NodePath

var clock: DayClock
var tracker: Label
var tracker_status: Label
var loot_box: VBoxContainer
## Gegenstand-ID -> {label, gained, tween} der sichtbaren Beute-Meldungen.
var _loot := {}
var _progress: GuardianProgress
var prolog_label: Label

var _prologue: Prologue

@onready var _quests := get_node_or_null(quest_log_path) as QuestLog


func _ready() -> void:
	layer = 2
	clock = DayClock.new()
	clock.cycle = get_node_or_null(cycle_path) as DayNightCycle
	clock.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	clock.position = Vector2(-DayClock.SIZE.x - MARGIN, MARGIN)
	add_child(clock)
	tracker = _label(14, TRACKER_COLOR)
	tracker.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tracker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_outline(tracker)
	tracker.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tracker.position = Vector2(-TRACKER_WIDTH - MARGIN, MARGIN + DayClock.SIZE.y + 8)
	tracker.size = Vector2(TRACKER_WIDTH, 24)
	add_child(tracker)
	tracker_status = _label(13, STATUS_COLOR)
	tracker_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_outline(tracker_status)
	tracker_status.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tracker_status.position = Vector2(-TRACKER_WIDTH - MARGIN, 0)
	tracker_status.size = Vector2(TRACKER_WIDTH, 20)
	add_child(tracker_status)
	loot_box = VBoxContainer.new()
	loot_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	loot_box.position = Vector2(-TRACKER_WIDTH - MARGIN, 0)
	loot_box.size = Vector2(TRACKER_WIDTH, 0)
	loot_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	loot_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(loot_box)
	prolog_label = _label(26, Color.WHITE)
	prolog_label.modulate.a = 0.0
	prolog_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prolog_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prolog_label.position.y -= PROLOG_RAISE  # ueber dem Fadenkreuz, nicht darauf
	prolog_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	prolog_label.add_theme_constant_override("outline_size", 6)
	add_child(prolog_label)
	if _quests != null:
		_quests.quest_changed.connect(_refresh_tracker.unbind(2))
	_prologue = get_tree().get_first_node_in_group("prologue") as Prologue
	if _prologue != null:
		_prologue.step_changed.connect(_refresh_tracker.unbind(1))
		_prologue.tree_exited.connect(_refresh_tracker)
	_play_prolog()
	var g := get_tree().get_first_node_in_group("guardian") as GuardianController
	if g != null:
		g.died.connect(show_line.bind(DEATH_LINE))
		_progress = g.progress
	if _progress != null:
		_progress.item_added.connect(show_loot)
		_progress.changed.connect(_refresh_tracker)
	_refresh_tracker()


## Beute-Meldung "+n Name (Bestand)": gleicher Gegenstand -> bestehende Zeile hochzaehlen + Standzeit neu.
func show_loot(id: String) -> void:
	var e: Dictionary = _loot.get(id, {})
	if e.is_empty():
		if loot_box.get_child_count() >= LOOT_MAX:
			_drop_loot(loot_box.get_child(0).get_meta("item"))
		var l := _label(15, LOOT_COLOR)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_outline(l)
		l.set_meta("item", id)
		loot_box.add_child(l)
		e = {"label": l, "gained": 0, "tween": null}
		_loot[id] = e
	e.gained += 1
	var label: Label = e.label
	label.text = "+%d %s (%d)" % [e.gained, _progress.item_name(id), _progress.count(id)]
	label.modulate.a = 1.0
	if e.tween != null:
		(e.tween as Tween).kill()
	var tw := label.create_tween()
	tw.tween_interval(LOOT_HOLD)
	tw.tween_property(label, "modulate:a", 0.0, LOOT_FADE)
	tw.tween_callback(_drop_loot.bind(id))
	e.tween = tw


func _drop_loot(id: String) -> void:
	var e: Dictionary = _loot.get(id, {})
	if e.is_empty():
		return
	_loot.erase(id)
	(e.label as Label).queue_free()


## Einzelne Erzaehl-Zeile ueber dem Fadenkreuz einblenden, halten, ausblenden.
func show_line(text: String) -> void:
	var tw := create_tween()
	tw.tween_callback(func() -> void: prolog_label.text = text)
	tw.tween_property(prolog_label, "modulate:a", 1.0, LINE_FADE * 0.5).from(0.0)
	tw.tween_interval(LINE_HOLD)
	tw.tween_property(prolog_label, "modulate:a", 0.0, LINE_FADE)


## Aktiver Auftrag: abgabebereite zuerst (gold), sonst Hauptauftrag vor Nebenauftrag.
func _refresh_tracker() -> void:
	tracker.text = ""
	tracker_status.text = ""
	tracker.add_theme_color_override("font_color", TRACKER_COLOR)
	if is_instance_valid(_prologue) and _prologue.is_inside_tree():
		tracker.text = "Prolog: " + _prologue.objective()
		_layout_tracker()
		return
	if _quests == null:
		return
	var active := _quests.active_quests()
	active.sort_custom(func(a: String, b: String) -> bool:
		if _is_ready(a) != _is_ready(b):
			return _is_ready(a)
		return QuestLog.QUESTS[a].kind < QuestLog.QUESTS[b].kind)
	if not active.is_empty():
		var q: Dictionary = QuestLog.QUESTS[active[0]]
		tracker.text = "Auftrag: %s – %s" % [q.name, q.text]
		tracker_status.text = _deliver_text(q)
		if _is_ready(active[0]):
			tracker.add_theme_color_override("font_color", READY_COLOR)
			tracker_status.text = "✓ Abgabebereit  ·  " + tracker_status.text
	tracker_status.add_theme_color_override("font_color",
			READY_COLOR if not active.is_empty() and _is_ready(active[0]) else STATUS_COLOR)
	_layout_tracker()


func _is_ready(id: String) -> bool:
	return _progress != null and _quests.can_turn_in(id, _progress)


## "Stein 2/3 · Holz 1/1 ✓" (vorhanden/benoetigt, Haken pro erfuellter Bedingung).
func _deliver_text(q: Dictionary) -> String:
	if not q.has("deliver") or _progress == null:
		return ""
	var parts: PackedStringArray = []
	for m: String in q.deliver:
		var have := _progress.count(m)
		var need: int = q.deliver[m]
		parts.append("%s %d/%d%s" % [_progress.item_name(m), mini(have, need), need, " ✓" if have >= need else ""])
	return "  ·  ".join(parts)


## Status-Zeile und Beute-Meldungen direkt unter den (ggf. umgebrochenen) Auftragstext.
## Nur die Hoehe setzen: x haengt am rechten Anker (beim Erzeugen festgelegt).
func _layout_tracker() -> void:
	var y := tracker.position.y + tracker.get_minimum_size().y + 2.0
	tracker_status.position.y = y
	y += (tracker_status.get_minimum_size().y + 6.0) if tracker_status.text != "" else 0.0
	loot_box.position.y = y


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


## Dunkle Kontur, damit die Zeilen oben rechts auch vor hellem Himmel lesbar bleiben.
func _outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("outline_size", 4)
