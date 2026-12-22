class_name BoxCluster
extends RefCounted
## Viele Boxen als EIN StaticBody3D (je eine Shape) + EIN MultiMesh (Performance-Regel) – fuer gebaute
## Architektur: Kathedrale, Expeditionslager, Prolog-Ruine. Box-Beschreibung = {xf, size, color};
## Instanzfarbe = Tint im world_stone-Shader (Alpha < 0.5 = Naturstein/Holz ohne Fugen).

const STONE_SHADER := preload("res://assets/shaders/world_stone.gdshader")
## Physik-Layer (Bitwert) unsichtbarer Grenzen: Guardian-Maske ja, Greifhaken-Maske nein.
const BOUNDARY_LAYER := 2


## Box-Beschreibung (xf ohne Skalierung).
static func box(pos: Vector3, box_size: Vector3, tint: Color, basis := Basis()) -> Dictionary:
	return {"xf": Transform3D(basis, pos), "size": box_size, "color": tint}


## Balken von a nach b mit quadratischem Querschnitt thick, um die eigene Achse um roll gedreht.
static func beam(a: Vector3, b: Vector3, thick: float, tint: Color, roll := 0.0) -> Dictionary:
	var dir := (b - a).normalized()
	var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
	return box((a + b) * 0.5, Vector3(thick, thick, a.distance_to(b)), tint,
			Basis.looking_at(dir, up) * Basis(Vector3.FORWARD, roll))


## Lokal gebaute Boxen an xf setzen.
static func placed(xf: Transform3D, local: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in local:
		out.append(box(xf * b.xf.origin, b.size, b.color, xf.basis * b.xf.basis))
	return out


## Boxen als StaticBody3D + MultiMesh unter parent; shapes (falls gesetzt) ersetzt die Boxen als Kollision
## (viele kleine Teile, wenige Kollisions-Boxen).
static func add(parent: Node3D, cluster_name: String, boxes: Array[Dictionary], base_color: Color,
		shapes: Array[Dictionary] = []) -> StaticBody3D:
	var body := _add_body(parent, cluster_name, shapes if not shapes.is_empty() else boxes)
	parent.add_child(mesh(cluster_name + "Mesh", boxes, base_color))
	return body


## Ein MultiMesh (1 Draw Call) aus Einheits-Boxen im Welt-Stein-Material.
static func mesh(mesh_name: String, boxes: Array[Dictionary], base_color: Color) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = boxes.size()
	for i in boxes.size():
		var xf: Transform3D = boxes[i].xf
		mm.set_instance_transform(i, Transform3D(xf.basis * Basis.from_scale(boxes[i].size), xf.origin))
		mm.set_instance_color(i, boxes[i].color)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = mesh_name
	mmi.multimesh = mm
	mmi.material_override = stone_material(base_color)
	return mmi


static func stone_material(base_color: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = STONE_SHADER
	mat.set_shader_parameter("base_color", base_color)
	mat.set_shader_parameter("cell_size", 4.0)
	mat.set_shader_parameter("use_instance_tint", true)
	return mat


## Unsichtbare Collision-Boxen nur auf BOUNDARY_LAYER (kein Mesh).
static func add_boundary(parent: Node3D, boxes: Array[Dictionary]) -> StaticBody3D:
	var body := _add_body(parent, "Boundary", boxes)
	body.collision_layer = BOUNDARY_LAYER
	body.collision_mask = 0
	return body


## Erst befuellen, dann einhaengen: jede Shape an einem Body im Baum kostet die Physik einzeln (HQ: 19 -> 1.5 ms).
static func _add_body(parent: Node3D, body_name: String, boxes: Array[Dictionary]) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	for b in boxes:
		var shape := BoxShape3D.new()
		shape.size = b.size
		var col := CollisionShape3D.new()
		col.shape = shape
		col.transform = b.xf
		body.add_child(col)
	parent.add_child(body)
	return body
