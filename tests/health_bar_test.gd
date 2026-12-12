extends SceneTree
## Headless-Test: Lebensbalken statt HP-Zahl an allen Gegnern (Dummy, Riese/Gross-Monster,
## Rudel-Monster, neutrale Tiere). Schaden zieht den Balken ab, das Nachlauf-Segment folgt.
## Aufruf: godot --headless --path . --script res://tests/health_bar_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const DUMMY := preload("res://scenes/props/training_dummy.tscn")

var _fails := 0
var stage: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	await _test_dummy()
	await _test_giant()
	await _test_armor()
	await _test_creatures()
	await _test_lag()
	print("HEALTH BAR TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


func _test_dummy() -> void:
	print("Trainings-Dummy")
	var d: TrainingDummy = DUMMY.instantiate()
	stage.add_child(d)
	await process_frame
	var bar := d.get_node("HealthBar") as HealthBar3D
	_check(bar != null and is_equal_approx(bar.get_ratio(), 1.0), "Balken voll beim Start")
	_check(not d._label.text.contains("300"), "keine HP-Zahl mehr im Label")
	d.take_hit(75.0, Vector3.FORWARD, null)
	_check(is_equal_approx(bar.get_ratio(), 0.75), "75 von 300 Schaden -> Balken 75 %% (%.2f)" % bar.get_ratio())
	d.take_hit(500.0, Vector3.FORWARD, null)
	_check(bar.get_ratio() == 0.0 and not bar.visible, "besiegt: Balken leer und ausgeblendet")
	d.queue_free()


func _test_giant() -> void:
	print("Trainings-Riese")
	var g := TrainingGiant.new()
	g.max_armor = 0.0
	stage.add_child(g)
	await process_frame
	g.take_hit(600.0, Vector3.FORWARD, null)
	_check(is_equal_approx(g._bar.get_ratio(), 0.8), "600 von 3000 Schaden -> Balken 80 %")
	_check(not g._label.text.contains("2400"), "Label zeigt nur noch Name/Status, keine Zahl")
	g.queue_free()


func _test_armor() -> void:
	print("Riese mit Ruestung")
	var g := TrainingGiant.new()
	stage.add_child(g)
	await process_frame
	g.take_hit(200.0, Vector3.FORWARD, null)
	_check(is_equal_approx(g._bar.get_ratio(), 1.0), "Treffer in die Ruestung zieht keine HP ab")
	g.take_hit(600.0, Vector3.FORWARD, null)
	_check(is_equal_approx(g._bar.get_ratio(), 0.9), "Rest-Schaden nach Ruestungsbruch zieht ab (%.2f)" % g._bar.get_ratio())
	g.queue_free()


func _test_creatures() -> void:
	print("Fauna")
	var cat := FaunaCatalog.load_default()
	var pack := Creature.create(cat.of_kind(CreatureData.Kind.PACK)[0])
	var animal := Creature.create(cat.of_kind(CreatureData.Kind.NEUTRAL)[0])
	stage.add_child(pack)
	stage.add_child(animal)
	await process_frame
	_check(pack._bar.visible and is_equal_approx(pack._bar.get_ratio(), 1.0), "Rudel-Monster: Balken sichtbar und voll")
	_check(not animal._bar.visible, "neutrales Tier: Balken erst nach dem ersten Treffer")
	pack.take_hit(pack.max_hp * 0.4, Vector3.FORWARD, null)
	animal.take_hit(animal.max_hp * 0.25, Vector3.FORWARD, null)
	_check(is_equal_approx(pack._bar.get_ratio(), 0.6), "Rudel-Monster: 40 % Schaden -> 60 % Balken")
	_check(animal._bar.visible and is_equal_approx(animal._bar.get_ratio(), 0.75), "neutrales Tier: Balken nach Treffer")
	pack.queue_free()
	animal.queue_free()


func _test_lag() -> void:
	print("Nachlauf-Segment")
	var bar := HealthBar3D.create(1.0, 0.1)
	stage.add_child(bar)
	bar.set_ratio(0.5)
	_check(is_equal_approx(bar._lag, 1.0), "verlorener Schaden bleibt kurz hell sichtbar")
	await create_timer(HealthBar3D.LAG_DELAY + 1.0 / HealthBar3D.LAG_SPEED).timeout
	_check(is_equal_approx(bar._lag, 0.5), "Segment laeuft auf den neuen Stand nach")
	bar.set_ratio(1.0)
	_check(is_equal_approx(bar._lag, 1.0), "Heilung/Respawn: sofort voll, kein Segment")
	bar.queue_free()


func _check(ok: bool, msg: String) -> void:
	print("  %s %s" % ["OK  " if ok else "FAIL", msg])
	if not ok:
		_fails += 1
