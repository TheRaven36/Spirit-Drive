extends SceneTree
## Backt die Hoehen der Landzunge (Peninsula.height_field) nach Peninsula.HEIGHT_PATH – einmal offline,
## damit der Spielstart kein Rauschen rechnet. Nach jeder Aenderung an der Topografie neu ausfuehren.
## Aufruf: godot --headless --path . --script res://tools/build_peninsula.gd


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Peninsula.HEIGHT_PATH.get_base_dir()))
	var t := Time.get_ticks_msec()
	var err := ResourceSaver.save(Peninsula.bake_image(), Peninsula.HEIGHT_PATH)
	print("Landzunge gebacken: ", Peninsula.HEIGHT_PATH, " (", Time.get_ticks_msec() - t, " ms, Fehler ", err, ")")
	quit(err)
