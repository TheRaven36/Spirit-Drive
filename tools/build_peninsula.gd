extends SceneTree
## Backt Hoehen und Masken der Insel (Peninsula.height_field) nach Peninsula.HEIGHT_PATH/MASK_PATH – einmal offline,
## damit der Spielstart kein Rauschen rechnet. Nach jeder Aenderung an der Topografie neu ausfuehren.
## Aufruf: godot --headless --path . --script res://tools/build_peninsula.gd


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Peninsula.HEIGHT_PATH.get_base_dir()))
	var t := Time.get_ticks_msec()
	var images := Peninsula.bake_images()
	var err := ResourceSaver.save(images[0], Peninsula.HEIGHT_PATH, ResourceSaver.FLAG_COMPRESS)
	err = maxi(err, ResourceSaver.save(images[1], Peninsula.MASK_PATH, ResourceSaver.FLAG_COMPRESS))
	print("Landzunge gebacken: ", Peninsula.HEIGHT_PATH, " (", Time.get_ticks_msec() - t, " ms, Fehler ", err, ")")
	quit(err)
