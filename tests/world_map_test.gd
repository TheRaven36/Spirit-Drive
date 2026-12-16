extends SceneTree
## Headless-Test fuer die Kathedralen-Karte:
##   1. Datengetriebener Graph: HQ, Festland, Landzunge, Kathedrale, Felsbogen + Kueste mit Dead-End-Nischen,
##      monster_only, Einbahnstrassen, keine Sektor-Obergrenze, Hardcore-Platzhalter, Whitebox-Szenen.
##   2. Sperren: ROCK_BLOCK / BURNABLE_GROWTH / CLASH_TREE blockieren Durchgang + Laden, unlock_gate() oeffnet.
##   3. Lager (CampUnlockState) + Schnellreise nur aus einer SafeZone.
##   4. Streaming-Kette ueber den WorldMapManager (immer nur das aktive Areal geladen) + Vorladen der Nachbarn.
## Aufruf: godot --headless --path . --script res://tests/world_map_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const A := SeamlessLoadingGate.End.A
const B := SeamlessLoadingGate.End.B
const R := WorldSectorData.Region
const CAMP := WorldSectorData.CampUnlockState
const BLOCK := SectorLink.GateBlockType
const LOAD_TIMEOUT_FRAMES := 900
## Freie Flaeche fuer die einzelnen Sperr-Test-Gates (weit weg von der Hoehle).
const BLOCK_TEST_ORIGIN := Vector3(3000, 0, 0)

var _fails := 0
var map: WorldMapData
var world: Node
var g: GuardianController
var wm: WorldMapManager


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	map = load("res://data/world/cathedral_world.tres")
	_test_graph_structure()
	_test_regions()
	_test_cathedral_layouts()
	_test_cathedral_details()
	_test_arc_details()
	_test_coast_details()
	_test_monster_and_one_way()
	_test_no_sector_limit()
	_test_hardcore_placeholder()
	_test_sector_scenes()

	world = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	g = world.get_node("Guardian")
	g.get_node("SpiritEntity").process_mode = Node.PROCESS_MODE_DISABLED
	wm = world.get_node("WorldMap")
	(world.get_node("QuestLog") as QuestLog).raise_level("transport", 1)  # Versorgungsweg: tests/base_progress_test.gd
	await _frames(10)

	await _test_gate_blocks()
	_test_camp_states()
	await _test_chain_to_hq()
	await _test_fast_travel()
	await _test_chain_from_center()

	print("WORLD MAP TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


# --- 1. Graph -------------------------------------------------------------
func _test_graph_structure() -> void:
	print("Kathedralen-Graph")
	var ids := {}
	for s in map.sectors:
		ids[s.id] = true
	_check(ids.size() == map.sectors.size() and map.sectors.size() >= 15,
			"%d eindeutige Sektoren (Richtwert 15-20+, ohne Obergrenze)" % map.sectors.size())
	_check(map.links.all(func(l: SectorLink) -> bool: return ids.has(l.from_sector) and ids.has(l.to_sector)),
			"alle %d Links verbinden existierende Sektoren" % map.links.size())
	_check(map.sector(map.start_sector).region == R.HEADQUARTERS
			and map.sector(map.start_sector).camp == WorldSectorData.CampKind.HEADQUARTERS, "Start = Hauptquartier")
	_check(map.in_region(R.STEM).size() >= 2 and map.in_region(R.CENTER).size() >= 4,
			"Landzunge %d / Kathedrale %d Sektoren" % [map.in_region(R.STEM).size(), map.in_region(R.CENTER).size()])
	var path := map.find_path(&"hq", &"forecourt")
	var via := path.slice(1, -1).all(func(id: StringName) -> bool:
			return map.sector(id).region in [R.LOOP_NATURE, R.STEM])
	_check(path.size() >= 5 and via, "HQ -> Vorhof ueber Festland + Landzunge (%d Sektoren dazwischen)" % (path.size() - 2))
	var kinds := {}
	for i in path.size() - 1:
		kinds[map.link_between(path[i], path[i + 1]).transition] = true
	_check(kinds.size() >= 2, "Weg mit abwechselnden Uebergangs-Typen (%d)" % kinds.size())
	var unreachable := map.sectors.filter(func(s: WorldSectorData) -> bool:
			return map.find_path(&"hq", s.id).is_empty() or map.find_path(s.id, &"hq").is_empty())
	_check(unreachable.is_empty(), "jeder Sektor vom HQ erreichbar und zurueck (kein Softlock)")
	_check(map.sector(&"cathedral_cave").scene_path == "res://scenes/test_arena.tscn",
			"Kathedralen-Hoehle (test_arena) als Nische am HQ angebunden")


func _test_regions() -> void:
	print("Gebiete um die Kathedrale")
	for region in [R.LOOP_NATURE, R.LOOP_SWAMP, R.LOOP_MOUNTAIN]:
		var secs := map.in_region(region)
		var route := secs.filter(func(s: WorldSectorData) -> bool: return not s.dead_end)
		var niches := secs.filter(func(s: WorldSectorData) -> bool: return s.dead_end)
		var niche_ok := niches.all(func(s: WorldSectorData) -> bool: return map.neighbors(s.id).size() == 1)
		_check(route.size() >= 2 and niches.size() >= 1 and niche_ok,
				"%s: %d Sektoren + %d Dead-End-Nischen" % [R.keys()[region], route.size(), niches.size()])
	# Felsbogen: vom Vorhof hinauf, ueber die Hand zurueck auf Dach und Vorhof (Rundlauf).
	var up := map.find_path(&"forecourt", &"arc_hand")
	_check(up.slice(1, -1).all(func(id: StringName) -> bool: return map.sector(id).region == R.LOOP_MOUNTAIN)
			and map.neighbors(&"arc_hand").has(&"roof") and map.neighbors(&"arc_hand").has(&"forecourt"),
			"Felsbogen: Aufstieg vom Vorhof, Absprung zurueck auf Dach + Vorhof")
	# Kueste: zweiter Weg Kathedrale -> Festland ohne Landzunge und HQ-Abkuerzung.
	var m := map.duplicate(true) as WorldMapData
	m.links = m.links.filter(func(l: SectorLink) -> bool:
			return [l.from_sector, l.to_sector].all(func(id: StringName) -> bool:
				return not m.sector(id).region in [R.STEM, R.HEADQUARTERS]))
	var coast := m.find_path(&"graveyard", &"forest_edge")
	_check(coast.size() > 2 and coast.slice(1, -1).all(func(id: StringName) -> bool:
			return m.sector(id).region == R.LOOP_SWAMP), "Kueste: Friedhof -> Klippen -> Fluss -> Festland")
	_check(map.sector(&"forest_edge").tags.has("flying_grapple_minions")
			and map.sector(&"root_forest").tags.has("hidden_adds"), "Wald: Metadaten Versteck-Adds + Flug-Minions")
	_check(map.sector(&"estuary").tags.has("river") and map.sector(&"estuary").tags.has("sea"),
			"Muendung: Fluss trifft das Meer")


## Kathedrale, Felsspirale und Hand als eigene Grundrisse.
func _test_cathedral_layouts() -> void:
	print("Kathedralen-Grundrisse")
	var expected := {&"forecourt": WhiteboxSector.Layout.FORECOURT, &"nave": WhiteboxSector.Layout.NAVE,
			&"roof": WhiteboxSector.Layout.ROOF, &"graveyard": WhiteboxSector.Layout.GRAVEYARD,
			&"arc_spiral": WhiteboxSector.Layout.ROCK_SPIRAL, &"arc_hand": WhiteboxSector.Layout.HAND,
			&"river_bend": WhiteboxSector.Layout.RIVER, &"root_forest": WhiteboxSector.Layout.FOREST,
			&"cliff_path": WhiteboxSector.Layout.COAST, &"wreck_cove": WhiteboxSector.Layout.COVE}
	var wrong: Array[String] = []
	for id: StringName in expected:
		var node := (load(map.sector(id).scene_path) as PackedScene).instantiate() as WhiteboxSector
		if node.layout != expected[id]:
			wrong.append(str(id))
		node.free()
	_check(wrong.is_empty(), "Vorhof/Schiff/Dach/Friedhof, Spirale/Hand, Fluss/Wald, Kueste/Wrackbucht %s" % str(wrong))


## Kirchenschiff mit Fenstern, Fensterrose und Lichtkegeln; Vorhof mit Fassade, die weit ueber die Wand ragt.
func _test_cathedral_details() -> void:
	print("Kathedralen-Details")
	var nave := (load(map.sector(&"nave").scene_path) as PackedScene).instantiate() as WhiteboxSector
	root.add_child(nave)
	var shafts := nave.find_children("*", "SpotLight3D", false, false)
	_check(nave.get_node_or_null("Windows") != null and nave.get_node_or_null("RoseWindow") != null and shafts.size() >= 4,
			"Kirchenschiff: Lanzettfenster, Fensterrose, %d Lichtkegel" % shafts.size())
	nave.free()
	var court := (load(map.sector(&"forecourt").scene_path) as PackedScene).instantiate() as WhiteboxSector
	root.add_child(court)
	var facade := court.get_node_or_null("Facade") as MultiMeshInstance3D
	var top := 0.0
	for b: Dictionary in court._facade_boxes(Vector3.ZERO, Vector3.FORWARD, 0.0):  # headless: MultiMesh ohne Daten
		top = maxf(top, b.xf.origin.y + b.size.y * 0.5)
	_check(facade != null and facade.get_child_count() == 0 and top > 4.0 * court.wall_height(),
			"Vorhof: Fassade mit Tuermen ragt %.0f m auf (nur Optik, keine Collision)" % top)
	court.free()


## Felsbogen: Silhouette folgt der Karte (Fuss Richtung Bogenfuss, Handgelenk Richtung Hand) und haengt als Hand
## ueber den Tuermen; Spiralgrat mit Felsbogen am freien Rand; im Hand-Areal greifen die Finger auf den Kern.
func _test_arc_details() -> void:
	print("Felsbogen-Details")
	var spiral := (load(map.sector(&"arc_spiral").scene_path) as PackedScene).instantiate() as WhiteboxSector
	var arc := spiral._arc_boxes(Vector3.ZERO)
	var nave := map.sector(&"nave").map_position
	var towers := 0.0
	for b: Dictionary in spiral._facade_boxes(Vector3.ZERO, Vector3.FORWARD, 0.0):
		towers = maxf(towers, b.xf.origin.y + b.size.y * 0.5)
	var hand_low := INF
	for b: Dictionary in arc.slice(WhiteboxSector.ARC_SEGMENTS + 1):
		hand_low = minf(hand_low, _low_corner(b).y)
	_check(_toward(arc[0].xf.origin, map.sector(&"arc_foot").map_position - nave)
			and _toward(arc[WhiteboxSector.ARC_SEGMENTS - 1].xf.origin, map.sector(&"arc_hand").map_position - nave)
			and hand_low > towers, "Silhouette: Bogen steigt Richtung Bogenfuss auf, Hand haengt ueber den Tuermen (%.0f > %.0f m)" % [
			hand_low, towers])
	var top := spiral.pillar_height.y
	var arch := spiral._spiral_arch_boxes(top)
	var head: float = 0.0 if arch.is_empty() else arch.back().xf.origin.y
	_check(not arch.is_empty() and spiral.exits().all(func(m: Marker3D) -> bool:
			return m.position.distance_to(arch[0].xf.origin) > WhiteboxSector.CLEAR_RADIUS) and head > 0.6 * top,
			"Spiralgrat: Felsbogen springt am freien Rand auf und laeuft auf %.0f m in den Kern" % head)
	spiral.free()
	var hand := (load(map.sector(&"arc_hand").scene_path) as PackedScene).instantiate() as WhiteboxSector
	var core_top := hand.pillar_height.y * WhiteboxSector.HAND_CORE
	var boxes := hand._hand_boxes()
	var tip := Vector3.INF
	for b: Dictionary in boxes.slice(2):
		var low := _low_corner(b)
		tip = low if low.y < tip.y else tip
	_check(_low_corner(boxes[1]).y > core_top + 10.0 and tip.y < core_top + 3.0
			and Vector2(tip.x, tip.z).length() < WhiteboxSector.SPIRAL_CORE * 0.5,
			"Hand: Handflaeche ueber dem Kern (%.0f m), Finger greifen auf seinen Gipfel (%.0f m)" % [core_top, tip.y])
	hand.free()


## Kueste und Fluss: Fluss stroemt vom Wasserfall (Suedwand, Felslippe, nur Optik) weg; an der Kueste rollen die
## Wellen ans Land, ein Felstor steht im Meer; in der Wrackbucht liegt das Schiff im Flachwasser, Tore frei.
func _test_coast_details() -> void:
	print("Kueste + Fluss")
	var river := (load(map.sector(&"river_bend").scene_path) as PackedScene).instantiate() as WhiteboxSector
	root.add_child(river)
	var water := river.get_node("Water") as MeshInstance3D
	var flow: Vector2 = (water.mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter("flow")
	var fall := river.get_node_or_null("Waterfall") as MeshInstance3D
	var lip: Dictionary = river._river_boxes()[0]
	_check(flow.y < 0.0 and fall != null and fall.get_child_count() == 0
			and fall.position.z > river.size.y * 0.5 - 3.0 and lip.xf.origin.y > river.pillar_height.y,
			"Fluss: Wasserfall ueber Felslippe an der Suedwand, Stroemung nach Norden (%.1f m/s)" % -flow.y)
	river.free()
	for id: StringName in [&"cliff_path", &"estuary"]:
		var coast := (load(map.sector(id).scene_path) as PackedScene).instantiate() as WhiteboxSector
		var arch := coast._sea_arch_boxes()
		var apex := 0.0
		for b: Dictionary in arch:
			apex = maxf(apex, b.xf.origin.y)
		var ws := coast._water_side()
		_check(not arch.is_empty() and apex > WhiteboxSector.SEA_ARCH.y * 0.8
				and coast._water_flow().dot(Vector2(ws.x, ws.z)) < 0.0,
				"%s: Felstor im Meer (%.0f m), Wellen rollen ans Land" % [id, apex])
		coast.free()
	var cove := (load(map.sector(&"wreck_cove").scene_path) as PackedScene).instantiate() as WhiteboxSector
	var wreck := cove._wreck_boxes()
	var keep := cove._keep_clear_points()
	var wet := wreck.filter(func(b: Dictionary) -> bool:
			return cove.water_rect.grow(4.0).has_point(Vector2(b.xf.origin.x, b.xf.origin.z)))
	_check(cove.layout == WhiteboxSector.Layout.COVE and wreck.size() > WhiteboxSector.WRECK_RIBS * 2
			and wet.size() * 2 > wreck.size() and wreck.all(func(b: Dictionary) -> bool:
				return not WhiteboxSector._near(b.xf.origin, keep, WhiteboxSector.CLEAR_RADIUS)),
			"Wrackbucht: Wrack mit %d Teilen im Flachwasser, Tor/Spawn/Ausbuchtung frei" % wreck.size())
	cove.free()


## Liegt p (x/z) etwa in Kartenrichtung dir?
func _toward(p: Vector3, dir: Vector2) -> bool:
	return absf(Vector2(p.x, p.z).angle_to(dir)) < deg_to_rad(30.0)


## Tiefste Ecke einer Box-Beschreibung (WhiteboxSector._box).
func _low_corner(b: Dictionary) -> Vector3:
	var low := Vector3.INF
	for i in 8:
		var corner: Vector3 = b.xf * ((Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1) - Vector3.ONE * 0.5) * b.size)
		low = corner if corner.y < low.y else low
	return low


func _test_monster_and_one_way() -> void:
	print("monster_only + Einbahnstrassen")
	var monster_links := map.links.filter(func(l: SectorLink) -> bool: return l.monster_only)
	_check(monster_links.size() >= 4, "%d exklusive Monster-Pfade" % monster_links.size())
	_check(not map.neighbors(&"root_forest").has(&"river_bend")
			and map.neighbors(&"root_forest", true).has(&"river_bend"), "Wurzelwald -> Fluss nur fuer Monster")
	var p_player := map.find_path(&"nave", &"graveyard")
	var p_monster := map.find_path(&"nave", &"graveyard", true)
	_check(p_monster.size() == 2 and p_player.size() > 2, "Kathedrale: Monster flieht direkt (%d), Spieler laeuft (%d)" % [
			p_monster.size(), p_player.size()])
	var drop := map.link_between(&"arc_hand", &"roof")
	_check(drop.one_way and drop.transition == SectorLink.TransitionType.SLOPED_SHORTCUT,
			"Hand: Absprung aufs Dach als Einbahn-Shortcut")
	_check(map.neighbors(&"arc_hand").has(&"roof") and not map.neighbors(&"roof").has(&"arc_hand"),
			"Absprung nur Hand -> Dach, nicht zurueck")
	_check(map.neighbors(&"forecourt").has(&"hq") and not map.neighbors(&"hq").has(&"forecourt"),
			"Abkuerzung Vorhof -> HQ als Einbahnstrasse")
	var blocks := {}
	for l in map.links:
		blocks[l.block] = true
	_check(blocks.has(BLOCK.ROCK_BLOCK) and blocks.has(BLOCK.BURNABLE_GROWTH) and blocks.has(BLOCK.CLASH_TREE),
			"Daten enthalten ROCK_BLOCK, BURNABLE_GROWTH und CLASH_TREE")


func _test_no_sector_limit() -> void:
	print("Keine Sektor-Obergrenze")
	var m := map.duplicate(true) as WorldMapData
	var before := m.sectors.size()
	for i in 5:
		var s := WorldSectorData.new()
		s.id = StringName("extra_%d" % i)
		s.region = R.LOOP_NATURE
		m.sectors.append(s)
		var l := SectorLink.new()
		l.from_sector = &"moss_hollow" if i == 0 else StringName("extra_%d" % (i - 1))
		l.to_sector = s.id
		m.links.append(l)
	_check(m.sectors.size() == before + 5 and m.find_path(&"hq", &"extra_4").size() > 5,
			"5 Sektoren ergaenzt -> sofort im Graph erreichbar")
	m.sectors.remove_at(m.sectors.size() - 1)
	_check(m.sector(&"extra_4") == null and map.sector(&"extra_0") == null, "Entfernen ok, Original-Map unveraendert")


func _test_hardcore_placeholder() -> void:
	print("Hardcore-Kontrast-Map (Platzhalter)")
	var hc: WorldMapData = load("res://data/world/hardcore_contrast_map.tres")
	_check(hc != null and not hc.enabled and hc.map_id == &"hardcore_contrast", "Platzhalter-Map vorhanden, deaktiviert")
	_check(R.has("HARDCORE_FIRE") and R.has("HARDCORE_ICE"), "Regionen Feuer/Vulkan + Eis/Blizzard vorgemerkt")


func _test_sector_scenes() -> void:
	print("Whitebox-Szenen")
	var missing: Array[String] = []
	for s in map.sectors:
		if not ResourceLoader.exists(s.scene_path):
			missing.append(str(s.id))
			continue
		var node := (load(s.scene_path) as PackedScene).instantiate()
		for n in map.neighbors(s.id) + _incoming(s.id):
			if node.get_node_or_null("Exits/" + str(n)) == null:
				missing.append("%s/Exits/%s" % [s.id, n])
		if node is WhiteboxSector and node.get_node_or_null("Spawn") == null:
			missing.append("%s/Spawn" % s.id)
		if s.camp != WorldSectorData.CampKind.NONE and not (node.get_node_or_null("Camp") is HomebaseOutpost):
			missing.append("%s/Camp" % s.id)
		node.free()
	_check(missing.is_empty(), "alle Szenen mit Exit-Markern, Spawn und Camp %s" % str(missing))


## Nachbarn, die per Einbahnstrasse hereinkommen (brauchen ebenfalls einen Exit-Marker).
func _incoming(id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for l in map.links_of(id):
		if not l.monster_only and l.one_way and l.to_sector == id:
			out.append(l.from_sector)
	return out


# --- 2. Sperren -----------------------------------------------------------
func _test_gate_blocks() -> void:
	print("Blockierte Uebergaenge")
	var cases := [
		[BLOCK.ROCK_BLOCK, "res://scenes/transitions/rock_pass_canyon.tscn"],
		[BLOCK.BURNABLE_GROWTH, "res://scenes/organic_transition_tunnel.tscn"],
		[BLOCK.CLASH_TREE, "res://scenes/transitions/sloped_cave_shortcut.tscn"],
	]
	for i in cases.size():
		await _test_block(cases[i][0], cases[i][1], BLOCK_TEST_ORIGIN + Vector3(i * 600, 0, 0))
	await _test_one_way_rubble(BLOCK_TEST_ORIGIN + Vector3(cases.size() * 600, 0, 0))
	var link := map.link_between(&"forecourt", &"nave")
	var fired := [false]
	wm.link_unlocked.connect(func(_l: SectorLink) -> void: fired[0] = true, CONNECT_ONE_SHOT)
	_check(wm.block_of(link) == BLOCK.ROCK_BLOCK, "Manager: Vorhof -> Kirchenschiff startet mit ROCK_BLOCK")
	wm.unlock_link(link)
	_check(wm.block_of(link) == BLOCK.NONE and fired[0] and link.block == BLOCK.ROCK_BLOCK,
			"unlock_link: Laufzeit frei, Daten-Ressource unveraendert")


func _test_block(type: int, scene: String, origin: Vector3) -> void:
	var label: String = BLOCK.keys()[type]
	var gate := (load(scene) as PackedScene).instantiate() as SeamlessLoadingGate
	gate.position = origin
	gate.block_type = type
	gate.one_way_from = -1  # Abkuerzungs-Szene ist sonst Einbahn (Geroell an B, eigener Test)
	gate.scene_b = "res://scenes/areas/world/moss_hollow.tscn"
	gate.guardian_path = NodePath("../../Guardian")
	world.get_node("Areas").add_child(gate)
	await _frames(4)
	await _put_at(gate, 4.0)
	_check(gate.is_blocked() and gate.travel_from == -1 and not gate.is_loading(B), "%s: Loading Gate loest nicht aus" % label)
	_check(_blocked_at(gate, SeamlessLoadingGate.BLOCK_END_OFFSET)
			and _blocked_at(gate, gate.length - SeamlessLoadingGate.BLOCK_END_OFFSET),
			"%s: Collision versperrt beide Eingaenge" % label)
	_check(not _blocked_at(gate, gate.length * 0.5), "%s: keine Sackgasse – Mitte frei" % label)
	gate.unlock_gate()
	await _frames(3)
	_check(not gate.is_blocked() and not _blocked_at(gate, SeamlessLoadingGate.BLOCK_END_OFFSET)
			and not _blocked_at(gate, gate.length - SeamlessLoadingGate.BLOCK_END_OFFSET),
			"%s: unlock_gate() gibt den Weg frei" % label)
	if type == BLOCK.CLASH_TREE:
		await create_timer(SeamlessLoadingGate.TREE_FALL_TIME + 0.2).timeout
		var tree := gate.get_node("BlockerA/Tree") as Node3D
		_check(is_equal_approx(tree.rotation.z, PI * 0.5), "CLASH_TREE: Baum ist umgestuerzt (liegt quer)")
	else:
		await create_timer(SeamlessLoadingGate.PILE_SINK_TIME + 0.2).timeout
		_check(gate.pile_at(A) == null and gate.get_node_or_null("BlockerA") == null
				and gate.get_node_or_null("BlockerB") == null, "%s: Hindernis entfernt" % label)
	await _put_at(gate, 4.0)
	_check(gate.travel_from == A and (gate.is_loading(B) or gate.area(B) != null), "%s: danach laedt das Gate" % label)
	var area := await _wait_area(gate, B)
	_check(area != null, "%s: Ziel-Sektor angedockt" % label)
	if area != null:
		area.queue_free()
	gate.queue_free()
	await _frames(2)


## Einbahn: Geroell am falschen Eingang; wer aus der richtigen Richtung kommt, stoesst es weg.
func _test_one_way_rubble(origin: Vector3) -> void:
	var gate := (load("res://scenes/transitions/sloped_cave_shortcut.tscn") as PackedScene).instantiate() as SeamlessLoadingGate
	gate.position = origin
	gate.one_way_from = B
	gate.scene_a = "res://scenes/areas/world/moss_hollow.tscn"
	gate.guardian_path = NodePath("../../Guardian")
	world.get_node("Areas").add_child(gate)
	await _frames(4)
	_check(gate.pile_at(A) != null and gate.pile_at(A).name == "Rubble" and gate.pile_at(B) == null,
			"Einbahn: Geroell direkt am falschen Eingang, richtiger Eingang frei")
	_check(_blocked_at(gate, SeamlessLoadingGate.BLOCK_END_OFFSET), "Einbahn: falscher Eingang versperrt")
	var opened := [false]
	gate.shortcut_opened.connect(func() -> void: opened[0] = true)
	await _put_at(gate, gate.length - 4.0)
	await _put_at(gate, gate.length * 0.5)
	await _put_at(gate, 12.0)
	_check(opened[0] and gate.one_way_from == -1 and gate.pile_at(A) == null,
			"Einbahn: von innen durchquert -> Geroell weg, Abkuerzung beidseitig offen")
	var area := await _wait_area(gate, A)
	if area != null:
		area.queue_free()
	gate.queue_free()
	await _frames(2)


## Strahl durch den Durchgang (auf Viertel-Hoehe ueber dem Boden) entlang der Kurve um offset.
func _blocked_at(gate: SeamlessLoadingGate, offset: float) -> bool:
	var lift := gate.cross_section.y * 0.25
	var f0 := gate.curve.sample_baked_with_rotation(maxf(offset - 4.0, 0.5))
	var f1 := gate.curve.sample_baked_with_rotation(minf(offset + 4.0, gate.length - 0.5))
	var hit := _cast(gate.to_global(f0.origin - f0.basis.y * lift), gate.to_global(f1.origin - f1.basis.y * lift))
	return not hit.is_empty() and (hit.collider.name.begins_with("Blocker") or hit.collider.name == "Rubble")


# --- 3. Lager ---------------------------------------------------------------
func _test_camp_states() -> void:
	print("Lager-Zustaende (CampUnlockState)")
	var progress: GuardianProgress = g.get_node("Progress")
	_check(wm.camp_state(&"hq") == CAMP.TIER_1, "HQ startet als TIER_1")
	_check(wm.camp_state(&"forecourt") == CAMP.UNDISCOVERED and not wm.build_camp(&"forecourt", progress),
			"Vorhof-Lager unentdeckt, nicht baubar")
	wm.discover_camp(&"forecourt")
	_check(wm.camp_state(&"forecourt") == CAMP.AVAILABLE_FOR_BUILD, "entdeckt ohne Quest -> AVAILABLE_FOR_BUILD")
	wm.discover_camp(&"forest_edge")
	_check(wm.camp_state(&"forest_edge") == CAMP.LOCKED and not wm.build_camp(&"forest_edge", progress),
			"Vorposten mit Liefer-Quest -> LOCKED, nicht baubar")
	wm.complete_camp_quest(&"forest_edge")
	_check(wm.camp_state(&"forest_edge") == CAMP.AVAILABLE_FOR_BUILD, "Quest erledigt -> AVAILABLE_FOR_BUILD")
	var gold := progress.gold()
	_check(wm.build_camp(&"forecourt", progress) and wm.camp_state(&"forecourt") == CAMP.TIER_1
			and progress.gold() == gold - 300, "Vorhof-Lager gebaut (300 Gold) -> TIER_1")
	_check(not wm.upgrade_camp(&"forecourt", progress) and wm.camp_state(&"forecourt") == CAMP.TIER_1,
			"Ausbau ohne genug Gold scheitert")
	progress.materials["gold"] = 1000
	_check(wm.upgrade_camp(&"forecourt", progress) and wm.camp_state(&"forecourt") == CAMP.UPGRADED,
			"Ausbau -> UPGRADED")


# --- 4. Streaming-Kette + Schnellreise ---------------------------------------
func _test_chain_to_hq() -> void:
	print("Kette Hoehle -> HQ")
	var tunnel := world.get_node("Areas/Tunnel") as SeamlessLoadingGate
	var hq := await _traverse(tunnel, A)
	_check(hq != null and wm.loaded_sectors() == [&"hq"], "nur das HQ geladen")
	_check(hq != null and (hq.get_node("Camp") as Node3D).visible, "HQ-Camp (TIER_1) sichtbar")
	var pass_gate := wm.gate_for(map.link_between(&"hq", &"forest_edge"))
	_check(pass_gate is RockPassTransition and pass_gate.sector_a == &"hq", "Felspass HQ -> Waldsaum eingesetzt")
	_check(pass_gate != null and pass_gate.get_node("EntryAnchor").global_transform.is_equal_approx(
			hq.get_node("Exits/forest_edge").global_transform), "Pass sitzt am Exit-Marker")
	var shortcut := wm.gate_for(map.link_between(&"forecourt", &"hq"))
	_check(shortcut is SlopedCaveShortcut and shortcut.one_way_from == B, "Abkuerzung vom Vorhof: nur Richtung HQ")
	_check(shortcut != null and shortcut.pile_at(A) != null,
			"Abkuerzung: Felsen schon am HQ-Eingang (keine Sackgasse bis zur Barriere)")
	await _test_preload()


## Nachbarn + 2 Schritte entfernte Areale laden im Hintergrund vor; Gesperrtes und Fernes nicht.
func _test_preload() -> void:
	var path := func(id: StringName) -> String: return map.sector(id).scene_path
	var queued := func(id: StringName) -> bool:
		return wm.is_preloading(path.call(id)) or wm.is_preloaded(path.call(id))
	var dist := wm.distances(WorldMapManager.PRELOAD_DEPTH)
	_check(dist.get(&"forest_edge") == 1 and dist.get(&"causeway") == 2 and not dist.has(&"cliff_gate"),
			"Abstaende vom HQ: Waldsaum 1, Pilgerdamm 2, Torfelsen zu weit")
	_check(queued.call(&"forest_edge") and queued.call(&"causeway") and queued.call(&"root_forest"),
			"Nachbar + 2 Schritte entfernte Areale werden vorgeladen")
	_check(not queued.call(&"cliff_gate") and not queued.call(&"river_bend"),
			"nicht vorgeladen: zu weit (Torfelsen) oder hinter einer Sperre (Fluss)")
	for i in LOAD_TIMEOUT_FRAMES:
		if wm.is_preloaded(path.call(&"forest_edge")) and wm.is_preloaded(path.call(&"causeway")):
			break
		await process_frame
	_check(wm.is_preloaded(path.call(&"forest_edge")) and wm.is_preloaded(path.call(&"causeway")),
			"Vorladen fertig: Szenen liegen bereit")


func _test_fast_travel() -> void:
	print("Schnellreise")
	var hq := wm.sector_node(&"hq")
	_place(hq.get_node("Spawn").global_position + Vector3.UP)
	await _frames(4)
	_check(wm.is_in_safe_zone(g), "Guardian in der HQ-SafeZone")
	_check(not wm.can_fast_travel(g, &"estuary"), "kein Ziel: Lager noch nicht gebaut")
	_place(hq.global_position + Vector3(-200, 1.2, 0))  # ganzes HQ ist SafeZone -> westlich daneben (kein Uebergang)
	await _frames(4)
	_check(not wm.is_in_safe_zone(g) and not wm.fast_travel(g, &"forecourt"), "ausserhalb der SafeZone gesperrt")
	_place(hq.get_node("Spawn").global_position + Vector3.UP)
	await _frames(4)
	_check(wm.fast_travel(g, &"forecourt"), "aus der SafeZone zum Vorhof-Lager gestartet")
	for i in LOAD_TIMEOUT_FRAMES:
		if not wm.is_fast_travelling():
			break
		await process_frame
	await _frames(4)
	var court := wm.sector_node(&"forecourt")
	_check(court != null and wm.loaded_sectors() == [&"forecourt"] and not is_instance_valid(hq),
			"Szene gewechselt: nur der Vorhof geladen, HQ entladen")
	_check(court != null and g.global_position.distance_to(court.get_node("Spawn").global_position) < 3.0
			and wm.is_in_safe_zone(g), "Ankunft am Spawn im Vorhof-Lager")
	var player_links := map.links_of(&"forecourt").filter(func(l: SectorLink) -> bool: return not l.monster_only)
	_check(player_links.all(func(l: SectorLink) -> bool: return wm.gate_for(l) != null),
			"alle %d Uebergaenge des Vorhofs eingesetzt" % player_links.size())
	var nave := wm.gate_for(map.link_between(&"forecourt", &"nave"))
	_check(nave != null and not nave.is_blocked(), "freigeschaltetes Kirchenschiff: Gate ohne Sperre")


func _test_chain_from_center() -> void:
	print("Kette Vorhof -> Friedhof -> Vorhof -> Bogenfuss")
	var yard := await _traverse(wm.gate_for(map.link_between(&"forecourt", &"graveyard")), A)
	_check(yard != null and wm.loaded_sectors() == [&"graveyard"], "Friedhof geladen, Vorhof entladen")
	_check(wm.gate_for(map.link_between(&"nave", &"graveyard")) == null, "Monster-Pfad ohne Spieler-Uebergang")
	_check(wm.gate_for(map.link_between(&"forecourt", &"hq")) == null, "Uebergaenge des Vorhofs freigegeben")
	var cliff := wm.gate_for(map.link_between(&"graveyard", &"cliff_path"))
	_check(cliff != null and cliff.block_type == BLOCK.BURNABLE_GROWTH, "Kueste ohne Essenz von Ranken versperrt")
	var court := await _traverse(wm.gate_for(map.link_between(&"forecourt", &"graveyard")), B)
	_check(court != null and wm.loaded_sectors() == [&"forecourt"], "zurueck im Vorhof")
	var arc := map.link_between(&"forecourt", &"arc_foot")
	_check(wm.gate_for(arc) != null and wm.gate_for(arc).is_blocked(), "Felsbogen ohne Schmiede-Auftrag gesperrt")
	wm.unlock_link(arc)
	var foot := await _traverse(wm.gate_for(arc), A)
	_check(foot != null and wm.loaded_sectors() == [&"arc_foot"], "Bogenfuss geladen, Vorhof entladen")
	_check(wm.camp_state(&"arc_foot") == CAMP.LOCKED, "Vorposten beim Betreten entdeckt (LOCKED, Quest offen)")
	if foot == null:
		return
	_place(foot.get_node("Spawn").global_position + Vector3.UP)
	await _frames(4)
	var camp := foot.get_node("Camp") as Node3D
	_check(not camp.visible and not wm.is_in_safe_zone(g), "ungebautes Lager: unsichtbar, keine SafeZone")


## Guardian durch den Uebergang von Seite from tragen; liefert den angedockten Ziel-Sektor.
func _traverse(gate: SeamlessLoadingGate, from: int) -> Node3D:
	if gate == null:
		return null
	var to := B if from == A else A
	var start := 6.0 if from == A else gate.length - 6.0
	await _put_at(gate, start)
	await _put_at(gate, gate.length * 0.5)
	await _frames(2)
	var target := await _wait_area(gate, to)
	if target == null:
		return null
	await _put_at(gate, gate.length - start)  # bis ans Ende laufen: Durchgang abgeschlossen (Rueckweg moeglich)
	var marker := target.get_node_or_null("Exits/" + str(gate.sector_at(from))) as Node3D
	_check(marker != null and marker.global_transform.is_equal_approx(
			gate.get_node("EntryAnchor" if to == A else "ExitAnchor").global_transform),
			"%s am Exit-Marker angedockt" % gate.sector_at(to))
	_place(marker.global_position - marker.global_basis.z * 12.0 + Vector3.UP * 1.2)
	await _frames(4)
	return target


# --- Helfer ---------------------------------------------------------------
func _put_at(gate: SeamlessLoadingGate, offset: float) -> void:
	_place(gate.to_global(gate.curve.sample_baked(offset)))
	await _frames(2)


func _place(pos: Vector3) -> void:
	g.global_position = pos
	g.velocity = Vector3.ZERO
	g.reset_physics_interpolation()


func _wait_area(gate: SeamlessLoadingGate, end: int) -> Node3D:
	for i in LOAD_TIMEOUT_FRAMES:
		if not is_instance_valid(gate):
			return null
		if gate.area(end) != null:
			return gate.area(end)
		await process_frame
	return null


func _cast(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF, [g.get_rid()])
	return g.get_world_3d().direct_space_state.intersect_ray(q)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [FAIL] ") + label)
	if not ok:
		_fails += 1
