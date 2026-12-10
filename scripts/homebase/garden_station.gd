class_name GardenStation
extends InteractionStation
## Garten mit Gaertner: Beete bepflanzen, duengen, ernten. Der Gaertner sagt in-world, wie weit
## die Pflanzen sind. Zustand: Garden (Welt-Knoten); hier nur Anzeige + Pflanzen-Modelle
## Prop/Bed<n>/Plant, deren Hoehe dem Wachstumsstadium folgt.

## Pflanzen-Hoehe je Stadium (EMPTY, SEEDED, SPROUT, GROWING, RIPE).
const PLANT_SCALE := [0.0, 0.12, 0.4, 0.75, 1.0]
const RIPE_COLOR := Color(0.95, 0.75, 0.3)
const GROW_COLOR := Color(0.35, 0.75, 0.3)
const STAGE_NAMES := ["leer", "eingesetzt", "keimt", "waechst", "reif"]

var _garden: Garden


func _ready() -> void:
	super()
	_garden = get_tree().get_first_node_in_group("garden") as Garden
	for plant: MeshInstance3D in find_children("Plant", "MeshInstance3D", true, false):
		plant.material_override = StandardMaterial3D.new()  # je Pflanze eigene Farbe


func garden() -> Garden:
	return _garden


func fill(w: StationWindow) -> void:
	var tab := w.add_tab("Beete")
	if _garden == null:
		w.set_info("Kein Garten in dieser Welt.")
		return
	for i in _garden.plot_count():
		w.add_row(tab, "Beet %d: %s" % [i + 1, _plot_text(i)], _plot_actions(i))
	var talk := _garden.gardener_line(0) if _garden.plot_count() > 0 else ""
	w.set_info("Gaertner: \"%s\"   ·   Dung %d" % [talk, progress().count(Garden.FERTILIZER)])


func _plot_text(i: int) -> String:
	var p := _garden.plots[i]
	if p.crop == "":
		return "frei"
	return "%s (%s)%s" % [Garden.CROPS[p.crop].name, STAGE_NAMES[_garden.stage(i)],
			"  · geduengt" if p.fertilized else ""]


func _plot_actions(i: int) -> Array:
	var st := _garden.stage(i)
	if st == Garden.Stage.EMPTY:
		return Garden.CROPS.keys().map(func(c: String) -> Array:
			return ["Pflanzen: " + Garden.CROPS[c].name, _act.bind(_garden.plant.bind(i, c)), true])
	if st == Garden.Stage.RIPE:
		return [["Ernten", _act.bind(_garden.harvest.bind(i, progress())), true]]
	var can: bool = not _garden.plots[i].fertilized and progress().count(Garden.FERTILIZER) > 0
	return [["Duengen (Ertrag)", _act.bind(_garden.fertilize.bind(i, false, progress())), can],
			["Duengen (Tempo)", _act.bind(_garden.fertilize.bind(i, true, progress())), can]]


func _act(action: Callable) -> void:
	action.call()
	window.refresh()


func _process(_delta: float) -> void:
	if _garden == null or not is_unlocked():
		return
	for i in Garden.MAX_PLOTS:
		var bed := get_node_or_null("Prop/Bed%d" % (i + 1)) as Node3D
		if bed == null:
			continue
		bed.visible = i < _garden.plot_count()
		var plant := bed.get_node("Plant") as MeshInstance3D
		var st := _garden.stage(i)
		plant.visible = st != Garden.Stage.EMPTY
		plant.scale = Vector3.ONE * maxf(PLANT_SCALE[st], 0.01)
		(plant.material_override as StandardMaterial3D).albedo_color = RIPE_COLOR if st == Garden.Stage.RIPE else GROW_COLOR
