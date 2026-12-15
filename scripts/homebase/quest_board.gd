class_name QuestBoard
extends InteractionStation
## Quest-Tafel der Homebase (ersetzt das schlichte Overlay) – gleiche Interaktion wie alle
## Stationen ([F] oeffnen, F/ESC schliessen), aber mit Welt-Praesentation:
##   1. Kamera faehrt in CAMERA_TIME (1,5 s) von der aktuellen Spieler-Kamera vor die Tafel.
##   2. Die beiden Fluegeltueren vorne schwingen in DOOR_TIME (0,5 s) auf.
##   3. Die Quest-Zettel ploppen knapp versetzt auf (CARD_POP / CARD_STAGGER).
## Jederzeit abbrechbar: F/ESC faehrt die Kamera in RETURN_TIME zurueck, Tueren schliessen.
## Daten: QuestLog des Guardians. Abgabebereit = Haken + Gold-Schrift.

enum Phase { IDLE, CAMERA, DOORS, SHOWN, RETURN }

const CAMERA_TIME := 1.5
const DOOR_TIME := 0.5
const RETURN_TIME := 0.35
const CARD_POP := 0.12
const CARD_STAGGER := 0.05
const DOOR_OPEN_DEG := 110.0
const VIEW_DISTANCE := 2.9
const VIEW_FOV := 50.0
const BOARD_SIZE := Vector2(3.2, 2.2)
const BOARD_HEIGHT := 2.2
const TRIGGER_RADIUS := 3.0
const GOLD := Color(1.0, 0.8, 0.3)
const INK := Color(0.9, 0.88, 0.82)
const DIM := Color(0.6, 0.6, 0.6, 0.7)
const CARD_COLOR := Color(0.12, 0.1, 0.09, 0.92)
const CARD_SIZE := Vector2(250, 150)

var phase := Phase.IDLE
var doors: Array[Node3D] = []

var _cam: Camera3D
var _tween: Tween
var _ui: CanvasLayer
var _cards: HBoxContainer


func _ready() -> void:
	super()
	_build_trigger()
	_build_board()
	_build_ui()


func _build_trigger() -> void:
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = TRIGGER_RADIUS
	cyl.height = 4.0
	cs.shape = cyl
	cs.position = Vector3(0, 2, 1.5)
	add_child(cs)


## Tafel (Rahmen + Brett) mit zwei Fluegeltueren vorne (+Z), Scharniere aussen.
func _build_board() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.22, 0.16, 0.12)
	var back := StandardMaterial3D.new()
	back.albedo_color = Color(0.35, 0.3, 0.24)
	var body := StaticBody3D.new()
	add_child(body)
	_mesh(body, Vector3(BOARD_SIZE.x + 0.4, BOARD_SIZE.y + 0.4, 0.25), Vector3(0, BOARD_HEIGHT, -0.1), wood)
	_mesh(body, Vector3(BOARD_SIZE.x, BOARD_SIZE.y, 0.05), Vector3(0, BOARD_HEIGHT, 0.04), back)
	for x in [-1.0, 1.0]:
		_mesh(body, Vector3(0.25, BOARD_HEIGHT + 1.2, 0.25), Vector3(x * (BOARD_SIZE.x * 0.5 + 0.3), (BOARD_HEIGHT + 1.2) * 0.5, -0.1), wood)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(BOARD_SIZE.x + 1.0, BOARD_HEIGHT + 1.2, 0.4)
	shape.shape = box
	shape.position = Vector3(0, (BOARD_HEIGHT + 1.2) * 0.5, -0.1)
	body.add_child(shape)
	for side in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.name = "DoorL" if side < 0 else "DoorR"
		hinge.position = Vector3(side * BOARD_SIZE.x * 0.5, BOARD_HEIGHT, 0.12)
		add_child(hinge)
		_mesh(hinge, Vector3(BOARD_SIZE.x * 0.5, BOARD_SIZE.y, 0.08), Vector3(-side * BOARD_SIZE.x * 0.25, 0, 0), wood)
		doors.append(hinge)


func _mesh(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 5
	_ui.visible = false
	add_child(_ui)
	_cards = HBoxContainer.new()
	_cards.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_cards.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_cards.grow_vertical = Control.GROW_DIRECTION_BOTH
	_cards.add_theme_constant_override("separation", 18)
	_ui.add_child(_cards)


# --- Ablauf ------------------------------------------------------------------
func is_open() -> bool:
	return phase != Phase.IDLE and phase != Phase.RETURN


func open() -> void:
	if guardian == null or is_open() or guardian.quest_log == null:
		return
	guardian.set_controls_locked(true)
	_prompt.visible = false
	if not guardian.quest_log.changed.is_connected(_refresh):
		guardian.quest_log.changed.connect(_refresh)
	var from := guardian.camera
	if _cam == null:
		_cam = Camera3D.new()
		_cam.top_level = true
		add_child(_cam)
	_cam.global_transform = from.global_transform
	_cam.fov = from.fov
	_cam.current = true
	_restart_tween()
	phase = Phase.CAMERA
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_cam, "global_transform", view_transform(), CAMERA_TIME)
	_tween.parallel().tween_property(_cam, "fov", VIEW_FOV, CAMERA_TIME)
	_tween.tween_callback(func() -> void: phase = Phase.DOORS)
	_tween_doors(DOOR_OPEN_DEG, DOOR_TIME)
	_tween.tween_callback(_show_cards)


## Abbruch in jeder Phase: Karten weg, Tueren zu, Kamera faehrt zurueck zum Spieler.
func close() -> void:
	if not is_open():
		return
	phase = Phase.RETURN
	_ui.visible = false
	_restart_tween()
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_cam, "global_transform", guardian.camera.global_transform, RETURN_TIME)
	_tween.parallel().tween_property(_cam, "fov", guardian.camera.fov, RETURN_TIME)
	_tween_doors(0.0, RETURN_TIME, true)
	_tween.tween_callback(_finish_close)


func _finish_close() -> void:
	phase = Phase.IDLE
	guardian.camera.current = true
	guardian.set_controls_locked(false)
	_prompt.visible = overlaps_body(guardian)


func _restart_tween() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()


func _tween_doors(deg: float, time: float, parallel := false) -> void:
	for i in doors.size():
		var side := -1.0 if i == 0 else 1.0
		var t := _tween.parallel() if parallel or i > 0 else _tween
		t.tween_property(doors[i], "rotation:y", deg_to_rad(deg) * side, time) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Kamera-Ziel: mittig vor der Tafel, Blick aufs Brett.
func view_transform() -> Transform3D:
	var center := global_transform * Vector3(0, BOARD_HEIGHT, 0)
	var eye := global_transform * Vector3(0, BOARD_HEIGHT, VIEW_DISTANCE)
	return Transform3D(Basis.IDENTITY, eye).looking_at(center, Vector3.UP)


# --- Quest-Zettel --------------------------------------------------------------
func _show_cards() -> void:
	phase = Phase.SHOWN
	_refresh()
	_ui.visible = true
	var i := 0
	for card: Control in _cards.get_children():
		card.pivot_offset = CARD_SIZE * 0.5
		card.scale = Vector2.ONE * 0.6
		card.modulate.a = 0.0
		var tw := card.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(CARD_STAGGER * i)
		tw.tween_property(card, "scale", Vector2.ONE, CARD_POP)
		tw.parallel().tween_property(card, "modulate:a", 1.0, CARD_POP)
		i += 1


func _refresh() -> void:
	if phase != Phase.SHOWN or guardian == null:
		return
	for c in _cards.get_children():
		_cards.remove_child(c)
		c.queue_free()
	for id: String in QuestLog.QUESTS:
		_cards.add_child(_card(id))


## Ein Zettel: Titel (Gold + Haken, wenn abgabebereit), Text, Fortschritt, Aktion.
func _card(id: String) -> Control:
	var ql := guardian.quest_log
	var q: Dictionary = QuestLog.QUESTS[id]
	var is_ready := ql.is_ready(id)
	var done := ql.done.has(id)
	var panel := PanelContainer.new()
	panel.name = id
	panel.custom_minimum_size = CARD_SIZE
	var style := StyleBoxFlat.new()
	style.bg_color = CARD_COLOR
	style.border_color = GOLD if is_ready else Color(0.3, 0.27, 0.22)
	style.set_border_width_all(2)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	if is_ready or done:
		head.add_child(_check_mark(GOLD if is_ready else DIM))
	head.add_child(_label(q.title, 15, GOLD if is_ready else (DIM if done else INK)))
	var text := _label(q.text, 12, DIM if done else INK)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD
	text.custom_minimum_size.x = CARD_SIZE.x - 20
	box.add_child(text)
	box.add_child(_label("%d / %d" % [ql.count_of(id), q.count], 13, GOLD if is_ready else INK))
	box.add_child(_action(id, is_ready, done))
	return panel


func _action(id: String, is_ready: bool, done: bool) -> Button:
	var b := Button.new()
	var ql := guardian.quest_log
	if done:
		b.text = "Erledigt"
		b.disabled = true
	elif is_ready:
		b.text = "Abgeben"
		b.add_theme_color_override("font_color", GOLD)
		b.pressed.connect(func() -> void: ql.turn_in(id))
	elif ql.is_active(id):
		b.text = "Angenommen"
		b.disabled = true
	else:
		b.text = "Annehmen"
		b.pressed.connect(func() -> void: ql.accept(id))
	return b


## Haken als Zeichnung (die Standard-Schrift hat kein Haken-Glyph).
func _check_mark(color: Color) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(18, 18)
	c.draw.connect(func() -> void:
		c.draw_polyline(PackedVector2Array([Vector2(2, 9), Vector2(7, 15), Vector2(16, 3)]), color, 3.0))
	return c


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l
