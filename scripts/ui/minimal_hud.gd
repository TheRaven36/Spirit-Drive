class_name MinimalHUD
extends CanvasLayer
## Minimal-HUD: nur was im Spiel zaehlt – keine Erklaertexte, keine Debug-Werte.
##   Fadenkreuz ..... Haken-Klammern L / R links und rechts davon (Cooldown-Fill, Seil/Combat-Farbe)
##   Unten Mitte .... Tempo (m/s) + Windstoss-Ladungen ueber dem HP-Balken (pulsiert bei wenig Leben)
##   Unten links .... 3 Spirit-Slots (Feld = Glow-Rahmen, Waffe = Kern + Klinge), darueber der Spirit-Befehl
##   Oben links ..... Klima-Stufe (nur bei Hitze/Kaelte sichtbar)
##   Tab / "+" ...... Uebersicht ein/aus: komplette Tastenbelegung + Status + Live-Werte (Tempo, Zustand,
##                    letzter Treffer, Kamera, FPS) – alles, was vorher als Debug-Block rechts oben stand.
##
## Bindet sich nur ueber NodePaths/Signale an EINEN Guardian -> fuer Coop einfach
## pro Spieler eine Instanz (eigener Viewport/Split-Screen) mit eigenem Pfad.

@export var guardian_path: NodePath
## Leer = Guardian/SpiritRoster bzw. Guardian/Health.
@export var roster_path: NodePath
@export var health_path: NodePath

## Steuerungs-Overlay: [Beschreibung, Actions ...] – Tasten kommen live aus der InputMap.
const CONTROLS := [
	["Laufen", "move_forward", "move_left", "move_back", "move_right"],
	["Sprint / in der Luft: Windstoß", "sprint"], ["Sprung", "jump"],
	["Seil (Doppel-Tap = 2. Haken, W = Turbo, S = starr)", "grapple"],
	["Im Aufschwung loslassen = Schwung-Kick + Windstoß-Ladung", "grapple"],
	["Angriff / Gegner greifen – halten = Anflug + Auto-Schlag", "attack"],
	["Slam (in der Luft): Sturz + Boden-Impact", "slam"],
	["Ziel wählen (halten = lösen)", "hard_lock"], ["Trefferpunkt wechseln", "lock_next", "lock_prev"],
	["Spirit aufs Feld", "field_spirit_1", "field_spirit_2", "field_spirit_3"],
	["Waffen-Spirit wechseln", "cycle_weapon_spirit_prev", "cycle_weapon_spirit_next"],
	["Spirit-Befehl wechseln", "spirit_command_next"],
	["Kamera (1st / 3rd Person)", "toggle_camera"], ["Reset", "reset"], ["Station benutzen", "interact"],
	["Karte", "toggle_map"],
	["Übersicht ein/aus", "toggle_controls_overlay"],
]

@onready var hp_bar: ProgressBar = %HPBar
@onready var hook_left_ind: HookIndicator = %HookLeft
@onready var hook_right_ind: HookIndicator = %HookRight
@onready var slots: Array[SpiritSlot] = [%Slot1, %Slot2, %Slot3]
@onready var controls_overlay: Control = %ControlsOverlay
@onready var _controls_grid: GridContainer = %ControlsGrid
@onready var _speed_value: Label = %SpeedValue
@onready var _info_grid: GridContainer = %InfoGrid
@onready var _status_grid: GridContainer = %StatusGrid

## Tempo-Anzeige: ab hier faerbt sich die Zahl (m/s) ...
const SPEED_HOT := 40.0
const COL_SPEED := Color(1, 1, 1, 0.9)
const COL_SPEED_HOT := Color(1.0, 0.72, 0.3)
## Windstoss-Ladungen neben dem Tempo: voll = hell, leer = schwach.
const DASH_PIP := "◆"
const COL_DASH := Color(0.8, 0.93, 1.0, 0.95)
const COL_DASH_EMPTY := Color(1, 1, 1, 0.2)
## ... HP-Balken pulsiert unter diesem Anteil.
const LOW_HP := 0.3
const COL_HP := Color(0.95, 0.32, 0.3, 0.95)

var guardian: GuardianController
var roster: SpiritRosterComponent
var health: HealthComponent
var command_label: Label
## Linke obere Ecke der Befehls-Zeile relativ zur unteren linken Ecke (ueber den Slots).
const COMMAND_LABEL_OFFSET := Vector2(24, -92)
var climate_label: Label
var _spirit_entity: SpiritEntity
var dash_label: RichTextLabel


func _ready() -> void:
	GuardianInput.ensure_actions()
	controls_overlay.visible = false
	guardian = get_node_or_null(guardian_path) as GuardianController
	roster = _resolve(roster_path, "SpiritRoster") as SpiritRosterComponent
	health = _resolve(health_path, "Health") as HealthComponent
	if health:
		health.health_changed.connect(_on_health_changed)
		_on_health_changed(health.hp, health.max_hp)
	hp_bar.visible = health != null
	if roster:
		roster.field_spirit_changed.connect(_on_spirit_state_changed.unbind(1))
		roster.weapon_spirit_changed.connect(_on_spirit_state_changed.unbind(1))
		roster.roster_changed.connect(_on_spirit_state_changed.unbind(1))
	refresh_spirits()
	if guardian:
		guardian.hook_fired.connect(_on_hook_event)
		guardian.hook_released.connect(_on_hook_event)
	_build_controls()
	_build_squad_and_climate()
	_build_dash_label()
	(%Hint as Label).text = "[%s] schließen" % key_text(&"toggle_controls_overlay")


func _resolve(path: NodePath, child_name: String) -> Node:
	if not path.is_empty():
		return get_node_or_null(path)
	return guardian.get_node_or_null(child_name) if guardian else null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_controls_overlay") and not event.is_echo():
		toggle_controls_overlay()
		get_viewport().set_input_as_handled()


func toggle_controls_overlay() -> void:
	controls_overlay.visible = not controls_overlay.visible


func _process(_delta: float) -> void:
	if guardian:
		_sync_hook(hook_left_ind, guardian.hook_left)
		_sync_hook(hook_right_ind, guardian.hook_right)
		# Prolog: ohne Haken am Geschirr keine Haken-Klammern
		hook_left_ind.visible = guardian.has_tool("hook")
		hook_right_ind.visible = hook_left_ind.visible
		_update_speed()
		_update_dash()
	_update_low_hp()
	if controls_overlay.visible:
		_refresh_overlay()


func _build_dash_label() -> void:
	dash_label = RichTextLabel.new()
	dash_label.bbcode_enabled = true
	dash_label.fit_content = true
	dash_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	dash_label.scroll_active = false
	dash_label.custom_minimum_size = Vector2(40, 0)
	dash_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speed_value.get_parent().add_child(dash_label)


func _update_dash() -> void:
	var text := ""
	for i in guardian.air_dash_charges:
		var col := COL_DASH if i < guardian.dash_charges else COL_DASH_EMPTY
		text += "[color=#%s]%s[/color]" % [col.to_html(), DASH_PIP]
	dash_label.text = text
	dash_label.visible = guardian.has_tool("hook")


func _update_speed() -> void:
	var v := guardian.velocity.length()
	_speed_value.text = "%d" % roundi(v)
	var hot := clampf((v - SPEED_HOT) / SPEED_HOT, 0.0, 1.0)
	_speed_value.modulate = COL_SPEED.lerp(COL_SPEED_HOT, hot)
	_speed_value.modulate.a = 0.45 if v < 1.0 else 0.95


func _update_low_hp() -> void:
	if health == null:
		return
	var fill := hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
	var low := health.hp / maxf(health.max_hp, 1.0) < LOW_HP
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012) if low else 1.0
	fill.bg_color = COL_HP.lerp(Color(1, 0.85, 0.8), (1.0 - pulse) * 0.6)


## Uebersicht: Status (Spirits, Befehl, Klima) + Live-Werte des Combat-HUDs.
func _refresh_overlay() -> void:
	_fill_grid(_info_grid, DebugHUD.info_rows(guardian) if guardian else [])
	var rows: Array = []
	if roster:
		var field := roster.get_spirit(roster.active_field_spirit_index)
		var weapon := roster.get_spirit(roster.weapon_socket_spirit_index)
		rows.append(["Feld-Spirit", field.spirit_name if field else "-"])
		rows.append(["Waffe", weapon.spirit_name if weapon else "Reiner Stahl"])
	if _spirit_entity:
		rows.append(["Befehl", _spirit_entity.command_name()])
	if health:
		rows.append(["Leben", "%d / %d" % [roundi(health.hp), roundi(health.max_hp)]])
	if guardian and guardian.climate and guardian.climate.status_text() != "":
		rows.append(["Klima", guardian.climate.status_text()])
	_fill_grid(_status_grid, rows)


## Zweispaltiges Raster [Name, Wert] – Labels werden wiederverwendet, nicht jeden Frame neu gebaut.
func _fill_grid(grid: GridContainer, rows: Array) -> void:
	while grid.get_child_count() < rows.size() * 2:
		var dim := grid.get_child_count() % 2 == 0
		grid.add_child(_label("", Color(1, 1, 1, 0.55) if dim else Color.WHITE))
	for i in grid.get_child_count():
		var l := grid.get_child(i) as Label
		l.visible = i < rows.size() * 2
		if l.visible:
			l.text = str(rows[i / 2][i % 2])


# --- Bindings -------------------------------------------------------------
## Befehls-Anzeige ueber den Spirit-Slots + Klima-Zeile unter den Haken.
func _build_squad_and_climate() -> void:
	command_label = _label("", Color(1, 1, 1, 0.85))
	$Root.add_child(command_label)
	command_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	command_label.offset_left = COMMAND_LABEL_OFFSET.x
	command_label.offset_top = COMMAND_LABEL_OFFSET.y
	climate_label = _label("", Color(1, 0.75, 0.5))
	$Root/TopLeft.add_child(climate_label)
	_spirit_entity = guardian.get_node_or_null("SpiritEntity") as SpiritEntity if guardian else null
	if _spirit_entity:
		_spirit_entity.command_changed.connect(_on_command_changed.unbind(1))
	_on_command_changed()
	if guardian and guardian.climate:
		guardian.climate.stages_changed.connect(_on_climate_changed.unbind(2))
	_on_climate_changed()


func _on_command_changed() -> void:
	if command_label == null:
		return
	command_label.text = "Befehl: " + _spirit_entity.command_name() if _spirit_entity else ""
	command_label.visible = roster == null or roster.spirits.size() > 0


func _on_climate_changed() -> void:
	var climate := guardian.climate if guardian else null
	climate_label.text = climate.status_text() if climate else ""
	climate_label.modulate = Color(0.6, 0.85, 1.0) if climate and climate.cold_stage > 0 else Color.WHITE
	climate_label.visible = climate_label.text != ""


func _on_health_changed(hp: float, max_hp: float) -> void:
	hp_bar.max_value = max_hp
	hp_bar.value = hp


func _on_hook_event(hook: GrappleHook) -> void:
	_sync_hook(hook_left_ind if hook.kind == GrappleHook.Kind.HIP_LEFT else hook_right_ind, hook)


func _sync_hook(ind: HookIndicator, hook: GrappleHook) -> void:
	ind.active = hook.active
	ind.combat = hook.combat
	ind.ratio = hook.ready_ratio()


func _on_spirit_state_changed() -> void:
	refresh_spirits()
	_on_command_changed()


func refresh_spirits() -> void:
	for i in slots.size():
		var s := slots[i]
		s.spirit = roster.get_spirit(i) if roster else null
		s.is_field = roster != null and i == roster.active_field_spirit_index
		s.is_weapon = roster != null and i == roster.weapon_socket_spirit_index


# --- Steuerungs-Overlay ---------------------------------------------------
func _build_controls() -> void:
	for c in _controls_grid.get_children():
		c.queue_free()
	for row: Array in CONTROLS:
		var keys: PackedStringArray = []
		for i in range(1, row.size()):
			keys.append(key_text(row[i]))
		_controls_grid.add_child(_label(" / ".join(keys), Color(1, 1, 1, 1)))
		_controls_grid.add_child(_label(row[0], Color(1, 1, 1, 0.7)))


## Kurznamen fuer lange Engine-Bezeichnungen.
const SHORT_NAMES := {
	"Left Mouse Button": "LMB", "Right Mouse Button": "RMB", "Middle Mouse Button": "MMB",
	"Mouse Wheel Up": "Rad ↑", "Mouse Wheel Down": "Rad ↓", "Plus": "+", "Kp Add": "Num+",
}


## Lesbare Tastennamen aller Tastatur/Maus-Belegungen einer Action ("+ / Num+").
static func key_text(action: StringName) -> String:
	if not InputMap.has_action(action):
		return "-"
	var names: PackedStringArray = []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey or ev is InputEventMouseButton:
			var t: String = ev.as_text().replace(" (Physical)", "").replace(" - Physical", "")
			names.append(SHORT_NAMES.get(t, t))
	return " / ".join(names) if not names.is_empty() else "-"


func _label(text: String, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", col)
	return l
