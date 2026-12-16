extends SceneTree
## Headless-Test fuer die Weltstruktur der Kathedralen-Karte (Schwung-Uebergaenge, Nischen, Weltgrenzen):
##   1. Thematische Gebiete: Festland-Wald, Kueste (Meer/Sumpf/Fluss), Felsbogen (oben an der Hand kaelter).
##   2. Je Gebiet eine aeussere Ziel-/Rueckzugs-Nische mit Zweck; Kampf-Arenen (Boss-Reviere)
##      mit Rueckzugs-Ausbuchtung, in die sich angeschlagene Gross-Monster zurueckziehen.
##   3. Freischaltung: gesperrte Areale haben Bedingungen (Auftrag, Spirit-Essenzen); zu Beginn sind
##      Festland, Landzunge, Vorhof und Friedhof offen, Fortschritt oeffnet Felsbogen, Kueste und
##      Kirchenschiff; jedes Boss-Revier rechtzeitig erreichbar.
##   4. Uebergaenge: hoch, breit, lang, geschlaengelt; Kruemmung laesst Platz zum Schwingen; kein
##      Durchblick vom Eingang zum Ausgang; Torrahmen und Barrieren decken Tor-Luecke und Querschnitt ab.
##   5. Weltgrenzen: Strahl-Sonden aus jedem Uebergang (allein) und jedem Sektor samt seinen Uebergaengen
##      finden keine Luecke ins Leere; Uebergaenge eines Sektors ueberschneiden sich nicht; die Decke
##      haelt den Guardian auf, den Haken nicht.
##   6. Absturz-Rettung: unter den tiefsten Boden gefallen -> zurueck auf die letzte sichere Position.
## Aufruf: godot --headless --path . --script res://tests/world_bounds_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const R := WorldSectorData.Region
const A := SeamlessLoadingGate.End.A
const B := SeamlessLoadingGate.End.B
const BLOCK := SectorLink.GateBlockType
const LOOPS := [R.LOOP_NATURE, R.LOOP_SWAMP, R.LOOP_MOUNTAIN]
const TRANSITION_SCENES := [
	"res://scenes/transitions/rock_pass_canyon.tscn", "res://scenes/transitions/rock_pass_gorge.tscn",
	"res://scenes/transitions/rock_pass_serpentine.tscn", "res://scenes/transitions/rock_pass_steep.tscn",
	"res://scenes/transitions/long_trail_transition.tscn", "res://scenes/organic_transition_tunnel.tscn",
	"res://scenes/transitions/sloped_cave_shortcut.tscn",
]
## Freie Flaeche fuer die Aufbauten (weit weg von der Hoehle), Parkplatz des Guardians auf dem Hoehlenboden.
const FIXTURE_POS := Vector3(0, 0, -6000)
const PARK_POS := Vector3(0, 1.2, 0)
const PROBE_LEN := 4000.0
const VISIBLE_MASK := 1
const SECTOR_GRID := 5
const GATE_PROBE_STEP := 20.0
## Kleiner, unsymmetrischer Versatz der Sondenpunkte: Strahlen, die exakt ueber Dreieckskanten der
## CSG-Roehren laufen, melden sonst Schein-Luecken (keine Kapsel passt durch eine Kante).
const PROBE_JITTER := Vector3(0.137, 0.071, 0.113)
const EYE_HEIGHT := 1.7
## Mindestwerte der Pass-Szenen (Wandhoehe = cross_section.y).
const MIN_PASS_LENGTH := 200.0
const MIN_PASS_WIDTH := 14.0
## Kruemmungsradius mindestens halbe Breite + Wand + so viel Luft (sonst haengt man in der Kurve).
const CURVE_CLEARANCE := 2.0
const LOAD_TIMEOUT_FRAMES := 900

var _fails := 0
var map: WorldMapData
var world: Node
var g: GuardianController
var wm: WorldMapManager
var eco: Ecosystem
var areas: Node3D
var _dirs: Array[Vector3] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			for z in [-1, 0, 1]:
				if Vector3(x, y, z) != Vector3.ZERO:
					_dirs.append(Vector3(x, y, z).normalized())
	world = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	g = world.get_node("Guardian")
	g.get_node("SpiritEntity").process_mode = Node.PROCESS_MODE_DISABLED
	wm = world.get_node("WorldMap")
	eco = world.get_node("Ecosystem")
	map = wm.map
	areas = world.get_node("Areas")
	await _frames(10)

	_test_loop_themes()
	_test_outer_niches()
	await _test_arena_alcoves()
	await _test_unlock_progression()
	await _test_transition_shapes()
	await _test_transitions_sealed()
	await _test_sectors_sealed()
	await _test_ceiling()
	await _test_fall_rescue()

	print("WORLD BOUNDS TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


# --- 1. Thematische Gebiete ------------------------------------------------------------
func _test_loop_themes() -> void:
	print("Thematische Gebiete um die Kathedrale")
	for region in LOOPS:
		var theme: Dictionary = WorldSectorData.LOOP_THEMES.get(region, {})
		var tags := {}
		for s in map.in_region(region):
			for t in s.tags:
				tags[t] = true
		var missing: Array = theme.get("biomes", ["?"]).filter(func(b: String) -> bool: return not tags.has(b))
		_check(not theme.is_empty() and missing.is_empty(), "%s: %s deckt %s ab (fehlt: %s)" % [
				R.keys()[region], theme.get("name", "?"), str(theme.get("biomes", [])), str(missing)])
	var names := WorldSectorData.LOOP_THEMES.values().map(func(t: Dictionary) -> String: return t.name)
	_check(names.size() == LOOPS.size() and _as_set(names).size() == names.size(), "jedes Gebiet mit eigenem Profil")
	var hand := map.sector(&"arc_hand")
	var foot := map.sector(&"arc_foot")
	var mountain: float = ClimateComponent.REGION_TEMP[R.LOOP_MOUNTAIN]
	_check(mountain + hand.temperature_offset < mountain + foot.temperature_offset,
			"oben an der Hand kaelter (%.0f° vs. Bogenfuss %.0f°)" % [
			mountain + hand.temperature_offset, mountain + foot.temperature_offset])
	var climb := map.find_path(&"arc_foot", &"arc_hand")
	_check(climb.size() >= 3 and climb.all(func(id: StringName) -> bool: return map.sector(id).region == R.LOOP_MOUNTAIN),
			"Aufstieg Bogenfuss -> Hand ueber %d Sektoren" % climb.size())


func _as_set(arr: Array) -> Dictionary:
	var out := {}
	for a in arr:
		out[a] = true
	return out


# --- 2. Aeussere Nischen + Arena-Ausbuchtungen -----------------------------------------
func _test_outer_niches() -> void:
	print("Aeussere Ziel-/Rueckzugs-Nischen je Gebiet")
	var purposes := {}
	for region in LOOPS:
		var niches := map.in_region(region).filter(func(s: WorldSectorData) -> bool: return s.dead_end)
		var ok := niches.all(func(s: WorldSectorData) -> bool: return _niche_ok(s))
		var sleep := niches.any(func(s: WorldSectorData) -> bool: return s.tags.has("sleep_spot"))
		for s in niches:
			for t in s.tags:
				if WorldSectorData.SPOT_TAGS.has(t):
					purposes[t] = true
		_check(niches.size() >= 1 and ok and sleep, "%s: %d aeussere Nischen mit Zweck, aussen liegend, eine Ruhe-Nische" % [
				R.keys()[region], niches.size()])
	_check(purposes.size() == WorldSectorData.SPOT_TAGS.size(), "Ruhe-, Rohstoff-, Futter- und Anomalie-Spots vorhanden %s" % str(purposes.keys()))


## Sackgasse mit einem Nachbarn, Zweck-Tag, auf der Karte weiter von der Kathedrale weg als ihr Nachbar.
func _niche_ok(s: WorldSectorData) -> bool:
	var n := map.neighbors(s.id)
	if n.size() != 1 or not Array(s.tags).any(func(t: String) -> bool: return WorldSectorData.SPOT_TAGS.has(t)):
		return false
	return s.map_position.length() > map.sector(n[0]).map_position.length()


func _test_arena_alcoves() -> void:
	print("Kampf-Arenen mit Rueckzugs-Ausbuchtung")
	var arena_loops := {}
	for boss in eco.catalog.bosses():
		for id in boss.home_sectors:
			var node := _instance(map.sector(id).scene_path) as WhiteboxSector
			var ok := node != null and not node.retreat_points().is_empty()
			_check(ok, "%s: Revier %s hat Ausbuchtung" % [boss.id, id])
			if ok:
				arena_loops[map.sector(id).region] = true
				await _check_retreat_into_alcove(boss, id, node)
			if node != null:
				node.free()
	_check(LOOPS.all(func(r: int) -> bool: return arena_loops.has(r)), "jedes Gebiet hat eine Arena mit Ausbuchtung")


## Angeschlagenes Monster zieht in die Ausbuchtung (bleibt in der Arena) und ruht dort.
func _check_retreat_into_alcove(boss: CreatureData, id: StringName, node: WhiteboxSector) -> void:
	await _frames(2)
	var m := BigMonster.create(boss)
	node.add_child(m)
	eco.plan_retreat(m, id, node)
	var alcove := node.retreat_points()[0]
	var outside := node.to_local(m.retreat_point)
	var half := node.size * 0.5
	_check(m.retreat_sector == &"" and m.retreat_point.distance_to(alcove) < 0.1
			and (absf(outside.x) > half.x or absf(outside.z) > half.y), "%s: Rueckzug in die Ausbuchtung hinter der Randwand" % boss.id)
	m.free()


# --- 3. Freischaltung -----------------------------------------------------------------
func _test_unlock_progression() -> void:
	print("Freischaltung der Gebiete")
	var blocked := map.links.filter(func(l: SectorLink) -> bool: return l.block != BLOCK.NONE and not l.monster_only)
	_check(blocked.all(func(l: SectorLink) -> bool: return l.has_unlock_condition()),
			"alle %d gesperrten Uebergaenge haben eine Freischalt-Bedingung (kein Dauer-Softlock)" % blocked.size())
	var reach := _reachable()
	var start_open := [&"forest_edge", &"root_forest", &"causeway", &"cliff_gate", &"forecourt", &"graveyard"]
	_check(start_open.all(func(id: StringName) -> bool: return reach.has(id)) and not reach.has(&"nave")
			and not _loop_open(reach, R.LOOP_SWAMP) and not _loop_open(reach, R.LOOP_MOUNTAIN),
			"Start: Festland, Landzunge, Vorhof + Friedhof offen; Kirchenschiff, Kueste, Felsbogen zu")
	var quests := world.get_node("QuestLog") as QuestLog
	var opened := [0]
	wm.link_unlocked.connect(func(_l: SectorLink) -> void: opened[0] += 1)
	quests._complete("forge", null)
	reach = _reachable()
	_check(opened[0] >= 1 and _loop_open(reach, R.LOOP_MOUNTAIN) and not _loop_open(reach, R.LOOP_SWAMP)
			and reach.has(&"roof") and not reach.has(&"nave"),
			"Auftrag 'Funken am Amboss' oeffnet den Felsbogen (Absprung von der Hand aufs Dach)")
	for id: String in QuestLog.QUESTS:
		if quests.state(id) != QuestLog.State.DONE:
			quests._complete(id, null)
	var roster := g.get_node("SpiritRoster") as SpiritRosterComponent
	var bosses := eco.catalog.bosses()
	for i in bosses.size():
		var home: StringName = bosses[i].home_sectors[0]
		_check(_reachable().has(home), "%d Essenz(en): Revier von %s (%s) erreichbar" % [i, bosses[i].id, home])
		roster.recover_essence(bosses[i].element)
		reach = _reachable()
		if i == 0:
			_check(_loop_open(reach, R.LOOP_SWAMP) and not reach.has(&"nave"), "1. Essenz oeffnet die Kueste")
		elif i == 1:
			_check(reach.has(&"nave"), "2. Essenz oeffnet das Kirchenschiff")
	_check(reach.size() == map.sectors.size(), "voller Fortschritt: alle %d Sektoren erreichbar" % map.sectors.size())


## Vom HQ aus fuer den Spieler erreichbare Sektoren (Einbahn, monster_only und Laufzeit-Sperren beachtet).
func _reachable() -> Dictionary:
	var seen := {map.start_sector: true}
	var queue: Array[StringName] = [map.start_sector]
	while not queue.is_empty():
		var cur: StringName = queue.pop_front()
		for n in map.neighbors(cur):
			if not seen.has(n) and wm.block_of(map.link_between(cur, n)) == BLOCK.NONE:
				seen[n] = true
				queue.append(n)
	return seen


## Sektoren des Gebiets (ohne Nischen) erreichbar.
func _loop_open(reach: Dictionary, region: int) -> bool:
	return map.in_region(region).all(func(s: WorldSectorData) -> bool: return s.dead_end or reach.has(s.id))


# --- 4. Uebergangs-Formen --------------------------------------------------------------
func _test_transition_shapes() -> void:
	print("Uebergaenge: hoch, breit, lang, geschlaengelt, ohne Durchblick")
	for path in TRANSITION_SCENES:
		var gate := _gate_fixture(path)
		await _frames(4)
		var label: String = path.get_file().get_basename()
		var mouth := gate.mouth_size()
		_check(mouth.x >= WhiteboxSector.GATE_GAP + 2.0 and mouth.y >= WhiteboxSector.GATE_HEIGHT + 2.0
				and gate.door_size.x >= gate.cross_section.x and gate.door_size.y >= gate.cross_section.y,
				"%s: Torrahmen deckt die Tor-Luecke, Barriere den ganzen Querschnitt" % label)
		if gate is RockPassTransition:
			_check_pass_shape(gate as RockPassTransition, label)
		if not gate is SlopedCaveShortcut:
			_check(not _sight_free(gate), "%s: kein Durchblick vom Eingang bis zum Ausgang" % label)
		gate.free()
		await _frames(1)


func _check_pass_shape(gate: RockPassTransition, label: String) -> void:
	var sway := 0.0
	for p in gate.curve.get_baked_points():
		sway = maxf(sway, absf(p.x))
	var need := gate.cross_section.x * 0.5 + gate.wall_thickness + CURVE_CLEARANCE
	var radius := _min_radius(gate)
	_check(gate.length >= MIN_PASS_LENGTH and gate.cross_section.x >= MIN_PASS_WIDTH
			and gate.cross_section.y >= WhiteboxSector.GATE_HEIGHT and sway >= gate.cross_section.x * 0.5,
			"%s: %.0f m lang, %.0f m breit, Waende %.0f m, Ausschlag %.0f m" % [
			label, gate.length, gate.cross_section.x, gate.cross_section.y, sway])
	_check(radius >= need, "%s: engste Kurve r = %.0f m >= %.0f m (Schwingen ohne Haengenbleiben)" % [label, radius, need])


## Kleinster Kruemmungsradius der Mittellinie (Grundriss), Umkreis ueber je drei Punkte im Abstand 4 m.
func _min_radius(gate: SeamlessLoadingGate) -> float:
	var best := INF
	var off := 4.0
	while off <= gate.length - 4.0:
		var a := gate.curve.sample_baked(off - 4.0)
		var b := gate.curve.sample_baked(off)
		var c := gate.curve.sample_baked(off + 4.0)
		var p := [Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)]
		var cross := absf((p[1] - p[0]).cross(p[2] - p[0]))
		if cross > 0.0001:
			best = minf(best, p[0].distance_to(p[1]) * p[1].distance_to(p[2]) * p[2].distance_to(p[0]) / (2.0 * cross))
		off += 2.0
	return best


## Sichtlinie in Augenhoehe vom Anfang bis zum Ende frei (nur sichtbare Geometrie)?
func _sight_free(gate: SeamlessLoadingGate) -> bool:
	var lift := Vector3.UP * (EYE_HEIGHT - gate.cross_section.y * 0.5)
	var from := gate.to_global(gate.curve.sample_baked(3.0)) + lift
	var to := gate.to_global(gate.curve.sample_baked(gate.length - 3.0)) + lift
	return _ray(from, to, VISIBLE_MASK).is_empty()


# --- 5. Weltgrenzen -------------------------------------------------------------------
## Jeder Uebergang allein (beide Seiten entladen -> Barrieren zu): aus dem Inneren entkommt kein Strahl.
func _test_transitions_sealed() -> void:
	print("Uebergaenge allein: dicht")
	for path in TRANSITION_SCENES:
		var gate := _gate_fixture(path)
		await _frames(4)
		var leaks := _probe(_gate_points(gate))
		_check(leaks.is_empty(), "%s: %d Sonden-Strahlen, keine Luecke %s" % [
				path.get_file().get_basename(), _gate_points(gate).size() * _dirs.size(), _first(leaks)])
		gate.free()
		await _frames(1)


## Jeder Sektor samt aller Spieler-Uebergaenge (wie vom WorldMapManager eingesetzt): kein Strahl ins Leere,
## Uebergaenge ueberschneiden sich weder gegenseitig noch mit dem Sektor.
func _test_sectors_sealed() -> void:
	print("Sektoren + Uebergaenge: lueckenlose Weltgrenze")
	for s in map.sectors:
		var node := _instance(s.scene_path)
		await _frames(1)
		var gates: Array[SeamlessLoadingGate] = []
		for l in map.links_of(s.id):
			if not l.monster_only:
				var gate := wm.make_gate(l, s.id, node)
				areas.add_child(gate)
				gates.append(gate)
		await _frames(4)
		var points := _sector_points(node)
		for gate in gates:
			points.append_array(_gate_points(gate))
		var leaks := _probe(points)
		_check(leaks.is_empty(), "%s (+%d Uebergaenge): %d Strahlen, keine Luecke %s" % [
				s.id, gates.size(), points.size() * _dirs.size(), _first(leaks)])
		_check(_overlaps(node, gates).is_empty(), "%s: Uebergaenge ueberschneiden sich nicht %s" % [s.id, _overlaps(node, gates)])
		for gate in gates:
			gate.free()
		node.free()
		await _frames(1)


## Sondenpunkte im Sektor: Raster in drei Hoehen, vor jedem Tor, in jeder Ausbuchtung.
func _sector_points(node: Node3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var sector := node as WhiteboxSector
	if sector == null:
		return out
	var half := sector.size * 0.5 - Vector2(3, 3)
	var h := sector.wall_height()
	for i in SECTOR_GRID:
		for j in SECTOR_GRID:
			var x := lerpf(-half.x, half.x, float(i) / (SECTOR_GRID - 1))
			var z := lerpf(-half.y, half.y, float(j) / (SECTOR_GRID - 1))
			for y in [1.5, h * 0.5, h - 1.5]:
				out.append(sector.to_global(Vector3(x, y, z)))
	for m in sector.exits():
		for x in [-WhiteboxSector.GATE_GAP * 0.5 + 1.0, 0.0, WhiteboxSector.GATE_GAP * 0.5 - 1.0]:
			for y in [1.5, WhiteboxSector.GATE_HEIGHT - 1.5, WhiteboxSector.GATE_HEIGHT + 3.0]:
				out.append(m.global_transform * Vector3(x, y, -3.0))
	for p in sector.retreat_points():
		for y in [1.5, h - 1.5]:
			out.append(p + Vector3.UP * y)
	return out


## Sondenpunkte im Uebergang: alle GATE_PROBE_STEP m Mitte + vier Ecken des Querschnitts (Ellipse: innen).
func _gate_points(gate: SeamlessLoadingGate) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var half := gate.cross_section * 0.5
	var corner := half - Vector2(1.5, 1.5) if gate is RockPassTransition else half * 0.6
	var off := 5.0
	while off <= gate.length - 5.0:
		var f := gate.curve.sample_baked_with_rotation(off)
		for local in [Vector2.ZERO, corner, -corner, Vector2(corner.x, -corner.y), Vector2(-corner.x, corner.y)]:
			out.append(gate.to_global(f * Vector3(local.x, local.y, 0)))
		off += GATE_PROBE_STEP
	return out


## Strahlen in 26 Richtungen von jedem Punkt; Rueckgabe: Strahlen ohne Treffer (= Luecke ins Leere).
func _probe(points: Array[Vector3]) -> Array[String]:
	var leaks: Array[String] = []
	for point in points:
		var p := point + PROBE_JITTER
		for d in _dirs:
			if _ray(p, p + d * PROBE_LEN).is_empty():
				leaks.append("%s -> %s" % [p.round(), d.snapped(Vector3.ONE * 0.01)])
	return leaks


## Paare von Uebergaengen bzw. Uebergang/Sektor, deren Innenraeume sich durchdringen.
func _overlaps(node: Node3D, gates: Array[SeamlessLoadingGate]) -> Array[String]:
	var out: Array[String] = []
	for i in gates.size():
		if node is WhiteboxSector and _enters_sector(node as WhiteboxSector, gates[i]):
			out.append("%s -> Sektor" % gates[i].name)
		for j in range(i + 1, gates.size()):
			if _gates_touch(gates[i], gates[j]):
				out.append("%s x %s" % [gates[i].name, gates[j].name])
	return out


func _reach(gate: SeamlessLoadingGate) -> float:
	var wall: float = (gate as RockPassTransition).wall_thickness if gate is RockPassTransition else SeamlessLoadingGate.WALL
	return gate.cross_section.x * 0.5 + wall


## Mittellinie (nach der Torzone) laeuft in den Sektor-Innenraum hinein?
func _enters_sector(sector: WhiteboxSector, gate: SeamlessLoadingGate) -> bool:
	var e := _reach(gate)
	var half := sector.size * 0.5
	var off := 2.0 * e + WhiteboxSector.WALL_THICKNESS
	while off <= gate.length:
		var p := sector.to_local(gate.to_global(gate.curve.sample_baked(off)))
		if absf(p.x) < half.x + e and absf(p.z) < half.y + e:
			return true
		off += 4.0
	return false


func _gates_touch(a: SeamlessLoadingGate, b: SeamlessLoadingGate) -> bool:
	var need := _reach(a) + _reach(b)
	var height := (a.cross_section.y + b.cross_section.y) * 0.5
	var pa := a.curve.get_baked_points()
	var pb := b.curve.get_baked_points()
	for i in range(0, pa.size(), 10):
		var ga := a.to_global(pa[i])
		for k in range(0, pb.size(), 10):
			var gb := b.to_global(pb[k])
			if Vector2(ga.x - gb.x, ga.z - gb.z).length() < need and absf(ga.y - gb.y) < height:
				return true
	return false


## Decke: Guardian-Kapsel prallt ab, Greifhaken-Strahl geht durch (nicht anhakbar).
func _test_ceiling() -> void:
	print("Unsichtbare Decke ueber Sektor und Pass")
	var sector := _instance("res://scenes/areas/world/causeway.tscn") as WhiteboxSector
	await _frames(3)
	var top := sector.to_global(Vector3(0, sector.wall_height() - 4.0, 0))
	_check(_capsule_blocked(top, Vector3.UP * 30.0), "Sektor: Kapsel kommt nicht ueber die Wandhoehe")
	_check(_ray(top, top + Vector3.UP * 30.0, g.grapple_mask).is_empty(), "Sektor: Haken greift nicht an der Decke")
	_check(g.collision_mask & WhiteboxSector.BOUNDARY_LAYER != 0 and g.grapple_mask & WhiteboxSector.BOUNDARY_LAYER == 0,
			"Guardian kollidiert mit der Weltgrenze, Haken-Maske nicht")
	sector.free()
	var gate := _gate_fixture(TRANSITION_SCENES[2])
	await _frames(3)
	var f := gate.curve.sample_baked_with_rotation(gate.length * 0.5)
	var p := gate.to_global(f * Vector3(0, gate.cross_section.y * 0.5 - 3.0, 0))
	_check(_capsule_blocked(p, Vector3.UP * 20.0), "Pass: Kapsel schwingt nicht ueber die Felswand hinaus")
	gate.free()
	await _frames(1)


# --- 6. Absturz-Rettung ---------------------------------------------------------------
func _test_fall_rescue() -> void:
	print("Absturz-Rettung")
	_place(PARK_POS)
	await _frames(20)
	var safe := g.global_position
	var limit := wm.fall_limit()
	_check(g.is_on_floor() and limit < safe.y - WorldMapManager.FALL_MARGIN + 1.0, "Grenze %.0f m unter dem tiefsten Boden" % (safe.y - limit))
	_place(Vector3(safe.x + 30.0, limit - 5.0, safe.z))
	await _frames(3)
	_check(g.global_position.distance_to(safe) < 1.0 and g.velocity == Vector3.ZERO, "aus der Welt gefallen -> zurueck auf sicheren Boden")
	wm._safe.clear()
	_place(Vector3(safe.x, limit - 5.0, safe.z))
	await _frames(3)
	_check(g.global_position.y > limit + WorldMapManager.FALL_MARGIN - 5.0, "ohne sichere Position: Spawn des Sektors")


# --- Helfer ---------------------------------------------------------------------------
func _instance(path: String) -> Node3D:
	_place(PARK_POS)
	var node := (load(path) as PackedScene).instantiate() as Node3D
	node.position = FIXTURE_POS
	areas.add_child(node)
	return node


func _gate_fixture(path: String) -> SeamlessLoadingGate:
	_place(PARK_POS)
	var gate := (load(path) as PackedScene).instantiate() as SeamlessLoadingGate
	gate.scene_a = ""
	gate.scene_b = ""
	gate.position = FIXTURE_POS
	areas.add_child(gate)
	return gate


func _place(pos: Vector3) -> void:
	g.global_position = pos
	g.velocity = Vector3.ZERO
	g.reset_physics_interpolation()


func _ray(from: Vector3, to: Vector3, mask := 0xFFFFFFFF) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask, [g.get_rid()])
	return g.get_world_3d().direct_space_state.intersect_ray(q)


func _capsule_blocked(from: Vector3, motion: Vector3) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = g.collision_mask
	q.exclude = [g.get_rid()]
	q.transform = Transform3D(Basis(), from)
	q.motion = motion
	return g.get_world_3d().direct_space_state.cast_motion(q)[0] < 1.0


func _first(leaks: Array[String]) -> String:
	return "" if leaks.is_empty() else "(%d, z. B. %s)" % [leaks.size(), leaks[0]]


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [FAIL] ") + label)
	if not ok:
		_fails += 1
