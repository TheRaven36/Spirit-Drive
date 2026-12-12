class_name SaveManager
extends RefCounted
## Speicher-/Ladesystem: JSON-Slots unter user://saves/slot_N.json. Rein statisch (kein Autoload):
## static var ueberlebt den Szenen-Wechsel, und Headless-Tests (--script) kennen die Klasse sofort.
## Kennt nur Dateien – den Spielzustand liefert und uebernimmt die Szene
## (VerticalSlice.capture_state / apply_state).
## Laden und "Neuer Versuch" laden die Szene frisch neu (Gegner, Pickups, Stationen im
## Ausgangszustand); der zu ladende Zustand wartet solange in pending_state.

const SLOT_COUNT := 3
const SAVE_VERSION := 1

## Ablage der Slots (Tests leiten auf ein eigenes Verzeichnis um).
static var save_dir := "user://saves/"
## Zustand fuer die naechste frisch geladene Szene ({} = Neustart auf Prolog-Ende).
static var pending_state: Dictionary = {}


static func slot_path(slot: int) -> String:
	return save_dir + "slot_%d.json" % slot


static func has_save(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))


## Zustand + Version + Zeitstempel als JSON schreiben. Schluessel-Reihenfolge bleibt erhalten.
static func save_slot(slot: int, state: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(save_dir)
	var data := {
		"save_version": SAVE_VERSION,
		"timestamp": Time.get_datetime_string_from_system(false, true),
	}
	data.merge(state.duplicate(true))
	var f := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if f == null:
		push_warning("Speichern fehlgeschlagen: %s" % slot_path(slot))
		return false
	f.store_string(JSON.stringify(data, "\t", false))
	return true


## Slot lesen ({} = leer, kaputt oder aus einer neueren Version).
static func read_slot(slot: int) -> Dictionary:
	if not has_save(slot):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(slot_path(slot)))
	if not parsed is Dictionary or int(parsed.get("save_version", 0)) > SAVE_VERSION:
		return {}
	return parsed


## Slot laden: Szene neu, danach wendet sie den Zustand an.
static func load_slot(slot: int) -> bool:
	var data := read_slot(slot)
	if data.is_empty():
		return false
	pending_state = data
	_reload()
	return true


## Neuer Versuch: frischer Ausgangszustand (direkt nach dem Prolog).
static func new_attempt() -> void:
	pending_state = {}
	_reload()


## Die neue Szene holt sich den wartenden Zustand genau einmal ab.
static func take_pending() -> Dictionary:
	var d := pending_state
	pending_state = {}
	return d


static func _reload() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	tree.paused = false
	tree.reload_current_scene()
