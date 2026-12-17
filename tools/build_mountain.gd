extends SceneTree
## Backt das Mesh des Bergs (Mountain.bake_mesh: Dichtefeld -> Surface Nets) nach Mountain.MESH_PATH –
## einmal offline, damit der Spielstart kein Rauschen rechnet. Nach jeder Aenderung an der Bergform
## (Grat, Ueberhang, Zapfen, Tunnel) neu ausfuehren.
## Aufruf: godot --headless --path . --script res://tools/build_mountain.gd


func _initialize() -> void:
	var t := Time.get_ticks_msec()
	var mesh := Mountain.bake_mesh()
	var err := ResourceSaver.save(mesh, Mountain.MESH_PATH, ResourceSaver.FLAG_COMPRESS)
	print("Berg gebacken: %s (%d Dreiecke, %d ms, Fehler %d)" % [Mountain.MESH_PATH,
			mesh.surface_get_array_len(0) / 3, Time.get_ticks_msec() - t, err])
	quit(err)
