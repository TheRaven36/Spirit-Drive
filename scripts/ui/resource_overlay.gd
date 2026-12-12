class_name ResourceOverlay
extends CanvasLayer
## Kompaktes Slice-HUD (unten rechts): Materialien, Ausruestungs-Stufen, Glut-Burst-Abklingzeit.
## Dazu kurze Einblendungen: "+3 Erzsplitter" beim Sammeln (Farbe des Materials), zentrale
## Meldung bei Ereignissen (show_message) und ein roter Rand-Blitz bei Schaden.
## Kein Inventar-Fenster – alles liest sich im Vorbeiflug.

@export var guardian_path: NodePath

const MATERIAL_COLORS := {
	"erz_splitter": Color("#cbd5e1"), "altes_holz": Color("#b08257"), "glut_essenz": Color("#f97316"),
}
const GEAR_SHORT := {"knife": "Messer", "grapple": "Haken", "armor": "Ruestung"}
const TOAST_TIME := 1.6
const MESSAGE_TIME := 4.0
const HURT_FLASH := 0.35
const PANEL_COLOR := Color(0.04, 0.05, 0.07, 0.65)

var guardian: GuardianController
var _counts := {}
var _gear: Label
var _burst: Label
var _toasts: VBoxContainer
var _message: Label
var _hurt: ColorRect
var _companion: FireSpiritCompanion
var _message_tween: Tween


func _ready() -> void:
	layer = 2
	guardian = get_node_or_null(guardian_path) as GuardianController
	_build()
	if guardian == null:
		return
	_companion = guardian.get_node_or_null("FireSpirit") as FireSpiritCompanion
	guardian.progress.changed.connect(refresh)
	guardian.progress.material_added.connect(_on_material_added)
	if guardian.health:
		guardian.health.damaged.connect(_on_damaged.unbind(1))
	refresh()


func _build() -> void:
	_hurt = ColorRect.new()
	_hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt.color = Color(0.94, 0.27, 0.27, 0.0)
	add_child(_hurt)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_corner_radius_all(4)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = -16
	panel.offset_bottom = -16
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	for id: String in GuardianProgress.BASE_MATERIALS:
		_counts[id] = _label("", 16, MATERIAL_COLORS[id])
		box.add_child(_counts[id])
	_gear = _label("", 13, Color(1, 1, 1, 0.75))
	box.add_child(_gear)
	_burst = _label("", 13, FireSpiritCompanion.GOLD_COLOR)
	box.add_child(_burst)
	_toasts = VBoxContainer.new()
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toasts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toasts.offset_bottom = -120
	add_child(_toasts)
	_message = _label("", 22, Color("#facc15"))
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_message.offset_top = 90
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.modulate.a = 0.0
	add_child(_message)


func _label(text: String, font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	return l


func refresh() -> void:
	var p := guardian.progress
	for id: String in _counts:
		(_counts[id] as Label).text = "%s  %d" % [p.material_name(id), p.materials.get(id, 0)]
	var parts: PackedStringArray = []
	for slot: String in GuardianProgress.GEAR_SLOTS:
		parts.append("%s Lv%d" % [GEAR_SHORT[slot], p.gear_levels[slot]])
	_gear.text = "  ·  ".join(parts)


func _process(_delta: float) -> void:
	if _companion == null or not _companion.unlocked:
		_burst.visible = false
		return
	_burst.visible = true
	var key := MinimalHUD.key_text("spirit_burst")
	_burst.text = "[%s] Glut-Burst  bereit" % key if _companion.is_burst_ready() \
			else "[%s] Glut-Burst  %.1f s" % [key, _companion.cooldown_left]


func _on_material_added(id: String, amount: int) -> void:
	var l := _label("+%d %s" % [amount, guardian.progress.material_name(id)], 20, MATERIAL_COLORS.get(id, Color.WHITE))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toasts.add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(TOAST_TIME * 0.6)
	tw.tween_property(l, "modulate:a", 0.0, TOAST_TIME * 0.4)
	tw.tween_callback(l.queue_free)


## Zentrale Meldung (Statue erweckt, Schmiede gebaut, Spielstand geladen ...).
func show_message(text: String) -> void:
	_message.text = text
	_message.modulate.a = 1.0
	if _message_tween:
		_message_tween.kill()  # neue Meldung startet ihre eigene Anzeigedauer
	_message_tween = _message.create_tween()
	_message_tween.tween_interval(MESSAGE_TIME * 0.75)
	_message_tween.tween_property(_message, "modulate:a", 0.0, MESSAGE_TIME * 0.25)


func message_text() -> String:
	return _message.text


func _on_damaged() -> void:
	_hurt.color.a = 0.35
	var tw := _hurt.create_tween()
	tw.tween_property(_hurt, "color:a", 0.0, HURT_FLASH)
