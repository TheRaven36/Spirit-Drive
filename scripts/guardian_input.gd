class_name GuardianInput
extends RefCounted
## Registriert die Input-Actions zur Laufzeit (Tastatur/Maus + Xbox-Controller).
## Actions, die im Editor (Projekteinstellungen > Eingabe) angelegt wurden,
## werden nicht angefasst – dort gesetzte Bindings haben also Vorrang.
##
## Layout:
##   LMB / X ............ attack        (Jagdmesser-Slash)
##   RMB / LT ........... grapple       (straffes Seil, halten; Doppel-Tap = 2. Haken)
##                        Doppel-Tap auf einen Gegner = beide Seile am Gegner (enger Anflug)
##   W / S am Seil ...... Winde: W = Turbo-Einzug, S = starres Seil (A/D = seitlich)
##   Mausrad-Klick / R3 . hard_lock     (Ziel waehlen + Kamera-Snap-Impuls, halten = loesen)
##   Mausrad / D-Pad L-R  lock_next / lock_prev (Trefferpunkt-/Ziel-Wechsel)
##   LMB halten ......... Combat-Seil zum Ziel (Hard-Lock oder Gegner unterm
##                        Fadenkreuz = Auto-Grab) + heranziehen, loslassen = Schlag
##                        Doppelklick + halten = zweites Seil an dasselbe Ziel
##   Strg / B ........... slam          (in der Luft: senkrechter Sturz + Boden-Impact)
##   Shift / L3 ......... sprint
##   Space / A .......... jump
##   P / View ........... toggle_camera (First-/Third-Person)
##   R / Menu ........... reset
##   1 / 2 / 3 .......... field_spirit_1..3  (Spirit aus dem Roster aufs Feld)
##   Q / LB, E / RB ..... cycle_weapon_spirit_prev / _next (Waffen-Sockel wechseln)
##   Tab / + / Num+ ..... toggle_controls_overlay (Uebersicht: Tastenbelegung + Status + Live-Werte)
##   F / Y .............. interact (Homebase-Stationen oeffnen/schliessen)
##   M / D-Pad hoch ..... toggle_map (ganze Karte ein/aus; Minimap unten rechts ist immer da)
##   C / D-Pad runter ... spirit_command_next (Befehlsrat: Unterstuetzen -> Adds -> Defensiv -> Frei)

const DEADZONE := 0.2

## Jeder Eintrag: [typ, code, (achsen-richtung)]
const BINDINGS := {
	"move_forward": [["key", KEY_W], ["axis", JOY_AXIS_LEFT_Y, -1.0]],
	"move_back": [["key", KEY_S], ["axis", JOY_AXIS_LEFT_Y, 1.0]],
	"move_left": [["key", KEY_A], ["axis", JOY_AXIS_LEFT_X, -1.0]],
	"move_right": [["key", KEY_D], ["axis", JOY_AXIS_LEFT_X, 1.0]],
	"look_left": [["axis", JOY_AXIS_RIGHT_X, -1.0]],
	"look_right": [["axis", JOY_AXIS_RIGHT_X, 1.0]],
	"look_up": [["axis", JOY_AXIS_RIGHT_Y, -1.0]],
	"look_down": [["axis", JOY_AXIS_RIGHT_Y, 1.0]],
	"jump": [["key", KEY_SPACE], ["joy", JOY_BUTTON_A]],
	"sprint": [["key", KEY_SHIFT], ["joy", JOY_BUTTON_LEFT_STICK]],
	"attack": [["mouse", MOUSE_BUTTON_LEFT], ["joy", JOY_BUTTON_X]],
	"slam": [["key", KEY_CTRL], ["joy", JOY_BUTTON_B]],
	"grapple": [["mouse", MOUSE_BUTTON_RIGHT], ["axis", JOY_AXIS_TRIGGER_LEFT, 1.0]],
	"hard_lock": [["mouse", MOUSE_BUTTON_MIDDLE], ["joy", JOY_BUTTON_RIGHT_STICK]],
	"lock_next": [["mouse", MOUSE_BUTTON_WHEEL_DOWN], ["joy", JOY_BUTTON_DPAD_RIGHT]],
	"lock_prev": [["mouse", MOUSE_BUTTON_WHEEL_UP], ["joy", JOY_BUTTON_DPAD_LEFT]],
	"toggle_camera": [["key", KEY_P], ["joy", JOY_BUTTON_BACK]],
	"reset": [["key", KEY_R], ["joy", JOY_BUTTON_START]],
	"field_spirit_1": [["key", KEY_1]],
	"field_spirit_2": [["key", KEY_2]],
	"field_spirit_3": [["key", KEY_3]],
	"cycle_weapon_spirit_prev": [["key", KEY_Q], ["joy", JOY_BUTTON_LEFT_SHOULDER]],
	"cycle_weapon_spirit_next": [["key", KEY_E], ["joy", JOY_BUTTON_RIGHT_SHOULDER]],
	# "+" ueber das Tasten-Label (Layout-unabhaengig: DE-Plus-Taste) + Ziffernblock.
	"toggle_controls_overlay": [["key", KEY_TAB], ["label", KEY_PLUS], ["key", KEY_KP_ADD]],
	"interact": [["key", KEY_F], ["joy", JOY_BUTTON_Y]],
	"toggle_map": [["key", KEY_M], ["joy", JOY_BUTTON_DPAD_UP]],
	"spirit_command_next": [["key", KEY_C], ["joy", JOY_BUTTON_DPAD_DOWN]],
}


static func ensure_actions() -> void:
	for action: String in BINDINGS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, DEADZONE)
		for b: Array in BINDINGS[action]:
			InputMap.action_add_event(action, _make_event(b))


static func _make_event(b: Array) -> InputEvent:
	match b[0]:
		"key":
			var k := InputEventKey.new()
			k.physical_keycode = b[1]
			return k
		"label":
			var kl := InputEventKey.new()
			kl.keycode = b[1]
			return kl
		"mouse":
			var m := InputEventMouseButton.new()
			m.button_index = b[1]
			return m
		"joy":
			var j := InputEventJoypadButton.new()
			j.button_index = b[1]
			return j
		_:
			var a := InputEventJoypadMotion.new()
			a.axis = b[1]
			a.axis_value = b[2]
			return a
