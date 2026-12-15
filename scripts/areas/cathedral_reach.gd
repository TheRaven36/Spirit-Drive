class_name CathedralReach
extends Node3D
## Kathedralen-Areal (Vertical Slice, Dark-Gothic + Natur/Wasser) hinter dem +Z-Tor der Homebase.
## Lokale Achsen: +Z fuehrt von der Homebase weg, +X = rechts (Bergbogen), -X = links (Sumpf).
##
##   Geroell-Pass (z 0..30) ...... enge Schlucht mit herabgestuerzten Brocken, oeffnet ins Tal (y 0).
##   Kathedralen-Plateau (y 12) .. zerfallene Kathedrale, Vorhof mit 5–8 m Einfassungsmauern,
##                                 Aufgang vorne LINKS (breite Rampe, warmes Licht = "hinauf").
##   Bergbogen (rechts) .......... Sichel aus Fels, Pilgerpfad steigt an der Innenseite bis 61 m zum
##                                 Felsvorsprung, der wie eine Hand ueber die Kathedrale ragt
##                                 (Wurzel im Gestein). Abwaerts nur per Sprung/Schwung -> Einbahn.
##   Sumpf (links, y -25) ........ Wendel-Abstieg um eine Felsnadel, dazu ein Geroell-Durchgang
##                                 (Tunnel aus Brocken) und eine Schleuse, die den Sumpf teilt.
##                                 Kalte Lichter, Bodennebel (FogVolume), tote Baeume mit Aesten.
##
## Stil: gedaempfter Stein, Akzente nur fuer Spirits (Splitter), Loot (Erz) und Gefahren (rote Augen).
## Performance: je Form EIN MultiMesh, alle Shapes in EINEM StaticBody3D (Greybox.build).
## Seed fix -> Layout reproduzierbar.

const CREATURE_DIR := "res://data/creatures/"
const STONE := Color(0.46, 0.45, 0.47)
const STONE_DARK := Color(0.32, 0.32, 0.35)
const ROCK := Color(0.4, 0.37, 0.34)
const EARTH := Color(0.27, 0.27, 0.24)
const MUD := Color(0.17, 0.2, 0.17)
const WOOD := Color(0.24, 0.2, 0.17)
const BEAM := Color(0.55, 0.5, 0.42)

const PLATEAU_Y := 12.0
const SWAMP_Y := -25.0
const WATER_Y := -24.3
## Grenzen des Areals (lokal).
const MIN_X := -172.0
const MAX_X := 140.0
const MIN_Z := 25.0
const MAX_Z := 305.0
const WALL_TOP := 40.0

## Bergbogen: Mittelpunkt (x, z), Radius, Winkel-Bereich (Grad) und Pilgerpfad.
const ARC_CENTER := Vector2(10, 185)
const ARC_RADIUS := 100.0
const ARC_FROM := -72.0
const ARC_TO := 80.0
const ARC_STEP := 8.0
const PATH_RADIUS := 84.0
const PATH_FROM := -70.0
const PATH_TO := 14.0
const PATH_STEP := 7.0
const SUMMIT_Y := 61.0
const OVERHANG_ANGLE := 20.0

## Wendel-Abstieg um die Felsnadel (x, z), Radius der Bahn, Umdrehungen.
const SPIRAL_CENTER := Vector2(-92, 150)
const SPIRAL_RADIUS := 15.0
const SPIRAL_TURNS := 1.25
const SPIRAL_SEGMENTS := 20

## Spawns (lokal): [creature-id, position, anzahl, streuung]
const SPAWNS := [
	["moosgrazer", Vector3(70, 1, 70), 4, 12.0],
	["moosgrazer", Vector3(-140, SWAMP_Y + 1, 110), 3, 14.0],
	["schleiermotte", Vector3(0, PLATEAU_Y, 160), 2, 0.0],
	["schleiermotte", Vector3(-120, SWAMP_Y, 170), 2, 0.0],
	["grabkralle", Vector3(0, PLATEAU_Y + 1, 135), 3, 10.0],
	["grabkralle", Vector3(0, PLATEAU_Y + 1, 190), 3, 6.0],
	["sumpfstecher", Vector3(-125, SWAMP_Y, 140), 2, 0.0],
	["sumpfstecher", Vector3(-100, SWAMP_Y, 200), 2, 0.0],
]
const ALPHA_POS := Vector3(-118, SWAMP_Y, 265)
const ALPHA_SCALE := 1.3
const ORES := [
	Vector3(41, 0, 104), Vector3(-56, 0, 46), Vector3(-86, -14.8, 50), Vector3(0, PLATEAU_Y, 220),
	Vector3(-155, SWAMP_Y, 200), Vector3(-75, SWAMP_Y, 250),
]
## Erz-Adern am Pilgerpfad (Winkel im Bergbogen).
const ORE_PATH_DEGS := [-40.0, -10.0]
## Splitter-Kristall (Split-Fusion) an der Spitze des Felsvorsprungs.
const SHARD_ELEMENT := SpiritData.Element.FIRE

@export var layout_seed := 4711

var _boxes: Array[Dictionary] = []
var _cylinders: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = layout_seed
	_build_ground()
	_build_pass()
	_build_plateau()
	_build_cathedral()
	_build_mountain_arc()
	_build_spiral()
	_build_swamp()
	var body := StaticBody3D.new()
	body.name = "Collision"
	add_child(body)
	Greybox.build(self, "Blocks", _boxes, BoxMesh.new(), true, body)
	Greybox.build(self, "Columns", _cylinders, Greybox.unit_cylinder(), true, body)
	_build_water()
	_build_lights()
	_spawn_creatures()
	_spawn_loot()


# --- Bausteine ---------------------------------------------------------------
func _box(pos: Vector3, size: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	_boxes.append({"pos": pos, "size": size, "color": color, "rot": rot})


func _cyl(pos: Vector3, radius: float, height: float, color: Color, rot := Vector3.ZERO) -> void:
	_cylinders.append({"pos": pos, "size": Vector3(radius * 2.0, height, radius * 2.0), "color": color, "rot": rot})


## Schraege Platte von a nach b (Rampe/Pfad/Balken): lokale +Z zeigt von a nach b.
func _slab(a: Vector3, b: Vector3, width: float, thickness: float, color: Color) -> void:
	var d := b - a
	var flat := Vector2(d.x, d.z).length()
	var rot := Vector3(-atan2(d.y, flat), atan2(d.x, d.z), 0.0)
	_box((a + b) * 0.5 - Vector3.UP * thickness * 0.5, Vector3(width, thickness, d.length() + 1.0), color, rot)


## Punkt auf einem Kreisbogen (Winkel in Grad, 0 = +X, positiv = +Z).
static func arc_point(center: Vector2, radius: float, deg: float, y := 0.0) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(center.x + cos(a) * radius, y, center.y + sin(a) * radius)


func _jitter(amount: float) -> float:
	return _rng.randf_range(-amount, amount)


# --- Gelaende ----------------------------------------------------------------
## Talboden (y 0), Sumpf-Becken (y -25), Klippe dazwischen, umlaufende Felswaende.
func _build_ground() -> void:
	_box(Vector3(40, -1, 165), Vector3(MAX_X + 60, 2, MAX_Z - MIN_Z + 10), EARTH)
	_box(Vector3((MIN_X - 60) * 0.5, SWAMP_Y - 1, 165), Vector3(-60 - MIN_X, 2, MAX_Z - MIN_Z + 10), MUD)
	_box(Vector3(-61, SWAMP_Y * 0.5, 165), Vector3(2, -SWAMP_Y, MAX_Z - MIN_Z + 10), ROCK)
	var h := WALL_TOP - SWAMP_Y
	var cy := (WALL_TOP + SWAMP_Y) * 0.5
	_box(Vector3(MIN_X - 2, cy, 165), Vector3(4, h, MAX_Z - MIN_Z + 10), ROCK)
	_box(Vector3(MAX_X + 2, cy, 165), Vector3(4, h, MAX_Z - MIN_Z + 10), ROCK)
	_box(Vector3((MIN_X + MAX_X) * 0.5, cy, MAX_Z + 2), Vector3(MAX_X - MIN_X + 8, h, 4), ROCK)
	# Vorderwand mit Pass-Oeffnung (x -12..12)
	_box(Vector3((MIN_X - 12) * 0.5, cy, MIN_Z - 2), Vector3(-12 - MIN_X + 4, h, 4), ROCK)
	_box(Vector3((MAX_X + 12) * 0.5, cy, MIN_Z - 2), Vector3(MAX_X - 12 + 4, h, 4), ROCK)


## Geroell-Pass: Schlucht von der Homebase ins Tal, herabgestuerzte Brocken als Engstellen.
func _build_pass() -> void:
	_box(Vector3(0, -1, 14), Vector3(24, 2, 30), EARTH)
	for i in 4:
		var z := 3.0 + i * 7.0
		for side in [-1.0, 1.0]:
			var h := 12.0 + _rng.randf_range(0, 8)
			_box(Vector3((13.0 + _jitter(1)) * side, h * 0.5, z), Vector3(4, h, 8),
					ROCK, Vector3(0, _jitter(0.2), _jitter(0.08)))
	_box(Vector3(-6, 1.5, 18), Vector3(4, 3, 3.5), ROCK, Vector3(0.3, 0.5, 0.2))
	_box(Vector3(5, 2.0, 24), Vector3(5, 4, 4), ROCK, Vector3(-0.2, 0.9, 0.1))
	_box(Vector3(0, 13, 10), Vector3(26, 2.5, 3), ROCK, Vector3(0, 0.1, 0.12))  # verkeilter Brocken = Anker


# --- Kathedralen-Plateau -------------------------------------------------------
func _build_plateau() -> void:
	_box(Vector3(0, PLATEAU_Y * 0.5 - 0.5, 185), Vector3(90, PLATEAU_Y + 1, 130), STONE_DARK)
	# Aufgang vorne links: breite Rampe, asymmetrisch in den Vorhof
	_slab(Vector3(-30, 0, 86), Vector3(-26, PLATEAU_Y, 121), 14, 1.5, STONE)
	# Vorhof-Einfassung (5–8 m), Luecken fuer Aufgang und Durchbrueche
	for x in range(-44, 45, 8):
		if x > -36 and x < -18:
			continue
		var h := _rng.randf_range(5.0, 8.0) if _rng.randf() > 0.2 else 2.0
		_box(Vector3(x, PLATEAU_Y + h * 0.5, 121), Vector3(7.6, h, 1.6), STONE)
	for z in range(125, 250, 10):
		for side in [-1.0, 1.0]:
			if _rng.randf() < 0.3:
				continue  # eingestuerzte Abschnitte
			var h := _rng.randf_range(5.0, 8.0)
			_box(Vector3(44 * side, PLATEAU_Y + h * 0.5, z), Vector3(1.6, h, 9.6), STONE)
	# Vorhof: gestuerzte Saeulen + Brunnen-Ruine als Deckung
	_cyl(Vector3(12, PLATEAU_Y + 0.8, 134), 0.8, 9, STONE, Vector3(PI * 0.5, 0.4, 0))
	_cyl(Vector3(-8, PLATEAU_Y + 0.8, 140), 0.8, 7, STONE, Vector3(PI * 0.5, -0.9, 0))
	_cyl(Vector3(0, PLATEAU_Y + 0.6, 133), 3.0, 1.2, STONE_DARK)


## Zerfallene Kathedrale: Fassade mit Portal, zwei Tuerme (einer gebrochen), Schiff mit
## Saeulenreihen, Querbalken (Anker), Strebebogen und Apsis.
func _build_cathedral() -> void:
	var y := PLATEAU_Y
	# Fassade (z 150) mit Portal x -4..4
	_box(Vector3(-9, y + 11, 150), Vector3(10, 22, 2), STONE)
	_box(Vector3(9, y + 9, 150), Vector3(10, 18, 2), STONE)
	_box(Vector3(0, y + 16, 150), Vector3(8, 12, 2), STONE)
	_box(Vector3(-18, y + 20, 146), Vector3(8, 40, 8), STONE)          # linker Turm (intakt)
	_box(Vector3(18, y + 11, 146), Vector3(8, 22, 8), STONE)           # rechter Turm (gebrochen)
	_box(Vector3(24, y + 3, 134), Vector3(6, 6, 12), STONE, Vector3(0.5, 0.3, 0.9))  # Turm-Truemmer
	_build_nave_walls(y)
	_build_nave_inside(y)
	# Apsis: Halbkreis aus Wandstuecken hinter dem Schiff
	for i in 5:
		var deg := 45.0 * i
		var p := arc_point(Vector2(0, 215), 13.0, deg, y + 8)
		_box(p, Vector3(10, 16 - (6 if i == 3 else 0), 2), STONE, Vector3(0, -deg_to_rad(deg) + PI * 0.5, 0))


func _build_nave_walls(y: float) -> void:
	var heights := [18.0, 18.0, 8.0, 18.0, 14.0, 18.0, 5.0, 18.0]  # Einstuerze = Durchgaenge/Fenster
	for i in heights.size():
		var z := 155.0 + i * 8.0
		for side in [-1.0, 1.0]:
			var h: float = heights[i] if side < 0 else heights[(i + 3) % heights.size()]
			_box(Vector3(14 * side, y + h * 0.5, z), Vector3(2, h, 8), STONE)
			if i % 2 == 0:  # Strebebogen nach aussen
				_slab(Vector3(15 * side, y + 15, z), Vector3(23 * side, y, z), 1.5, 1.5, STONE_DARK)


func _build_nave_inside(y: float) -> void:
	for i in 7:
		var z := 158.0 + i * 8.0
		for side in [-1.0, 1.0]:
			var h := 16.0 if _rng.randf() > 0.3 else _rng.randf_range(5.0, 9.0)
			_cyl(Vector3(7 * side, y + h * 0.5, z), 0.9, h, STONE)
		if i != 2 and i != 5:  # fehlende Balken = Lichtschaechte
			_box(Vector3(0, y + 17.4, z), Vector3(30, 0.8, 0.8), BEAM)
	_slab(Vector3(-12, y + 17, 174), Vector3(6, y, 180), 0.8, 0.8, BEAM)  # herabgestuerzter Balken


# --- Bergbogen + Pilgerpfad + Felsvorsprung --------------------------------------
func _build_mountain_arc() -> void:
	var deg := ARC_FROM
	while deg <= ARC_TO:
		var h := _arc_height(deg)
		var p := arc_point(ARC_CENTER, ARC_RADIUS, deg, h * 0.5)
		_box(p, Vector3(24, h, 22), ROCK, Vector3(_jitter(0.05), -deg_to_rad(deg) + PI * 0.5, _jitter(0.05)))
		deg += ARC_STEP
	var path_deg := PATH_FROM
	while path_deg < PATH_TO:
		var a := arc_point(ARC_CENTER, PATH_RADIUS, path_deg, _path_height(path_deg))
		var b := arc_point(ARC_CENTER, PATH_RADIUS, path_deg + PATH_STEP, _path_height(path_deg + PATH_STEP))
		_slab(a, b, 10, 2, EARTH)
		path_deg += PATH_STEP
	_build_overhang()


## Hoehenprofil der Sichel: vorne niedrig, Gipfel am Felsvorsprung, hinten wieder flacher.
func _arc_height(deg: float) -> float:
	var t := (deg - ARC_FROM) / (ARC_TO - ARC_FROM)
	return lerpf(22.0, 72.0, sin(clampf(t * 1.5, 0.0, 1.0) * PI * 0.5)) - maxf(t - 0.7, 0.0) * 40.0


func _path_height(deg: float) -> float:
	return remap(deg, PATH_FROM, PATH_TO, 0.0, SUMMIT_Y)


## Schuetzende Hand: dicke Wurzel im Gestein, schlanker Arm bis ueber das Kathedralen-Schiff.
func _build_overhang() -> void:
	var yaw := -deg_to_rad(OVERHANG_ANGLE) + PI * 0.5
	var root := arc_point(ARC_CENTER, 92, OVERHANG_ANGLE, SUMMIT_Y - 7)
	_box(root, Vector3(24, 14, 26), ROCK, Vector3(0, yaw, 0))
	var arm := arc_point(ARC_CENTER, 45, OVERHANG_ANGLE, SUMMIT_Y - 3)
	_box(arm, Vector3(16, 6, 80), ROCK, Vector3(0, yaw, 0))
	# Unterseiten-Rippe (Silhouette "Finger") – Anker fuer Schwuenge unter dem Vorsprung
	_slab(arc_point(ARC_CENTER, 85, OVERHANG_ANGLE, SUMMIT_Y - 18), arc_point(ARC_CENTER, 30, OVERHANG_ANGLE, SUMMIT_Y - 6),
			4, 3, ROCK)


func shard_position() -> Vector3:
	return arc_point(ARC_CENTER, 24, OVERHANG_ANGLE, SUMMIT_Y)


# --- Wendel-Abstieg + Geroell-Durchgang ---------------------------------------------
func _build_spiral() -> void:
	_cyl(Vector3(SPIRAL_CENTER.x, (SWAMP_Y + 8) * 0.5, SPIRAL_CENTER.y), 9.0, 8 - SWAMP_Y, ROCK)
	_slab(Vector3(-60, 0, SPIRAL_CENTER.y), Vector3(SPIRAL_CENTER.x + SPIRAL_RADIUS, 0, SPIRAL_CENTER.y), 8, 2, EARTH)
	var step := 360.0 * SPIRAL_TURNS / SPIRAL_SEGMENTS
	for i in SPIRAL_SEGMENTS:
		var y0 := lerpf(0.0, SWAMP_Y, float(i) / SPIRAL_SEGMENTS)
		var y1 := lerpf(0.0, SWAMP_Y, float(i + 1) / SPIRAL_SEGMENTS)
		var a := arc_point(SPIRAL_CENTER, SPIRAL_RADIUS, -i * step, y0)
		var b := arc_point(SPIRAL_CENTER, SPIRAL_RADIUS, -(i + 1) * step, y1)
		_slab(a, b, 8, 2, EARTH)
		if i % 3 == 1:  # gebrochene Bruestung aussen
			var r := arc_point(SPIRAL_CENTER, SPIRAL_RADIUS + 3.6, -(i + 0.5) * step, (y0 + y1) * 0.5 + 0.6)
			_box(r, Vector3(0.8, 1.2, 4), STONE, Vector3(0, deg_to_rad((i + 0.5) * step), 0))
	# Geroell-Durchgang: Schutthang vorne, zwei Brocken + Deckstein = Tunnel
	_slab(Vector3(-60, 0, 52), Vector3(-104, SWAMP_Y, 48), 12, 3, ROCK)
	_box(Vector3(-78, -8, 45), Vector3(5, 10, 6), ROCK, Vector3(0.2, 0.3, 0.1))
	_box(Vector3(-78, -8, 57), Vector3(5, 10, 6), ROCK, Vector3(-0.2, 0.5, 0.1))
	_box(Vector3(-79, -2, 51), Vector3(7, 3, 16), ROCK, Vector3(0.1, 0.0, 0.55))


# --- Sumpf -----------------------------------------------------------------------
func _build_swamp() -> void:
	# Schleuse quer durch das Becken: Mauer, zwei Tuerme, Tor x -121..-109, halb offenes Fallgatter.
	var z := 220.0
	_box(Vector3((MIN_X - 121) * 0.5, SWAMP_Y + 6, z), Vector3(-121 - MIN_X, 12, 3), STONE_DARK)
	_box(Vector3((-109 - 61) * 0.5, SWAMP_Y + 6, z), Vector3(-61 + 109, 12, 3), STONE_DARK)
	_box(Vector3(-124, SWAMP_Y + 9, z), Vector3(6, 18, 6), STONE)
	_box(Vector3(-106, SWAMP_Y + 9, z), Vector3(6, 18, 6), STONE)
	_box(Vector3(-115, SWAMP_Y + 15, z), Vector3(24, 2, 4), BEAM)
	_box(Vector3(-115, SWAMP_Y + 11, z), Vector3(12, 4, 0.6), WOOD)
	for i in 22:
		_dead_tree(Vector3(_rng.randf_range(MIN_X + 6, -66), SWAMP_Y, _rng.randf_range(MIN_Z + 10, MAX_Z - 8)))


## Toter Baum: Stamm, 2–3 Aeste (Grapple-Anker), Wurzelbogen.
func _dead_tree(base: Vector3) -> void:
	var h := _rng.randf_range(10.0, 20.0)
	var r := _rng.randf_range(0.6, 1.3)
	_cyl(base + Vector3(0, h * 0.5, 0), r, h, WOOD, Vector3(_jitter(0.08), 0, _jitter(0.08)))
	for i in _rng.randi_range(2, 3):
		var yaw := _rng.randf() * TAU
		var y := h * _rng.randf_range(0.5, 0.9)
		var dir := Vector3(sin(yaw), 0.35, cos(yaw))
		_slab(base + Vector3(0, y, 0), base + Vector3(0, y, 0) + dir * _rng.randf_range(4.0, 7.0), 0.6, 0.6, WOOD)
	var ryaw := _rng.randf() * TAU
	_cyl(base + Vector3(sin(ryaw), 0.3, cos(ryaw)) * 2.2, r * 0.5, 5.0, WOOD, Vector3(PI * 0.5, ryaw, 0))


## Wasser ohne Collision (watbar, Boden darunter) + Bodennebel ueber dem Becken.
func _build_water() -> void:
	var water := MeshInstance3D.new()
	water.name = "Water"
	var plane := PlaneMesh.new()
	plane.size = Vector2(-60 - MIN_X, MAX_Z - MIN_Z)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.14, 0.13, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.metallic = 0.6
	mat.roughness = 0.08
	plane.material = mat
	water.mesh = plane
	water.position = Vector3((MIN_X - 60) * 0.5, WATER_Y, (MIN_Z + MAX_Z) * 0.5)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	var fog := FogVolume.new()
	fog.name = "SwampMist"
	fog.size = Vector3(-60 - MIN_X, 10, MAX_Z - MIN_Z)
	fog.position = Vector3((MIN_X - 60) * 0.5, SWAMP_Y + 4, (MIN_Z + MAX_Z) * 0.5)
	var fm := FogMaterial.new()
	fm.density = 0.05
	fm.albedo = Color(0.55, 0.7, 0.65)
	fm.height_falloff = 0.3
	fog.material = fm
	add_child(fog)


# --- Licht: warm = Kathedrale / hinauf, kalt = Sumpf / hinab -------------------------
func _build_lights() -> void:
	var warm := Color(1.0, 0.62, 0.32)
	for p: Vector3 in [Vector3(-26, 2, 88), Vector3(-24, PLATEAU_Y + 2, 124), Vector3(-5, PLATEAU_Y + 2, 148),
			Vector3(5, PLATEAU_Y + 2, 148), Vector3(0, PLATEAU_Y + 3, 212)]:
		_light(p, warm, 2.5, 16.0, true)
	var cold := Color(0.4, 0.85, 0.8)
	for p: Vector3 in [Vector3(-115, SWAMP_Y + 8, 220), Vector3(-92, SWAMP_Y + 3, 170), Vector3(-140, SWAMP_Y + 3, 120),
			Vector3(-130, SWAMP_Y + 4, 275), Vector3(-72, -6, 150)]:
		_light(p, cold, 2.0, 22.0, true)
	# Lichtschaechte durch die fehlenden Balken des Schiffs (sichtbar im Nebel)
	for z: float in [174.0, 198.0]:
		var spot := SpotLight3D.new()
		spot.position = Vector3(0, PLATEAU_Y + 30, z)
		spot.rotation = Vector3(-PI * 0.5, 0, 0)
		spot.light_color = Color(0.85, 0.9, 1.0)
		spot.light_energy = 6.0
		spot.light_volumetric_fog_energy = 3.0
		spot.spot_range = 40.0
		spot.spot_angle = 12.0
		add_child(spot)


func _light(pos: Vector3, color: Color, energy: float, light_range: float, with_ember: bool) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	add_child(l)
	if not with_ember:
		return
	var ember := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.25
	s.height = 0.5
	var m := StandardMaterial3D.new()
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 4.0
	m.albedo_color = color
	s.material = m
	ember.mesh = s
	ember.position = pos
	ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ember)


# --- Leben + Beute -------------------------------------------------------------------
func _spawn_creatures() -> void:
	for s: Array in SPAWNS:
		var data := load(CREATURE_DIR + s[0] + ".tres") as CreatureData
		for i in s[2]:
			var c := Creature.new()
			c.name = "%s_%d_%d" % [s[0], (s[1] as Vector3).z, i]
			c.data = data
			c.position = (s[1] as Vector3) + Vector3(_jitter(s[3]), 0, _jitter(s[3]))
			add_child(c)
	var alpha := AlphaPredator.new()
	alpha.name = "Moorschlund"
	alpha.data = load(CREATURE_DIR + "moorschlund.tres") as CreatureData
	alpha.display_name = alpha.data.display_name
	alpha.element = SpiritData.Element.WATER
	alpha.size_scale = ALPHA_SCALE
	alpha.max_hp = alpha.data.max_hp
	alpha.respawn_time = 90.0
	alpha.position = ALPHA_POS
	alpha.rotation.y = PI  # Gesicht Richtung Schleuse
	add_child(alpha)


func _spawn_loot() -> void:
	var spots: Array[Vector3] = []
	spots.assign(ORES)
	for deg: float in ORE_PATH_DEGS:
		spots.append(arc_point(ARC_CENTER, PATH_RADIUS + 2.0, deg, _path_height(deg)))
	for p in spots:
		var ore := OreDeposit.new()
		ore.position = p
		add_child(ore)
	var shard := SpiritShard.new()
	shard.name = "SpiritShard"
	shard.element = SHARD_ELEMENT
	shard.position = shard_position()
	add_child(shard)
