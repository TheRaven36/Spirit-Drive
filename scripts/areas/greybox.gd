class_name Greybox
extends RefCounted
## Gemeinsamer Greybox-Baustein der Areale (Hoehle, Kathedrale): EIN MultiMesh (1 Draw Call) je
## Form + passende Collision-Shapes in einem gemeinsamen StaticBody3D (Performance-Regeln).
## Eintrag: {pos: Vector3, size: Vector3, color: Color, rot (optional): Vector3 Euler-Winkel}.

const GRID_SHADER := preload("res://assets/shaders/proto_grid.gdshader")


static func build(parent: Node3D, node_name: String, items: Array[Dictionary], mesh: PrimitiveMesh,
		shadows: bool, body: StaticBody3D) -> MultiMeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = GRID_SHADER
	mat.set_shader_parameter("use_instance_tint", true)
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in items.size():
		var b: Dictionary = items[i]
		var basis := Basis.from_euler(b.get("rot", Vector3.ZERO))
		mm.set_instance_transform(i, Transform3D(basis * Basis.from_scale(b.size), b.pos))
		mm.set_instance_color(i, b.color)
		var col := CollisionShape3D.new()
		col.shape = shape_for(mesh, b.size)
		col.transform = Transform3D(basis, b.pos)
		body.add_child(col)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi


static func shape_for(mesh: PrimitiveMesh, size: Vector3) -> Shape3D:
	if mesh is CylinderMesh:
		var c := CylinderShape3D.new()
		c.radius = size.x * 0.5
		c.height = size.y
		return c
	var b := BoxShape3D.new()
	b.size = size
	return b


static func unit_cylinder() -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.5
	c.bottom_radius = 0.5
	c.height = 1.0
	return c
