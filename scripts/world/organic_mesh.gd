class_name OrganicMesh
extends RefCounted
## Organische Formen statt Quader-Ketten: Roehre entlang einer Linie (Felsbogen, Wurzeln, Staemme, Aeste)
## und Findling (verbeulte Kugel). Die Oberflaeche ist mit 3D-Rauschen verformt und facettiert (Fels, Rinde); Vertex-
## Farbe Alpha 0 = Naturstein/Holz im world_stone-Shader (keine Fugen), RGB = Toenung.
## Kollision: Mesh.create_trimesh_shape() (statisch) bzw. eine Kugel/Kapsel beim Aufrufer.

## Grobe Beulen: Gewicht und Massstab relativ zur feinen Rauheit.
const LUMP_WEIGHT := 1.4
const LUMP_SCALE := 0.3


## Roehre durch points mit Radius radii[i]; flatten < 1 staucht den Querschnitt senkrecht (breiter Grat).
## Ringe stehen quer zur Linie (Parallel-Transport, kein Verdrehen), beide Enden geschlossen.
static func tube(points: PackedVector3Array, radii: PackedFloat32Array, sides: int, roughness: float,
		seed_value: int, tint: Color, flatten := 1.0) -> ArrayMesh:
	var noise := _noise(seed_value)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color(tint, 0.0))
	var n := points.size()
	var normal := _first_normal(points[1] - points[0])
	for i in n:
		var t := _tangent(points, i)
		normal = (normal - t * normal.dot(t)).normalized()
		var b := t.cross(normal)
		for j in sides:
			var a := TAU * j / sides
			var dir := normal * cos(a) * flatten + b * sin(a)
			var r := radii[i] * (1.0 + roughness * _lumps(noise, points[i] + dir * radii[i]))
			st.add_vertex(points[i] + dir * r)
	for end in [0, n - 1]:
		st.add_vertex(points[end])
	for i in n - 1:
		for j in sides:
			var k := i * sides
			var j2 := (j + 1) % sides
			_tri(st, k + j, k + sides + j, k + sides + j2)
			_tri(st, k + j, k + sides + j2, k + j2)
	var cap := n * sides
	for j in sides:
		var j2 := (j + 1) % sides
		_tri(st, cap, j, j2)
		_tri(st, cap + 1, (n - 1) * sides + j2, (n - 1) * sides + j)
	return _faceted(st)


## Findling: verbeulte, unten abgeflachte Kugel (Radius radius); wenige Segmente = kantiger Brocken.
static func boulder(radius: float, roughness: float, seed_value: int, tint: Color, segments := 14) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 1.4
	sphere.radial_segments = segments
	sphere.rings = segments / 2 + 1
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var noise := _noise(seed_value)
	var colors := PackedColorArray()
	for i in verts.size():
		var v := verts[i]
		verts[i] = v * (1.0 + roughness * noise.get_noise_3dv(v * 2.0 / radius))
		colors.append(Color(tint, 0.0))
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_NORMAL] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	return _faceted(st)


## Mehrere Formen zu EINEM Mesh (ein Draw Call): parts = [[Mesh, Transform3D], ...]. Normalen werden neu
## facettiert, damit auch gestauchte Teile (Fluegel, Glieder) richtig schattieren.
static func merged(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Array in parts:
		st.append_from(part[0], 0, part[1])
	return _faceted(st)


## Flaechige Normalen (jede Dreiecksflaeche eine Facette): stilisierter, kantiger Fels statt Wurst.
## Von Hand statt generate_normals: das mittelt Ecken gleicher Position und glaettet die Facetten weg.
static func _faceted(st: SurfaceTool) -> ArrayMesh:
	st.deindex()
	var arrays := st.commit_to_arrays()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals := PackedVector3Array()
	normals.resize(v.size())
	for i in range(0, v.size() - 2, 3):
		# Uhrzeigersinn = Vorderseite (Godot): Normale wie Plane(a, b, c).
		var n := (v[i + 2] - v[i]).cross(v[i + 1] - v[i]).normalized()
		normals[i] = n
		normals[i + 1] = n
		normals[i + 2] = n
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Weiche Kurve durch alle Punkte (Catmull-Rom-Griffe).
static func smooth_curve(points: PackedVector3Array) -> Curve3D:
	var curve := Curve3D.new()
	curve.bake_interval = 1.0
	for i in points.size():
		var tangent := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		curve.add_point(points[i], -tangent, tangent)
	return curve


## Punkte einer Kurve (gleichmaessig abgetastet, step m).
static func sample(curve: Curve3D, step: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var length := curve.get_baked_length()
	var count := maxi(int(length / step), 2)
	for i in count + 1:
		out.append(curve.sample_baked(length * i / count, true))
	return out


static func _tri(st: SurfaceTool, a: int, b: int, c: int) -> void:
	st.add_index(a)
	st.add_index(b)
	st.add_index(c)


static func _tangent(points: PackedVector3Array, i: int) -> Vector3:
	var a := points[maxi(i - 1, 0)]
	var b := points[mini(i + 1, points.size() - 1)]
	return (b - a).normalized()


## Start-Normale: moeglichst "oben" (Ringpunkt 0 zeigt nach oben -> flatten staucht senkrecht).
static func _first_normal(tangent: Vector3) -> Vector3:
	var t := tangent.normalized()
	var up := Vector3.UP if absf(t.y) < 0.95 else Vector3.FORWARD
	return (up - t * up.dot(t)).normalized()


## Grobe Beulen (~40 m) + feine Rauheit (~12 m): Fels statt glatter Roehre.
static func _lumps(noise: FastNoiseLite, p: Vector3) -> float:
	return noise.get_noise_3dv(p) + LUMP_WEIGHT * noise.get_noise_3dv(p * LUMP_SCALE + Vector3.ONE * 500.0)


static func _noise(seed_value: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 0.08
	n.fractal_octaves = 3
	return n
