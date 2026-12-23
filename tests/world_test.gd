extends SceneTree
## Headless-Test der durchgehenden Welt (Landzunge statt Kasten-Areale): Kathedrale und Steilwand genau
## einmal an fester Weltposition (bleiben beim Zonen-Streaming unveraendert), Kathedrale am Wandfuss mit
## Portal zur Landzunge, Wand im Boden verankert, Fels ueber dem Dach (Nische), Zapfen in Hakenreichweite,
## Seitenfenster zum Durchschwingen, Aufstieg ueber das Felsband aufs begehbare Hochland mit Horst,
## Steilwand als Rand des Festlands (Westen, Sueden, Osten), Simse mit Kristalladern, das Hochplateau dahinter
## (Schneegipfel, Hochsee mit Baechen, Quellfall mit Becken), ringsum das Tiefland der Insel (Mammutwald als
## Haken-Bahn, Duenen, Fluesse mit Wasserfaellen, Seen), kein Fels in Lagern und Fusswegen, keine
## Kasten-Raeume/Ladetore, offene Sicht auf die Landmarken,
## Zonen-Graph + Anker, begehbare Uebergaenge, Zonenwechsel ohne Wartezeit (<= 200 ms, Aufbau je Zone im
## Budget), Hysterese, Bann (Rueckstoss + Freischaltung), Rettung aus dem Meer, Tiere auf dem Boden.
## Aufruf: godot --headless --path . --script res://tests/world_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

## Zonenwechsel: Ziel und Budget (ms) fuer den Aufbau einer Zone (headless, inkl. Tiere).
const SWITCH_MS := 200.0
const BUILD_MS := 25.0
## Zeitmessungen: bester von N Versuchen (headless schwanken sie stark, wenn andere Prozesse laufen).
const TIMING_TRIES := 3
## Zu Fuss: max. Steigung (Hoehe je m) zwischen zwei Proben, Probenabstand (m).
const MAX_SLOPE := 1.0
const PROBE_STEP := 4.0
## Steilwand: Abstand Fels -> First (Schwungraum, m), Tunnel-Freiraum (Anteil des Radius), Anteil der
## Tunnel-Proben mit Fels darueber (Tunnel statt Graben).
const OVERHANG_GAP := 40.0
const TUNNEL_FREE := 0.5
const TUNNEL_ROOFED := 0.3
## Aufstieg: Probenabstand (m) und Ende des Felsbands (x), Proben auf der aeusseren Haelfte des Bands,
## seitlicher Versatz um Wandbeulen (m);
## Hochland: Proben-Raster (Abstand m, Schritte je Richtung).
const ASCENT_STEP := 6.0
const LEDGE_TOP_X := -150.0
const PASS_SIDE := 6.0
const PLATEAU_GRID := Vector2(10.0, 2)
## Kartenrand: Startpunkt auf dem Festland (ueber dem Gelaende), Schrittweite (m) nach Westen/Sueden/Osten.
const EDGE_FROM := Vector3(300, 150, 500)
const EDGE_STEP := 10.0
## Rundgang (Zonen in Lauf-Reihenfolge).
const TOUR: Array[StringName] = [&"hq", &"causeway", &"forecourt", &"nave", &"north", &"meadows", &"lake",
		&"meadows", &"north", &"arc", &"forest", &"forecourt", &"causeway", &"river", &"descent", &"hq"]
## Hochland: Mindestflaeche (km^2, ueber der Felskante, ohne Gipfel) und Probenabstand (m).
const HIGHLAND_KM2 := 2.0
## Mammutwald: ein riesiger, dichter Wald zum Durchhangeln: mindestens so viele Baeume, so lang (m, Nord-Sued).
const GROVE_TREES := 300
const GROVE_LENGTH := 1200.0
## Zonen hoechstens; Tiefland: Blick zum Gipfel endet hoechstens so weit (m) vor dem Massiv-Rand.
const MAX_ZONES := 26
const MASSIF_SEEN := 150.0
## Waechter-Ring: groesste Luecke zwischen zwei Haenden (m).
const WARDEN_GAP := 275.0
const AREA_STEP := 25.0

var _fails := 0
var world: Node
var wm: WorldMapManager
var pen: Peninsula
var g: GuardianController


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	wm = world.get_node("WorldMap")
	pen = world.get_node("Peninsula")
	g = world.get_node("Guardian")
	g.get_node("SpiritEntity").process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(10)

	_test_landmarks()
	_test_mountain()
	_test_ascent()
	_test_map_edge()
	_test_shelves()
	_test_landscape()
	_test_wardens()
	_test_sky()
	_test_no_box_rooms()
	_test_graph()
	_test_on_foot_links()
	await _test_sight_lines()
	await _test_zone_switch()
	await _test_hysteresis()
	await _test_sky_base()
	await _test_bann()
	await _test_rescue()
	await _test_creatures_grounded()
	_test_placeholder_map()

	print("WORLD TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


# --- Landmarken ---------------------------------------------------------------
func _test_landmarks() -> void:
	print("Feste Landmarken")
	var cathedrals := world.find_children("*", "Cathedral", true, false)
	var mountains := world.find_children("*", "Mountain", true, false)
	_check(cathedrals.size() == 1 and mountains.size() == 1, "genau eine Kathedrale und ein Berg in der Welt")
	var c := cathedrals[0] as Cathedral
	_check(c.global_position == Peninsula.CATHEDRAL_SITE and c.get_parent() == pen,
			"Kathedrale fest bei %s, Teil der statischen Welt (nicht einer Zone)" % str(Peninsula.CATHEDRAL_SITE))
	_check(absf(pen.height_at(c.global_position.x, c.global_position.z) - c.global_position.y) < 0.5,
			"Kathedrale steht auf ebenem Bauplatz am Wandfuss (%.0f m)" % c.global_position.y)
	_check(c.global_basis.z.dot(Vector3.FORWARD) > 0.99 and c.global_position.z > wm.anchor_point(&"forecourt").z,
			"Portal nach Norden: vom Vorhof aus auf die Fassade, dahinter die Wand")
	_check(c.find_children("*", "StaticBody3D", true, false).size() >= 2, "Kathedrale hat Kollision (Pfeiler, Boegen, Helme)")
	var nave_len := Cathedral.HALF_LEN * 2.0
	_check(nave_len >= 150.0 and Cathedral.TOWER.y >= 100.0 and Cathedral.PILLAR.y >= 40.0,
			"monumental: Schiff %.0f m, Pfeiler %.0f m, Turm %.0f m (Guardian ~1,8 m)" % [nave_len, Cathedral.PILLAR.y, Cathedral.TOWER.y])


## Steilwand: verankert, Fels ueber dem Dach (Nische, mit Schwungraum), Zapfen in Hakenreichweite,
## Tunnel frei und ueberdacht, kein Fels an Spawns/Lagern.
func _test_mountain() -> void:
	print("Steilwand")
	var m := world.find_children("*", "Mountain", true, false)[0] as Mountain
	var rock := m.get_node("Rock") as MeshInstance3D
	_check(rock.get_aabb().position.y < Peninsula.SEA_LEVEL, "Fuss steckt im Boden/Meer (y %.0f)" % rock.get_aabb().position.y)
	var site := Peninsula.CATHEDRAL_SITE
	var cathedral := world.find_children("*", "Cathedral", true, false)[0] as Cathedral
	var roof := cathedral.to_global(Vector3(0, Cathedral.RIDGE + 1.0, Cathedral.transept_z()))
	var hit := _ray(roof, Vector3(roof.x, Peninsula.CEILING, roof.z))
	_check(not hit.is_empty() and _owner_of(hit.collider) is Mountain and hit.position.y > roof.y + OVERHANG_GAP,
			"Vierung in der Felsnische (Fels %.0f m ueber dem First)" % (hit.get("position", roof).y - roof.y))
	var reach := g.grapple_range
	for b: Array in Mountain.CLAWS:
		var tip: Vector4 = b[0][-1]
		_check(tip.y - (site.y + Cathedral.RIDGE) < reach and absf(tip.x - site.x) < Cathedral.TRANSEPT_X,
				"Zapfen am Dach in Hakenreichweite (Spitze %+.0f m zum First)" % (tip.y - site.y - Cathedral.RIDGE))
	for t: Array in Mountain.TUNNELS:
		_check_tunnel(t)
	for s in wm.map.sectors:
		var spawn := wm.spawn_point(s.id)
		_check(not Mountain.solid(spawn) and not Mountain.solid(spawn + Vector3.UP * 4.0), "%s: Spawn nicht im Fels" % s.id)


## Aufstieg zu Fuss: das Felsband fuehrt ohne Steilstufe und mit Kopffreiheit vom Felsband-Lager an der
## Wand hinauf aufs Hochland (Windhorst); das Hochland ist eben, der Horst liegt darauf bei den Fliegern.
func _test_ascent() -> void:
	print("Aufstieg und Hochland")
	var path: Array[Vector3] = []
	var x := Mountain.LEDGE_FOOT.x
	var last := wm.ground_point(Vector3(x, 0, _ledge_z(x) - Mountain.LEDGE_OUT))  # Gelaende vor dem Bandfuss
	while x <= LEDGE_TOP_X:
		var p := wm.ground_point(Vector3(x, 0, _ledge_z(x)))
		if p.y > pen.height_at(p.x, p.z) + 1.0:
			if path.is_empty():
				path.append(last)  # Einstieg vom Gelaende, wo das Band herausragt
			path.append(p)
		last = p
		x += ASCENT_STEP
	var a := wm.anchor_point(&"north")
	var top := path[-1]
	_walk(path, Vector3(top.x, 0, a.z))  # erst vom Wandrand weg (Rinnen kerben die Kante), dann zum Horst
	_walk(path, a)
	var worst := 0.0
	var blocked := 0
	for i in range(1, path.size()):
		var d := path[i] - path[i - 1]
		worst = maxf(worst, absf(d.y) / Vector2(d.x, d.z).length())
		blocked += int(not _passable(path[i]))
	_check(wm.zone_at(path[0]) == &"arc" and absf(path[0].y - pen.height_at(path[0].x, path[0].z)) < 0.5
			and worst <= MAX_SLOPE and blocked == 0,
			"Felsband begehbar vom Lager an der Wand hinauf (%d Proben, Steigung max %.2f, %d ohne Kopffreiheit)" % [path.size(), worst, blocked])
	_check(wm.zone_at(top) == &"north" and absf(top.y - Mountain.TOP_Y) <= Mountain.TOP_WAVE.x + 1.0,
			"Felsband endet auf dem Hochland (Windhorst, %.0f m)" % top.y)
	var lo := INF
	var hi := -INF
	for gx in range(-PLATEAU_GRID.y, PLATEAU_GRID.y + 1):
		for gz in range(-PLATEAU_GRID.y, PLATEAU_GRID.y + 1):
			var y := wm.ground_point(a + Vector3(gx, 0, gz) * PLATEAU_GRID.x).y
			lo = minf(lo, y)
			hi = maxf(hi, y)
	_check(hi - lo <= Mountain.TOP_WAVE.x * 2.0 + 1.0 and absf(a.y - Mountain.TOP_Y) <= Mountain.TOP_WAVE.x + 1.0,
			"Hochland eben um den Anker (Hoehen %.0f..%.0f m)" % [lo, hi])
	var nest := Vector3(Mountain.NEST.x, a.y, Mountain.NEST.y)
	var flyers := wm.spawn_point(&"north") + Ecosystem.AIR_OFFSET
	_check(Ecosystem.has_airspace(wm.map.sector(&"north")) and Vector2(flyers.x - nest.x, flyers.z - nest.z).length() < Mountain.NEST_RADIUS * 2.0,
			"Flieger nisten am Horst auf dem Hochland")


## Kartenrand: nach Westen, Sueden und Osten trifft man innerhalb der Karte auf die Steilwand (Fels statt
## glatter Gelaende-Rampen).
func _test_map_edge() -> void:
	for dir: Vector3 in [Vector3.LEFT, Vector3.BACK, Vector3.RIGHT]:
		var p := EDGE_FROM
		while not Mountain.solid(p) and pen.contains(p):
			p += dir * EDGE_STEP
		_check(Mountain.solid(p), "Kartenrand Richtung %s: Steilwand bei (%.0f, %.0f)" % [str(dir), p.x, p.z])


## Simse: oben eben und frei, je Seitenwand eine Kette in Grapple-Reichweite vom Boden bis aufs Hochland;
## sie gehoeren zu Felsband (West) und Ostwand (Ost), dort tragen sie Kristalladern.
func _test_shelves() -> void:
	var worst := 0.0
	var flat := 0
	var last := {}
	for s in Mountain.SHELVES:
		var top := Vector3(s.x, s.y, s.z)
		flat += int(Mountain.solid(top + Vector3.DOWN) and not Mountain.solid(top + Vector3.UP * 2.0))
		var from: Vector3 = last.get(signf(s.x), Vector3(s.x, pen.height_at(s.x, s.z), s.z))
		worst = maxf(worst, from.distance_to(top))
		last[signf(s.x)] = top
	for top: Vector3 in last.values():
		worst = maxf(worst, Mountain.TOP_Y - top.y)  # letzter Sims -> Hochland-Kante
	_check(flat == Mountain.SHELVES.size() and worst <= g.grapple_range,
			"Simse an beiden Seitenwaenden: oben frei, Haken-Kette bis aufs Hochland (max %.0f m <= %.0f m)" % [worst, g.grapple_range])
	_check(wm.shelf_tops(&"arc").size() + wm.shelf_tops(&"eastwall").size() == Mountain.SHELVES.size()
			and not wm.shelf_tops(&"eastwall").is_empty(), "Simse gehoeren zu Felsband und Ostwand")


## Kristalladern: auf jeder Sims-Oberkante der Zone eine Erntestelle.
func _veins_ok(id: StringName) -> bool:
	var tops := wm.shelf_tops(id)
	var found := wm.sector_node(id).get_children().filter(func(n: Node) -> bool:
		return n is HarvestNode and tops.has((n as HarvestNode).global_position))
	return not tops.is_empty() and found.size() == tops.size()


## Kopffreiheit an der Probe oder seitlich versetzt auf dem Band (Beulen der Wand ragen stellenweise
## ueber das Band; man geht drum herum).
func _passable(p: Vector3) -> bool:
	for dz: float in [0.0, -PASS_SIDE, PASS_SIDE]:
		var q := p + Vector3(0, 0, dz)
		if not Mountain.solid(q + Vector3.UP * 2.0) and (dz == 0.0 or Mountain.solid(q + Vector3.DOWN)):
			return true
	return false


## Haengt Bodenpunkte in ASCENT_STEP-Abstaenden vom letzten Punkt bis zum Ziel an.
func _walk(path: Array[Vector3], to: Vector3) -> void:
	var from := path[-1]
	var steps := int(Vector2(to.x - from.x, to.z - from.z).length() / ASCENT_STEP)
	for i in range(1, steps + 1):
		path.append(wm.ground_point(from.lerp(to, float(i) / steps)))


## z auf der aeusseren Haelfte des Felsbands an x (Abstand zur Wandlinie = halbe Bandbreite davor).
func _ledge_z(x: float) -> float:
	var z := 600.0
	for i in 4:
		z -= Mountain._face_distance(x, z) + Mountain.LEDGE_OUT * 0.5
	return z


## Tunnel: Mittellinie mit Freiraum (Kugel ohne Fels), ein Teil der Proben mit Fels darueber.
func _check_tunnel(t: Array) -> void:
	var free := true
	var roofed := 0
	var n := 0
	for i in t.size() - 1:
		for s in 8:
			var c: Vector4 = (t[i] as Vector4).lerp(t[i + 1], s / 8.0)
			var p := Vector3(c.x, c.y, c.z)
			n += 1
			free = free and not Mountain.solid(p) and _sphere_free(p, c.w * TUNNEL_FREE)
			var up := _ray(p, p + Vector3.UP * 120.0)
			if not up.is_empty() and _owner_of(up.collider) is Mountain:
				roofed += 1
	_check(free and roofed >= n * TUNNEL_ROOFED, "Tunnel ab %s frei (Durchmesser >= %.0f m), %d/%d Proben ueberdacht" % [
			str(Vector3(t[0].x, t[0].y, t[0].z)), t[0].w * TUNNEL_FREE * 2.0, roofed, n])


func _sphere_free(p: Vector3, radius: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := SphereShape3D.new()
	shape.radius = radius
	q.shape = shape
	q.transform = Transform3D(Basis(), p)
	return g.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Hochland: weite Flaeche ueber der Felskante, Schneegipfel, Baeche + See, Quellfall frei in seiner Klamm
## mit Becken darunter; Tiefland: Mammutwald als Haken-Bahn, Duenen, Fluesse mit Faellen, Seen.
func _test_landscape() -> void:
	print("Hochland")
	var cells := 0
	var z := Peninsula.RAMP.y
	while z < Peninsula.MAP.end.y:
		var x := Peninsula.MAP.position.x
		while x < Peninsula.MAP.end.x:
			var h := pen.height_at(x, z)
			cells += int(h > Mountain.TOP_Y - 20.0 and h < Mountain.TOP_Y + 80.0)
			x += AREA_STEP
		z += AREA_STEP
	var km2 := cells * AREA_STEP * AREA_STEP / 1e6
	_check(km2 >= HIGHLAND_KM2, "Hochland: %.1f km^2 begehbare Hochebene hinter der Steilwand" % km2)
	var trees := MammothGrove.spots()
	var far := 0.0
	var tall := 0
	for t in trees:
		var nearest := INF
		for o in trees:
			if o != t:
				nearest = minf(nearest, Vector2(o.x - t.x, o.z - t.z).length())
		far = maxf(far, nearest)
		var top := _ray(t + Vector3.UP * 300.0, t)
		tall += int(not top.is_empty() and top.position.y - t.y > MammothGrove.TREE_H.x * 0.85)
	_check(trees.size() >= 30 and tall == trees.size()
			and trees.all(func(t: Vector3) -> bool: return Highland.outside_plateau(t.x, t.z) > 0.0),
			"Mammutwald im Tiefland: %d Riesenbaeume, alle ueber %.0f m hoch" % [trees.size(), MammothGrove.TREE_H.x * 0.85])
	_check(far <= g.grapple_range and trees.all(func(t: Vector3) -> bool: return t.y + MammothGrove.TREE_H.y < Peninsula.CEILING),
			"Mammutwald: naechster Nachbar hoechstens %.0f m entfernt, Kronen unter der Decke (Haken-Bahn)" % far)
	var zs := trees.map(func(t: Vector3) -> float: return t.z)
	_check(trees.size() >= GROVE_TREES and zs.max() - zs.min() >= GROVE_LENGTH,
			"Mammutwald ist riesig: %d Baeume ueber %.0f m (mind. %d ueber %.0f m)" % [trees.size(), zs.max() - zs.min(), GROVE_TREES, GROVE_LENGTH])
	var dunes := wm.anchor_point(&"dunes")
	var lo := INF
	var hi := -INF
	for i in 30:
		var h := pen.height_at(dunes.x + i * 4.0 - 60.0, dunes.z)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	_check(Island.desert_mask(dunes.x, dunes.z) > 0.9 and hi - lo > 5.0 and Highland.outside_plateau(dunes.x, dunes.z) > 0.0,
			"Glutduenen im Tiefland: Wueste mit Duenen (%.1f m Hub)" % (hi - lo))
	var peak := Highland.SPIRE
	_check(pen.height_at(peak.x, peak.z) > Highland.BASE + 500.0 and wm.zone_at(peak) == &"peak",
			"Schneegipfel ragt %.0f m hoch ueber das Plateau (%.0f m)" % [pen.height_at(peak.x, peak.z), Highland.BASE])
	_check(Highland.SNOW_LINE > Highland.BASE + 150.0 and Highland.SNOW_LINE < Peninsula.CEILING,
			"Schnee nur oben am Gipfel (ab %.0f m, erreichbar unter der Decke)" % Highland.SNOW_LINE)
	var lake := Highland.LAKE
	_check(pen.height_at(lake.x, lake.y) < lake.w - 2.0 and pen.get_node("Highland/Lake").position.y == lake.w
			and pen.has_node("Highland/Stream0") and pen.has_node("Highland/Stream1"),
			"Hochsee mit Schmelzbach und Quellfluss")
	var island := pen.get_node("Island")
	var falls := range(Island.UPPER.size()).all(func(i: int) -> bool: return island.has_node("River%dFall" % i))
	var lakes := range(Island.BASINS.size()).all(func(i: int) -> bool:
			var b: Vector4 = Island.BASINS[i]
			return island.has_node("Lake%d" % i) and pen.height_at(b.x, b.y) < b.w - 2.0)
	_check(falls and lakes, "Tiefland: %d Fluesse mit Wasserfall vom Massiv, %d Seen in Kesseln"
			% [Island.UPPER.size(), Island.BASINS.size()])
	var mouth: Vector3 = Highland.STREAMS[1][-1]
	_check(mouth.is_equal_approx(Mountain.FALLS[0][0]), "Quellfluss muendet in die Klamm des Quellfalls")
	for i in Mountain.FALLS.size():
		var path: PackedVector3Array = Mountain.FALLS[i]
		var free := true
		for k in 10:
			free = free and not Mountain.solid(path[1].lerp(path[2], (k + 0.5) / 10.0))
		var pool: Vector4 = Peninsula.POOLS[i]
		_check(free and pen.height_at(pool.x, pool.y) < pool.w and pen.has_node("Fall%d" % i),
				"Wasserfall %d: frei in der Klamm, Becken darunter" % i)


## Waechter-Ring: 29 Waechter auf dem Kreis, alle im tiefen Wasser, Haende 112 m ueber dem Meer und
## greifbar; zwischen zwei Haenden hoechstens WARDEN_GAP m (ausser am Tor bei der Landzunge).
func _test_wardens() -> void:
	print("Waechter-Ring")
	var xfs := WardenRing.transforms()
	var wet := xfs.all(func(xf: Transform3D) -> bool: return pen.height_at(xf.origin.x, xf.origin.z) < -20.0)
	var round := xfs.all(func(xf: Transform3D) -> bool:
			return absf(Vector2(xf.origin.x, xf.origin.z).distance_to(WardenRing.CENTER) - WardenRing.RADIUS) < 0.01)
	_check(xfs.size() == 29 and wet and round, "29 Waechter auf dem Kreis (r = %.0f m), alle im tiefen Wasser" % WardenRing.RADIUS)
	var widest := 0.0
	var gate := 0.0
	for i in xfs.size():
		var gap := WardenRing.hands(xfs[i])[1].distance_to(WardenRing.hands(xfs[(i + 1) % xfs.size()])[0])
		if i == xfs.size() - 1:
			gate = gap
		else:
			widest = maxf(widest, gap)
	_check(widest <= WARDEN_GAP and gate > widest, "Haende hoechstens %.0f m auseinander, Tor an der Landzunge %.0f m" % [widest, gate])
	var hand := WardenRing.hands(xfs[3])[0]
	var hit := _ray(hand + Vector3.UP * 40.0, hand)
	_check(absf(hand.y - 112.0) < 0.5 and not hit.is_empty() and (hit.collider as Node).name == "WardenBody",
			"Hand 112 m ueber dem Wasser, greifbar")


## Schwebende Felsen: in jeder Gruppe in Haken-Reichweite, zwischen den Gruppen eine Luecke um den Gipfel,
## frei ueber dem Gelaende, Narben in der Flanke; der Schweif endet in Reichweite des Inselrands; die
## Himmelsinsel traegt und hat ihren Wasserfall.
func _test_sky() -> void:
	print("Schwebende Felsen und Himmelsinsel")
	var rocks := SkyIsland.rocks()
	var step := 0.0
	var gaps := 0
	var clear := INF
	for i in rocks.size():
		var r := rocks[i]
		clear = minf(clear, r.y - r.w - pen.height_at(r.x, r.z))
		if i == 0:
			continue
		var d := Vector3(r.x, r.y, r.z).distance_to(Vector3(rocks[i - 1].x, rocks[i - 1].y, rocks[i - 1].z))
		if SkyIsland.group_starts.has(i):
			gaps += 1
		else:
			step = maxf(step, d)
	_check(step <= g.grapple_range - 5.0 and gaps >= 5 and clear > 10.0,
			"%d Felsen, %d Gruppen-Luecken, Schritt hoechstens %.0f m, %.0f m frei ueber dem Gelaende" % [rocks.size(), gaps, step, clear])
	var scar: Vector4 = SkyIsland.scars()[0]
	_check(SkyIsland.scar_depth(scar.x, scar.y) > 10.0
			and absf(pen.height_at(scar.x, scar.y) - Peninsula.height_field(scar.x, scar.y)) < 1.0, "Narben in der Gipfelflanke")
	var last := rocks[-1]
	var top := SkyIsland.ISLAND
	var rim := Vector2(last.x - top.x, last.z - top.z)
	var to_rim := rim.length() - SkyIsland._rim_r(rad_to_deg(atan2(rim.x, rim.y)))
	_check(last.y > top.y and to_rim < g.grapple_range, "Schweif endet %.0f m neben dem Inselrand, ueber der Oberseite" % to_rim)
	var land := _ray(top + Vector3.UP * 30.0, top + Vector3.DOWN * 30.0)
	var island := pen.get_node("SkyIsland")
	_check(not land.is_empty() and absf(land.position.y - top.y) < 3.0 and top.y < Peninsula.CEILING - 100.0,
			"Himmelsinsel traegt (Oberseite %.0f m, unter der Decke)" % top.y)
	var fall := island.get_node("Fall") as MeshInstance3D
	_check((fall.material_override as ShaderMaterial).get_shader_parameter("fade_end") > 0.0 and island.has_node("Mist"),
			"Wasserfall loest sich im Wind auf")


## Himmelsinsel als zweite Basis: eigene Zone nur auf ihrer Hoehe (darunter die Frostzinne), Lager-Prefab,
## nur per Haken von der Frostzinne aus, Streupunkte und Spawn auf der Platte (nicht ueber den Rand).
func _test_sky_base() -> void:
	print("Himmelsbasis")
	var sky := wm.map.sector(&"sky")
	var top := wm.anchor_point(&"sky")
	_check(wm.zone_at(top + Vector3.UP) == &"sky" and wm.zone_at(Vector3(top.x, top.y - 200.0, top.z)) != &"sky"
			and wm.zone_at(wm.anchor_point(&"peak")) == &"peak", "Zone nur auf der Insel, darunter die Frostzinne")
	var link := wm.map.links.filter(func(l: SectorLink) -> bool: return l.connects(&"peak", &"sky"))
	_check(sky.camp != WorldSectorData.CampKind.NONE and sky.region == WorldSectorData.Region.HEADQUARTERS
			and link.size() == 1 and not link[0].on_foot(), "Basis (Lager, ohne Tiere) – nur per Haken von der Frostzinne")
	var spots := wm.spots(&"sky", 30, 7)
	var on_top := spots.filter(func(p: Vector3) -> bool:
		var hit := _ray(p + Vector3.UP, p + Vector3.DOWN * 3.0)
		return not hit.is_empty() and (hit.collider as Node).get_parent() is SkyIsland)
	_check(spots.size() >= 20 and on_top.size() == spots.size(), "%d Streupunkte, alle auf der Platte" % spots.size())
	var island := pen.get_node("SkyIsland")
	var circle := _ray(top + Vector3(SkyIsland.CIRCLE_R, SkyIsland.PILLAR.y + 10.0, 0), top + Vector3(SkyIsland.CIRCLE_R, -1.0, 0))
	var spring := top + SkyIsland.SPRING
	_check(not circle.is_empty() and (circle.collider as Node).name == "Base" and island.has_node("Spring")
			and island.has_node("Channel") and island.get_children().filter(func(n: Node) -> bool:
				return n.scene_file_path == SkyIsland.BRAZIER.resource_path).size() == SkyIsland.BRAZIERS and spots.all(func(p: Vector3) -> bool:
				return Vector2(p.x - spring.x, p.z - spring.z).length() > SkyIsland.SPRING_HALF),
			"Steinkreis, Feuerschalen und Quellbecken (keine Baeume im Becken)")
	_place(wm.spawn_point(&"sky"))
	await _frames(10)
	var camp := wm.sector_node(&"sky").get_node_or_null("Camp") if wm.sector_node(&"sky") else null
	_check(wm.current_sector(g) == &"sky" and camp != null and g.is_on_floor(),
			"Spawn auf der Insel steht (Zone %s, Lager geladen)" % wm.current_sector(g))
	_place(Vector3(top.x + 120.0, top.y - 60.0, top.z))
	await _frames(2)
	_check(wm.current_sector(g) != &"sky", "unter dem Rand sofort wieder Boden-Zone (%s)" % wm.current_sector(g))


## Keine Kasten-Raeume: das alte System ist weg, Zonen haben keinen eigenen Boden, ueber den
## Lagerplaetzen ist offener Himmel.
func _test_no_box_rooms() -> void:
	print("Keine Kasten-Raeume")
	for path in ["res://scripts/world/whitebox_sector.gd", "res://scripts/world/seamless_loading_gate.gd",
			"res://scenes/organic_transition_tunnel.tscn", "res://scenes/areas/world"]:
		_check(not ResourceLoader.exists(path) and not DirAccess.dir_exists_absolute(path), "entfernt: %s" % path)
	for id in wm.map.sectors.map(func(s: WorldSectorData) -> StringName: return s.id):
		var a := wm.anchor_point(id) + Vector3(0, 30, 0)
		var sky := _ray(a, Vector3(a.x, minf(a.y + 300.0, Peninsula.CEILING - 1.0), a.z))  # Decke ist Kollision
		if id == &"nave":
			continue  # im Kirchenschiff: Gewoelbe und Dach (offene Joche siehe Sichtlinien)
		_check(sky.is_empty(), "%s: offener Himmel ueber dem Anker" % id)


# --- Zonen-Graph --------------------------------------------------------------
func _test_graph() -> void:
	print("Zonen-Graph")
	var ids := wm.map.sectors.map(func(s: WorldSectorData) -> StringName: return s.id)
	_check(ids.size() >= 8 and ids.size() <= MAX_ZONES, "%d benannte Zonen (nicht mehr als sinnvoll)" % ids.size())
	for id: StringName in ids:
		_check(wm.zone_at(wm.anchor_point(id)) == id, "%s: Anker liegt in der eigenen Zone" % id)
		_check(not wm.map.find_path(&"hq", id).is_empty(), "%s vom HQ erreichbar" % id)
	for s in wm.map.sectors:
		if s.camp != WorldSectorData.CampKind.NONE:
			var a := wm.anchor_point(s.id)
			var flat := absf(wm.zone_ground(s.id, a + Vector3(8, 0, 0)).y - a.y) + absf(wm.zone_ground(s.id, a + Vector3(0, 0, 8)).y - a.y)
			_check(flat < 0.5 and a.y > Peninsula.SEA_LEVEL, "%s: Lager auf ebenem, trockenem Bauplatz" % s.id)
	_check(wm.zone_at(Vector3(-3600, 150, 0)) == &"", "ausserhalb der Landzunge (Prolog) keine Zone")


## Zu Fuss: Gelaende zwischen den Ankern ohne Steilwand und ohne tiefes Wasser.
func _test_on_foot_links() -> void:
	print("Natuerliche Uebergaenge")
	for l in wm.map.links:
		var a := wm.anchor_point(l.from_sector)
		var b := wm.anchor_point(l.to_sector)
		var worst := 0.0
		var low := INF
		var rock := 0
		var steps := int(a.distance_to(b) / PROBE_STEP)
		var prev := a
		for i in range(1, steps + 1):
			var p := wm.ground_point(a.lerp(b, float(i) / steps))
			worst = maxf(worst, absf(p.y - prev.y) / Vector2(p.x - prev.x, p.z - prev.z).length())
			rock += int(Mountain.solid(p + Vector3.UP * 2.0))
			low = minf(low, p.y)
			prev = p
		var name := "%s - %s (%s)" % [l.from_sector, l.to_sector, SectorLink.Kind.keys()[l.kind]]
		if l.on_foot():
			_check(worst <= MAX_SLOPE and low > Peninsula.SEA_LEVEL - WorldMapManager.DROWN_DEPTH + 1.0 and rock == 0,
					"%s zu Fuss begehbar (Steigung %.2f, tiefster Punkt %.1f m, kein Fels im Weg)" % [name, worst, low])
		else:
			_check(worst > MAX_SLOPE or l.kind == SectorLink.Kind.ROCK_RIB, "%s braucht Haken/Sprung (Steigung %.2f)" % [name, worst])


## Von jedem Zonen-Spawn aus ist der Berg zu sehen – oder die Kathedrale davor (gleiche Landmarken,
## gleiche Richtung ueberall; nur Gelaende/Baeume duerfen nicht dazwischen). Auf dem Hochland ist es der
## Schneegipfel.
func _test_sight_lines() -> void:
	print("Sichtlinien")
	var summit := Mountain.SUMMIT
	var peak := Vector3(Highland.SPIRE.x, pen.height_at(Highland.SPIRE.x, Highland.SPIRE.z), Highland.SPIRE.z)
	for s in wm.map.sectors:
		if s.id == &"nave" or s.id == &"coast":
			continue  # im Gewoelbe bzw. am Strand unter der Steilkueste (das Plateau verdeckt die Wand)
		var eye := wm.spawn_point(s.id) + Vector3.UP * 1.5
		if s.anchor.y > Peninsula.RAMP.y:
			# Plateau: der Schneegipfel; Tiefland: das Massiv (der Blick zum Gipfel endet erst an dessen Rand).
			var spire := _ray(eye, peak + Vector3.UP * 2.0, _bodies())
			var massif: bool = spire.is_empty() or spire.position.distance_to(peak) < 150.0 \
					or Highland.outside_plateau(spire.position.x, spire.position.z) < MASSIF_SEEN
			_check(massif, "%s: Massiv bzw. Schneegipfel sichtbar" % s.id)
			continue
		var hit := _ray(eye, summit, _bodies())
		var seen := hit.is_empty() or _owner_of(hit.collider) != null
		_check(seen, "%s: Berg bzw. Kathedrale davor sichtbar (Richtung %s)" % [s.id,
				str(Vector2(summit.x - eye.x, summit.z - eye.z).normalized().snapped(Vector2.ONE * 0.01))])
	await _frames(1)


# --- Zonen-Streaming ----------------------------------------------------------
## Rundgang: beim Betreten ist die Zone schon aktiv (Nachbar), Nachbarn stehen spaetestens nach
## SWITCH_MS, keine Zone baut sich laenger als BUILD_MS auf; Kathedrale bleibt unveraendert.
func _test_zone_switch() -> void:
	print("Zonenwechsel")
	var cathedral := pen.get_node("Cathedral") as Node3D
	var xf := cathedral.global_transform
	_place(wm.spawn_point(TOUR[0]))
	await _until_ready(60)
	var worst_ms := 0.0
	var worst_build := 0.0
	var forest_ok := false
	var veins_ok := false
	for i in range(1, TOUR.size()):
		var id := TOUR[i]
		var pre := wm.sector_node(id) != null
		if id == &"arc" and pre:
			veins_ok = _veins_ok(id)
		if id == &"forest" and pre:
			var forest := wm.sector_node(id)
			forest_ok = forest.get_node_or_null("Props") is StaticBody3D and forest.get_node_or_null("Trunk") is MultiMeshInstance3D
		var m: Vector2 = await _switch(id)
		# Zu langsamer Wechsel: zurueck und erneut messen (bester Versuch zaehlt).
		for k in TIMING_TRIES - 1:
			if m.x <= SWITCH_MS and m.y <= _frame_budget():
				break
			await _switch(TOUR[i - 1])
			m = m.min(await _switch(id))
		worst_ms = maxf(worst_ms, m.x)
		worst_build = maxf(worst_build, m.y)
		_check(pre and wm.current_sector(g) == id and _all_active(),
				"%s: beim Betreten schon aktiv, Nachbarn nach %.0f ms" % [id, m.x])
	_check(worst_ms <= SWITCH_MS, "laengster Wechsel %.0f ms <= %.0f ms" % [worst_ms, SWITCH_MS])
	_check(worst_build <= _frame_budget(),
			"laengster Frame beim Aufbau %.1f ms (Budget %d Zone/Frame)" % [worst_build, WorldMapManager.BUILDS_PER_FRAME])
	_check(cathedral.global_transform == xf and pen.get_node("Cathedral") == cathedral,
			"Kathedrale nach dem Rundgang unveraendert (0 verschobene Kathedralen)")
	var far := wm.loaded_sectors().filter(func(id: StringName) -> bool: return not wm.wanted_zones().has(id))
	_check(far.is_empty() and wm.loaded_sectors().size() <= 6, "nur Zone + Nachbarn aktiv (%s)" % str(wm.loaded_sectors()))
	_check(forest_ok, "Wald: Baeume als MultiMesh + ein Kollisionskoerper")
	_check(veins_ok, "Felsband: Kristalladern auf den Simsen der Westwand")
	for id: StringName in wm.loaded_sectors():
		var ms := INF
		for k in TIMING_TRIES:
			var t := Time.get_ticks_usec()
			wm._deactivate(id)
			wm._activate(id)
			ms = minf(ms, (Time.get_ticks_usec() - t) / 1000.0)
		_check(ms <= BUILD_MS, "%s: Aufbau %.1f ms <= %.0f ms (bester von %d)" % [id, ms, BUILD_MS, TIMING_TRIES])


## Guardian an den Spawn von id setzen, bis Zone + Nachbarn stehen: (Dauer ms, laengster Frame ms).
func _switch(id: StringName) -> Vector2:
	_place(wm.spawn_point(id))
	var t0 := Time.get_ticks_usec()
	var frame_max := 0.0
	for f in 60:
		var u := Time.get_ticks_usec()
		await physics_frame
		frame_max = maxf(frame_max, (Time.get_ticks_usec() - u) / 1000.0)
		if _all_active():
			break
	return Vector2((Time.get_ticks_usec() - t0) / 1000.0, frame_max)


## Laengster erlaubter Frame beim Aufbau: Zonen je Frame x Budget + ein 60-Hz-Frame.
func _frame_budget() -> float:
	return BUILD_MS * WorldMapManager.BUILDS_PER_FRAME + 16.0


func _test_hysteresis() -> void:
	print("Hysterese an der Grenze")
	var a := wm.map.sector(&"forecourt").anchor
	var b := wm.map.sector(&"nave").anchor
	var mid := (a + b) * 0.5
	_place(wm.ground_point(Vector3(a.x, 0, a.y)) + Vector3.UP)
	await _frames(3)
	var over := mid + (b - a).normalized() * (WorldMapManager.HYSTERESIS * 0.25)
	_place(wm.ground_point(Vector3(over.x, 0, over.y)) + Vector3.UP * 1.2)
	await _frames(3)
	_check(wm.zone_at(g.global_position) == &"nave" and wm.current_sector(g) == &"forecourt",
			"knapp ueber der Grenze bleibt die alte Zone")
	var deep := mid + (b - a).normalized() * WorldMapManager.HYSTERESIS
	_place(wm.ground_point(Vector3(deep.x, 0, deep.y)) + Vector3.UP * 1.2)
	await _frames(3)
	_check(wm.current_sector(g) == &"nave", "weiter drinnen wechselt sie")


# --- Bann, Rettung, Tiere -------------------------------------------------------
func _test_bann() -> void:
	print("Bann")
	_check(wm.is_locked(&"estuary") and wm.is_locked(&"coast"), "Muendung + Wrackbucht starten unter Bann")
	_check(world.find_child("Bann_estuary", true, false) is FogVolume, "Bann-Nebel ueber der Muendung")
	var inside := wm.anchor_point(&"estuary") + Vector3(-20, 1.5, 0)
	_place(inside)
	await _frames(2)
	var away := Vector2(g.velocity.x, g.velocity.z).dot(Vector2(-1, 0))
	_check(away > 10.0, "Bann stoesst zurueck (%.0f m/s nach aussen)" % away)
	g.spirit_roster.recover_essence(SpiritData.Element.WATER)
	await _frames(2)
	_check(not wm.is_locked(&"estuary") and world.find_child("Bann_estuary", true, false) == null,
			"eine Essenz loest den Bann (Nebel weg)")


func _test_rescue() -> void:
	print("Rettung")
	_place(wm.spawn_point(&"forecourt"))
	await _frames(20)
	var safe := g.global_position
	_place(Vector3(-400, -10, -100))  # Meer westlich der Klippe
	await _frames(2)
	_check(g.global_position.distance_to(safe) < 3.0, "aus dem tiefen Wasser zurueck an die letzte sichere Stelle")
	_check(wm.death_point(g) != Vector3.INF and wm.zone_at(wm.death_point(g)) == wm.current_sector(g),
			"Wiedereinstieg am Spawn der aktuellen Zone")


func _test_creatures_grounded() -> void:
	print("Tiere auf dem Boden")
	_place(wm.spawn_point(&"causeway"))
	await _until_ready(60)
	await _frames(30)
	var walkers := get_nodes_in_group("creature").filter(func(c: Creature) -> bool:
			return c.data.kind != CreatureData.Kind.FLYER)
	_check(walkers.size() >= 3, "Tiere in den aktiven Zonen (%d am Boden)" % walkers.size())
	var bad := walkers.filter(func(c: Node3D) -> bool:
			return absf(c.global_position.y - wm.ground_point(c.global_position).y) > 3.0)
	_check(bad.is_empty(), "alle stehen auf dem Gelaende (%d daneben)" % bad.size())
	var c: Node3D = walkers[0]
	c.global_position.y = wm.ground_point(c.global_position).y - 20.0
	await _frames(2)
	_check(c.global_position.y >= wm.ground_point(c.global_position).y - 1.0, "unter das Gelaende geraten -> zurueck auf den Boden")


func _test_placeholder_map() -> void:
	var hc: WorldMapData = load("res://data/world/hardcore_contrast_map.tres")
	_check(hc != null and not hc.enabled and wm.hardcore_map == hc, "Hardcore-Kontrast-Map bleibt deaktivierter Platzhalter")


# --- Helfer ---------------------------------------------------------------
func _all_active() -> bool:
	return wm.wanted_zones().all(func(id: StringName) -> bool: return wm.sector_node(id) != null)


func _until_ready(max_frames: int) -> void:
	for i in max_frames:
		await physics_frame
		if _all_active():
			return


## Zonen-Inhalt (Tiere, Lager, Props) und Guardian: stehen zufaellig im Strahl, sind aber keine Landmarke.
## Zonen-Inhalt (Baeume, Lager) und Mammutwald verdecken die Sicht nicht – nur Gelaende und Fels zaehlen.
func _bodies() -> Array[RID]:
	var out: Array[RID] = [g.get_rid()]
	for path in ["MammothGrove/GroveBody", "WardenRing/WardenBody", "SkyIsland/SkyBody", "SkyIsland/Base"]:
		out.append((pen.get_node(path) as StaticBody3D).get_rid())
	for b in world.get_node("Areas").find_children("*", "CollisionObject3D", true, false):
		out.append((b as CollisionObject3D).get_rid())
	return out


func _ray(from: Vector3, to: Vector3, exclude: Array[RID] = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1, exclude)
	return g.get_world_3d().direct_space_state.intersect_ray(q)


func _owner_of(n: Node) -> Node:
	while n != null and not (n is Cathedral or n is Mountain):
		n = n.get_parent()
	return n


func _place(pos: Vector3) -> void:
	g.global_position = pos
	g.velocity = Vector3.ZERO
	g.reset_physics_interpolation()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [FAIL] ") + label)
	if not ok:
		_fails += 1
