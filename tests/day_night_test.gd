extends SceneTree
## Headless-Test fuer Tag-/Nacht-Zyklus + Wetter: Uhr laeuft mit der Echtzeit, Phasen
## Morgengrauen/Tag/Abend/Nacht, Tageswechsel wuerfelt reproduzierbar das Wetter, Sonne/Nebel
## folgen Phase und Wetter, Monster-Faktoren, HUD-Uhr (Sonne/Mond-Bahn) und Prolog.
## Aufruf: godot --headless --path . --script res://tests/day_night_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const PH := DayNightCycle.Phase
const W := DayNightCycle.Weather

var _fails := 0
var world: Node
var cycle: DayNightCycle
var sun: DirectionalLight3D
var env: Environment


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	cycle = world.get_node("DayNightCycle")
	sun = world.get_node("Sun")
	env = (world.get_node("WorldEnvironment") as WorldEnvironment).environment
	await _frames(4)

	await _test_clock_runs()
	_test_phases()
	_test_weather()
	_test_visuals()
	_test_monsters()
	_test_hud()

	print("DAY NIGHT TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


func _test_clock_runs() -> void:
	print("Uhr")
	_check(is_equal_approx(cycle.hour(), cycle.start_hour) or cycle.hour() > cycle.start_hour, "Start 07:00")
	var d0 := cycle.days
	var ticks := [0.0]
	var on_tick := func(d: float) -> void: ticks[0] += d
	cycle.ticked.connect(on_tick)
	for i in 30:
		await process_frame
	cycle.ticked.disconnect(on_tick)
	_check(cycle.days > d0 and is_equal_approx(cycle.days - d0, ticks[0]), "Zeit laeuft in _process (ticked = Zuwachs)")
	_check(cycle.days - d0 < 0.01, "entspanntes Tempo (%.0f s pro Tag)" % cycle.day_length_sec)


func _test_phases() -> void:
	print("Phasen")
	var cases := [[5.5, PH.DAWN], [7.0, PH.DAY], [12.0, PH.DAY], [18.5, PH.DUSK], [20.0, PH.NIGHT], [2.0, PH.NIGHT]]
	_check(cases.all(func(c: Array) -> bool: return DayNightCycle.phase_at(c[0]) == c[1]), "Stunden -> Phase")
	var changes := []
	var on_phase := func(ph: int) -> void: changes.append(ph)
	cycle.phase_changed.connect(on_phase)
	var day0 := cycle.day_index()
	for i in 96:
		cycle.advance(1.0 / 96.0)  # ein ganzer Tag in Viertelstunden
	cycle.phase_changed.disconnect(on_phase)
	_check(changes == [PH.DUSK, PH.NIGHT, PH.DAWN, PH.DAY], "ein Tag: Abend -> Nacht -> Morgen -> Tag %s" % [changes])
	_check(cycle.day_index() == day0 + 1, "Tag weitergezaehlt")
	_set_hour(22.0)
	_check(cycle.is_night() and cycle.phase == PH.NIGHT, "22 Uhr ist Nacht")


func _test_weather() -> void:
	print("Wetter")
	var seen := {}
	for d in 40:
		seen[cycle.weather_for_day(d)] = true
	_check(seen.size() >= 4, "%d Wetterlagen in 40 Tagen" % seen.size())
	_check(cycle.weather_for_day(5) == cycle.weather_for_day(5), "reproduzierbar je Tag")
	var other := DayNightCycle.new()
	other.weather_seed = cycle.weather_seed + 1
	var differs := false
	for d in 20:
		differs = differs or other.weather_for_day(d) != cycle.weather_for_day(d)
	other.free()
	_check(differs, "anderer Seed, anderes Wetter")
	var changed := [0]
	var on_w := func(_w: int) -> void: changed[0] += 1
	cycle.weather_changed.connect(on_w)
	for d in 10:
		cycle.advance(1.0)
		_check(cycle.weather == cycle.weather_for_day(cycle.day_index()), "Tag %d: %s" % [cycle.day_index() + 1,
				DayNightCycle.WEATHER_NAMES[cycle.weather]])
	cycle.weather_changed.disconnect(on_w)
	_check(changed[0] > 0, "Wetterwechsel gemeldet (%d)" % changed[0])


func _test_visuals() -> void:
	print("Sonne + Nebel")
	cycle.weather = W.CLEAR
	_set_hour(12.0)
	cycle._apply_visuals()
	var noon := sun.light_energy
	var noon_pitch := sun.rotation.x
	_check(is_equal_approx(cycle.daylight(), 1.0) and is_equal_approx(noon, 1.0), "Mittag: volles Licht")
	_set_hour(0.0)
	cycle._apply_visuals()
	_check(cycle.daylight() < 0.01 and sun.light_energy < 0.2 and sun.light_color.b > sun.light_color.r,
			"Mitternacht: schwaches blaues Mondlicht")
	_set_hour(8.0)
	cycle._apply_visuals()
	_check(sun.rotation.x > noon_pitch, "Morgens steht die Sonne flacher als mittags")
	cycle.weather = W.FOG
	cycle._apply_visuals()
	_check(is_equal_approx(env.fog_density, DayNightCycle.WEATHER_FOG[W.FOG]) and env.fog_density > DayNightCycle.WEATHER_FOG[W.CLEAR],
			"Nebel verdichtet den Fog")


func _test_monsters() -> void:
	print("Monster-Faktoren")
	cycle.weather = W.CLEAR
	_set_hour(12.0)
	var day := cycle.monster_modifiers()
	_set_hour(23.0)
	var night := cycle.monster_modifiers()
	_check(night.spawn > day.spawn and night.aggression > day.aggression and night.sight < day.sight,
			"nachts mehr, aggressiver, schlechtere Sicht")
	cycle.weather = W.FOG
	_check(cycle.monster_modifiers().sight < night.sight, "Nebel senkt die Sicht weiter")
	cycle.weather = W.STORM
	_check(cycle.monster_modifiers().aggression > night.aggression, "Sturm macht aggressiver")


func _test_hud() -> void:
	print("HUD-Uhr + Prolog")
	_check(is_equal_approx(DayClock.arc_t(12.0, 6.0), 0.5) and DayClock.arc_t(3.0, 6.0) > 1.0,
			"Sonne mittags im Zenit, nachts unter dem Horizont")
	_check(is_equal_approx(DayClock.arc_t(0.0, 18.0), 0.5) and DayClock.arc_t(12.0, 18.0) > 1.0,
			"Mond um Mitternacht im Zenit, mittags weg")
	var hud: StoryHUD = world.get_node("StoryHUD")
	cycle.weather = W.RAIN
	_set_hour(14.5)
	_check(hud.clock.cycle == cycle and cycle.time_text().contains("14:30") and cycle.time_text().contains("Regen"),
			"Uhr-Text: %s" % cycle.time_text())
	_check(hud.prolog_label.text == StoryHUD.PROLOG[0], "Prolog: erste Zeile laeuft")


func _set_hour(h: float) -> void:
	cycle.days = floorf(cycle.days) + h / 24.0
	cycle.advance(0.0)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [FAIL] ") + label)
	if not ok:
		_fails += 1
