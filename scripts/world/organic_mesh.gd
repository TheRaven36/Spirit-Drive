class_name OrganicMesh
extends RefCounted
## Organische Formen statt Quader-Ketten: Roehre entlang einer Linie (Wurzeln, Staemme, Aeste), Findling
## (verbeulte Kugel) und Surface Nets (Oberflaeche eines Dichtefelds, z. B. der Berg). Die Oberflaeche ist mit 3D-Rauschen verformt und facettiert (Fels, Rinde); Vertex-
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


## Oberflaeche eines Dichtefelds (negativ = innen) als facettiertes Mesh: Surface Nets – je Zelle mit
## Vorzeichenwechsel ein Punkt (Mittel der Kanten-Schnitte), je geschnittener Gitterkante ein Viereck aus
## den vier anliegenden Zellen. values: x am schnellsten, dann y, dann z; dims = Punkte je Achse.
## Am Gitterrand bleibt die Flaeche offen (dort liegt sie unter Gelaende/Meeresgrund).
## Flache Indizes statt Vektoren: das Gitter hat ~1 Mio. Punkte, nur ein paar Prozent liegen an der Flaeche.
static func surface_nets(values: PackedFloat32Array, dims: Vector3i, origin: Vector3, step: float, tint: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color(tint, 0.0))
	var cells := _net_vertices(st, values, dims, origin, step)
	_net_quads(st, values, dims, cells)
	return _faceted(st)


## Zell-Punkte; Rueckgabe: Vertex-Index je Zelle (Index der Zell-Ecke mit kleinsten Koordinaten, -1 = keiner).
static func _net_vertices(st: SurfaceTool, values: PackedFloat32Array, dims: Vector3i, origin: Vector3, step: float) -> PackedInt32Array:
	var sy := dims.x
	var sz := dims.x * dims.y
	var corners := PackedInt32Array([0, 1, sy, sy + 1, sz, sz + 1, sz + sy, sz + sy + 1])
	var cells := PackedInt32Array()
	cells.resize(values.size())
	cells.fill(-1)
	var count := 0
	for k in dims.z - 1:
		for j in dims.y - 1:
			var row := j * sy + k * sz
			for i in dims.x - 1:
				var base := row + i
				var inside := 0
				for o in corners:
					if values[base + o] < 0.0:
						inside += 1
				if inside == 0 or inside == 8:
					continue
				st.add_vertex(origin + (Vector3(i, j, k) + _net_offset(values, base, corners)) * step)
				cells[base] = count
				count += 1
	return cells


## Mittel der Schnittpunkte auf den 12 Zellkanten (lokal 0..1); Ecke n = (n & 1, n >> 1 & 1, n >> 2 & 1).
static func _net_offset(values: PackedFloat32Array, base: int, corners: PackedInt32Array) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for a in 8:
		var va := values[base + corners[a]]
		for bit: int in [1, 2, 4]:
			if a & bit:
				continue
			var vb := values[base + corners[a | bit]]
			if (va < 0.0) == (vb < 0.0):
				continue
			var t := va / (va - vb)
			var pa := Vector3(a & 1, (a >> 1) & 1, (a >> 2) & 1)
			sum += pa + Vector3(bit & 1, (bit >> 1) & 1, (bit >> 2) & 1) * t
			n += 1
	return sum / n


## Je Gitterkante mit Vorzeichenwechsel ein Viereck (Vorderseite nach aussen = zur positiven Dichte).
static func _net_quads(st: SurfaceTool, values: PackedFloat32Array, dims: Vector3i, cells: PackedInt32Array) -> void:
	var stride := PackedInt32Array([1, dims.x, dims.x * dims.y])
	var n := values.size()
	for p in n:
		var neg := values[p] < 0.0
		for a in 3:
			var q := p + stride[a]
			if q < n and (values[q] < 0.0) != neg:
				_net_quad(st, cells, dims, stride, p, a, neg)


## Viereck aus den vier Zellen um die Kante p -> p + Achse a; Ebene aus u und w (zyklisch x -> y -> z,
## damit die Normale stimmt). Kanten am Gitterrand (Zellen fehlen) bleiben offen.
static func _net_quad(st: SurfaceTool, cells: PackedInt32Array, dims: Vector3i, stride: PackedInt32Array,
		p: int, a: int, neg: bool) -> void:
	var at := Vector3i(p % dims.x, (p / dims.x) % dims.y, p / stride[2])
	var u := (a + 1) % 3
	var w := (a + 2) % 3
	if at[a] >= dims[a] - 1 or at[u] == 0 or at[w] == 0 or at[u] >= dims[u] - 1 or at[w] >= dims[w] - 1:
		return
	var ids := PackedInt32Array([cells[p - stride[u] - stride[w]], cells[p - stride[u]], cells[p], cells[p - stride[w]]])
	if not neg:
		ids.reverse()
	for t: int in [0, 1, 2, 0, 2, 3]:
		st.add_index(ids[t])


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
