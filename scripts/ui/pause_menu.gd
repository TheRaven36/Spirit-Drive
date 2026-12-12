class_name PauseMenu
extends CanvasLayer
## Escape-Menue: ESC pausiert (get_tree().paused), Maus frei. Laeuft selbst mit PROCESS_MODE_ALWAYS.
##   Weiterspielen · Spiel speichern · Spiel laden · Neuer Versuch (Prolog-Ende) · Beenden
## Speichern/Laden zeigen die Slots mit Metadaten (Zeitstempel, Schmied-Stufe, Feuer-Spirit, Vorrat).
## Den Zustand liefert die Slice-Szene (slice_path: capture_state), die Dateien schreibt SaveManager.
## Ist ein Stations-Fenster offen (Guardian gesperrt), gehoert ESC der Station.

enum View { HIDDEN, MAIN, SAVE, LOAD }

@export var slice_path: NodePath
@export var guardian_path: NodePath

const PANEL_COLOR := Color(0.05, 0.06, 0.08, 0.94)
const ACCENT := Color("#facc15")
const DIM := Color(0.02, 0.03, 0.05, 0.55)

var view: View = View.HIDDEN

var _slice: Node
var _guardian: GuardianController
var _title: Label
var _list: VBoxContainer
var _feedback: Label


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_slice = get_node_or_null(slice_path)
	_guardian = get_node_or_null(guardian_path) as GuardianController
	_build()
	visible = false


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = Color(ACCENT, 0.5)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(520, 0)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	_title = _label("", 26, ACCENT)
	box.add_child(_title)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	box.add_child(_list)
	_feedback = _label("", 15, Color(0.6, 1.0, 0.7))
	box.add_child(_feedback)


func _label(text: String, font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	return l


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 40
	b.pressed.connect(action)
	_list.add_child(b)
	return b


## Fokus fuer Controller/Tastatur – erst im naechsten Frame, falls die Ansicht nicht sofort wechselt.
func _focus_later(b: Button) -> void:
	(func() -> void:
		if b.is_inside_tree():
			b.grab_focus()).call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or event.is_echo():
		return
	if view == View.HIDDEN and _guardian and _guardian.controls_locked:
		return  # Stations-Fenster schliesst selbst
	get_viewport().set_input_as_handled()
	match view:
		View.HIDDEN:
			open()
		View.MAIN:
			resume()
		_:
			_show(View.MAIN)


func is_open() -> bool:
	return view != View.HIDDEN


func open() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true
	_feedback.text = ""
	_show(View.MAIN)


func resume() -> void:
	view = View.HIDDEN
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _show(v: View) -> void:
	view = v
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	match v:
		View.MAIN:
			_title.text = "PAUSE"
			_focus_later(_button("Weiterspielen", resume))
			_button("Spiel speichern", _show.bind(View.SAVE))
			_button("Spiel laden", _show.bind(View.LOAD))
			_button("Neuer Versuch (Reset auf Prolog-Ende)", new_attempt)
			_button("Beenden", get_tree().quit)
		View.SAVE, View.LOAD:
			_title.text = "SPIEL SPEICHERN" if v == View.SAVE else "SPIEL LADEN"
			for slot in range(1, SaveManager.SLOT_COUNT + 1):
				var b := _button(slot_summary(slot), _on_slot.bind(slot))
				b.disabled = v == View.LOAD and not SaveManager.has_save(slot)
			_button("Zurueck", _show.bind(View.MAIN))


## "Slot 2 – 2026-12-12 14:30 · Schmied 1 · Feuer-Spirit Ja · Erz 4 Holz 2 Glut 1" bzw. "Leer".
static func slot_summary(slot: int) -> String:
	var d := SaveManager.read_slot(slot)
	if d.is_empty():
		return "Slot %d  –  Leer" % slot
	var inv: Dictionary = d.get("inventory", {})
	return "Slot %d  –  %s\nSchmied Stufe %d  ·  Feuer-Spirit %s  ·  Erz %d  Holz %d  Glut %d" % [
		slot, d.get("timestamp", "?"), int(d.get("base", {}).get("blacksmith_level", 0)),
		"Ja" if d.get("spirits", {}).get("fire_spirit_unlocked", false) else "Nein",
		int(inv.get("erz_splitter", 0)), int(inv.get("altes_holz", 0)), int(inv.get("glut_essenz", 0)),
	]


func _on_slot(slot: int) -> void:
	if view == View.SAVE:
		save_to(slot)
	else:
		SaveManager.load_slot(slot)


func save_to(slot: int) -> bool:
	var ok: bool = _slice != null and SaveManager.save_slot(slot, _slice.capture_state())
	_show(View.SAVE)
	_feedback.text = "Spielstand gespeichert  (Slot %d)" % slot if ok else "Speichern fehlgeschlagen"
	return ok


func new_attempt() -> void:
	SaveManager.new_attempt()
