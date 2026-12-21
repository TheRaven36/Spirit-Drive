extends SceneTree
## Headless-Test: Guardian-Modell (Skelett), prozedurale Animation, Grapple-Slash (Auto-Schlag, Durchschnitt,
## Hakenflug), Schwung (verlustfreies Pendel, Perfekt-Loslassen, Windstoss), Kampf-Effekte und aufgeraeumtes HUD (Uhr oben rechts, Tab-Uebersicht mit Live-Werten).
## Aufruf: godot --headless --path . --script res://tests/guardian_feel_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const HUMANOID := ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
		"LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
		"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]

var _fails := 0
var world: Node
var arena: Node
var g: GuardianController


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	world = load("res://scenes/training_cave.tscn").instantiate()
	root.add_child(world)
	arena = world.get_node("Areas/TestArena")
	g = world.get_node("Guardian")
	g.get_node("SpiritEntity").process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(20)
	await _test_model()
	await _test_animation()
	await _test_wallrun_lean()
	await _test_landing_dust()
	await _test_slam()
	await _test_rope_fling()
	await _test_swing()
	await _test_hook_shot()
	await _test_auto_slash()
	await _test_crit()
	await _test_fx()
	await _test_near_fade()
	await _test_hud()
	print("GUARDIAN FEEL TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


func _skeleton() -> Skeleton3D:
	return g.find_children("*", "Skeleton3D", true, false).front()


func _test_model() -> void:
	print("Modell + Skelett")
	var sk := _skeleton()
	_check(sk != null, "Guardian hat ein Skeleton3D")
	var missing := HUMANOID.filter(func(b: String) -> bool: return sk.find_bone(b) < 0)
	_check(missing.is_empty(), "alle Humanoid-Knochen vorhanden %s" % str(missing))
	var body := sk.get_node_or_null("Body") as MeshInstance3D
	_check(body != null and body.skin != null and body.mesh.get_surface_count() >= 4, "Mesh mit Skin + Materialien")
	_check(g.knife_tp.get_parent() is BoneAttachment3D
			and (g.knife_tp.get_parent() as BoneAttachment3D).bone_name == "RightHand", "Klinge sitzt in der rechten Hand")
	_check(g.get_node("Collision").shape is CapsuleShape3D, "Kollisions-Kapsel unveraendert")


func _test_animation() -> void:
	print("Prozedurale Animation")
	var sk := _skeleton()
	var leg := sk.find_bone("LeftUpperLeg")
	await _place(Vector3(0, 1.2, 0))
	await _process_frames(20)
	var idle := sk.get_bone_pose_rotation(leg)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	var swing := 0.0
	for i in 40:
		await process_frame
		swing = maxf(swing, sk.get_bone_pose_rotation(leg).angle_to(idle))
	Input.action_release("move_forward")
	Input.action_release("sprint")
	_check(swing > 0.4, "Laufzyklus bewegt die Beine (%.2f rad)" % swing)
	var arm := sk.find_bone("RightUpperArm")
	await _place(Vector3(0, 1.2, 0))
	await _process_frames(20)
	var rest := sk.get_bone_pose_rotation(arm)
	g.knife.request_slash(null)
	var moved := 0.0
	for i in 12:
		await process_frame
		moved = maxf(moved, sk.get_bone_pose_rotation(arm).angle_to(rest))
	_check(moved > 1.0, "Slash schwingt den Schwertarm (%.2f rad)" % moved)
	await _frames(30)


## Wall-Run: Fuesse an der Wand, Kopf von der Wand weg; Kamera neigt sich ebenfalls weg.
func _test_wallrun_lean() -> void:
	print("Wall-Run-Haltung")
	var sk := _skeleton()
	await _place(Vector3(14.9, 4.0, -18.0))
	g.velocity = Vector3(2.0, 2.0, -14.0)
	Input.action_press("move_forward")
	Input.action_press("move_right")
	var ran := false
	for i in 30:
		await physics_frame
		if g.state == GuardianController.State.WALLRUN:
			ran = true
			break
	await _process_frames(15)
	_check(not _debris().is_empty(), "Wand-Kontakt: Brocken rieseln von der Wand")
	var n := g.wall_normal()
	var head := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head"))).origin
	var foot_l := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("LeftFoot"))).origin
	var foot_r := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightFoot"))).origin
	var feet := (foot_l + foot_r) * 0.5
	var still := g.state == GuardianController.State.WALLRUN
	var roll := g.camera.rotation.z
	Input.action_release("move_forward")
	Input.action_release("move_right")
	_check(ran and still, "Wall-Run aktiv")
	# Abstand zur Wand entlang der Normalen: Kopf weiter weg als die Fuesse.
	_check((head - feet).dot(n) > 0.15, "Kopf kippt von der Wand weg (%.2f m)" % (head - feet).dot(n))
	_check(roll * -n.dot(g.cam_rig.global_basis.x) > 0.02, "Kamera neigt sich von der Wand weg (%.2f)" % roll)
	await _place(Vector3(0, 1.2, 0))


func _test_landing_dust() -> void:
	print("Landestaub")
	var soft := await _land_dust(4.0, 0.0)
	var hard := await _land_dust(30.0, -40.0)
	_check(soft > 0 and hard > soft * 2, "Staubwolke waechst mit dem Tempo (%d -> %d Partikel)" % [soft, hard])
	_check(not _debris().is_empty(), "harte Landung schleudert Brocken")
	await _place(Vector3(0, 1.2, 0))


func _test_slam() -> void:
	print("Slam")
	var d := _dummy()
	var hits_before := d.hits_taken
	await _place(d.global_position + Vector3(0, 1.0, 1.5))
	_check(not g.start_slam(), "kein Slam am Boden")
	await _place(d.global_position + Vector3(0, 14.0, 1.5))
	var impact := []
	g.slammed.connect(func(pos: Vector3, k: float) -> void: impact.append(k), CONNECT_ONE_SHOT)
	_check(g.start_slam() and g.is_slamming() and g.velocity.y <= -g.slam_speed, "Slam in der Luft: senkrechter Sturz")
	for i in 120:
		await physics_frame
		if not g.is_slamming():
			break
	await _process_frames(2)
	var fx := g.get_node("CombatFX")
	var cracks := fx.get_children().filter(func(c: Node) -> bool:
		return c is MeshInstance3D and (c as MeshInstance3D).mesh is ArrayMesh)
	_check(impact.size() == 1 and impact[0] > 0.0, "Aufschlag mit Staerke %.2f" % (impact[0] if impact else -1.0))
	_check(d.hits_taken > hits_before, "Flaechenschaden trifft den Gegner unter dem Slam")
	_check(not cracks.is_empty() and not _debris().is_empty(), "Bodenrisse + Brocken am Aufschlag")
	_check(g.velocity.y > 0.0, "Rueckprall nach dem Aufschlag")
	await _place(Vector3(0, 1.2, 0))


func _test_rope_fling() -> void:
	print("Ausklinken mit Schwung")
	await _place(Vector3(0, 12.0, 0))
	g.velocity = Vector3(0, 2, -30)
	var flung := []
	g.rope_flung.connect(func(v: Vector3) -> void: flung.append(v), CONNECT_ONE_SHOT)
	var before := g.velocity.length()
	g._release_fling()
	_check(flung.size() == 1 and g.velocity.length() > before, "Schub beim Loslassen (%.1f -> %.1f m/s)" % [before, g.velocity.length()])
	var fx := g.get_node("CombatFX") as CombatFX
	fx.impact_frame()
	_check(fx._impact_rect.visible, "Impact-Frame sichtbar")
	await _place(Vector3(0, 1.2, 0))


func _test_swing() -> void:
	print("Schwung: Pendel, Perfekt-Loslassen, Windstoss")
	var up35 := Vector3(0, sin(deg_to_rad(35.0)), -cos(deg_to_rad(35.0)))
	_check(g.swing_quality(up35 * 40.0, 20.0) > 0.95, "Aufschwung unter 35 Grad = perfekt")
	_check(g.swing_quality(up35 * 40.0, 2.0) == 0.0, "ohne Pendel kein Kick")
	_check(g.swing_quality(Vector3(0, -0.5, -1).normalized() * 40.0, 20.0) == 0.0, "im Abschwung kein Kick")
	await _test_pendulum()
	# Perfekt-Loslassen: Kick + Ladung zurueck
	await _place(Vector3(0, 30, 0))
	g.dash_charges = 0
	g._swing_dip = 20.0
	g.velocity = up35 * 40.0
	var perfect := []
	g.swing_perfect.connect(func(q: float, _v: Vector3) -> void: perfect.append(q), CONNECT_ONE_SHOT)
	g._release_fling()
	_check(perfect.size() == 1 and g.velocity.length() > 40.0 + g.perfect_kick * 0.9,
			"Perfekt-Loslassen: Kick auf %.0f m/s" % g.velocity.length())
	_check(g.dash_charges == 1, "Perfekt-Loslassen gibt eine Windstoss-Ladung zurueck")
	# Windstoss: faengt den Fall ab, Ladungen, Auffuellen am Boden
	await _place(Vector3(0, 30, 0))
	g.dash_charges = g.air_dash_charges
	g.velocity = Vector3(0, -20, 0)
	var dashed := []
	g.air_dashed.connect(func(v: Vector3) -> void: dashed.append(v), CONNECT_ONE_SHOT)
	_check(g.air_dash() and g.velocity.y > 0.0 and dashed.size() == 1, "Windstoss faengt den Fall ab")
	g._dash_cd = 0.0
	_check(g.air_dash() and not g.air_dash(), "Ladungen verbraucht")
	for i in 240:
		await physics_frame
		if g.is_on_floor():
			break
	await _frames(2)
	_check(g.dash_charges == g.air_dash_charges, "am Boden wieder voll")
	_check(not g.air_dash(), "kein Windstoss am Boden")
	await _place(Vector3(0, 1.2, 0))


## Starres Seil, Start waagerecht: unten fast volles Fall-Tempo, drueben fast wieder auf Starthoehe.
func _test_pendulum() -> void:
	var rope := 30.0
	var start := Vector3(-120, 45, 100)
	await _place(start)
	g.hook_left.attach(start + Vector3(0, 0, -rope), null, start)
	g._primary = g.hook_left
	Input.action_press("move_back")
	var bottom_speed := 0.0
	var top := -INF
	for i in 300:
		await physics_frame
		if g.global_position.z < start.z - rope:
			top = maxf(top, g.global_position.y)
			if g.velocity.y < 0.0 and top > start.y - rope * 0.8:
				break
		else:
			bottom_speed = maxf(bottom_speed, g.velocity.length())
	Input.action_release("move_back")
	var ideal := sqrt(2.0 * g.gravity * rope)
	_check(bottom_speed > ideal * 0.9, "Pendel unten %.0f von %.0f m/s" % [bottom_speed, ideal])
	_check(top > start.y - rope * 0.2, "Pendel kommt drueben fast auf Hoehe (%.1f von %.1f m)" % [top, start.y])
	_check(g._swing_dip > rope * 0.8, "Pendel-Tiefe gemerkt (%.0f m)" % g._swing_dip)
	g._release_all_hooks()


## Guardian aus height mit Fall-Tempo fallen lassen; Summe der Staub-Partikel nach der Landung.
func _land_dust(height: float, vy: float) -> int:
	await _frames(40)  # alten Staub abklingen lassen
	var fx := g.get_node("CombatFX")
	var old := fx.get_children()
	await _place(Vector3(0, height, 0))
	g.velocity.y = vy
	for i in 120:
		await process_frame
		if g.is_on_floor():
			break
	await _process_frames(2)
	var total := 0
	for c in fx.get_children():
		if c is CPUParticles3D and not old.has(c) and (c as CPUParticles3D).gravity.y > 0.0:
			total += (c as CPUParticles3D).amount
	return total


## Brocken-Partikel (starke Schwerkraft) der CombatFX.
func _debris() -> Array:
	return g.get_node("CombatFX").get_children().filter(func(c: Node) -> bool:
		return c is CPUParticles3D and (c as CPUParticles3D).gravity.y < -20.0)


func _test_hook_shot() -> void:
	print("Sichtbarer Hakenflug")
	await _place(Vector3(0, 20, 0))
	var latched: Array = []
	g.hook_latched.connect(func(h: GrappleHook) -> void: latched.append(h), CONNECT_ONE_SHOT)
	g.hook_left.attach(g.global_position + Vector3(0, 30, -30), null, g.global_position)
	_check(g.hook_left.shot == 0.0, "Haken startet an der Huefte")
	await _process_frames(2)  # process_frame kommt vor _process -> erst der zweite zaehlt
	_check(g.hook_left.shot > 0.0 and g.hook_left.shot < 1.0, "Haken fliegt (%.2f)" % g.hook_left.shot)
	await _process_frames(20)
	_check(latched.size() == 1 and g.hook_left.shot == 1.0, "Einrast-Signal am Anker")
	_check(g.hook_left.visual_tip.distance_to(g.hook_left.anchor_world()) < 0.05, "Seilspitze sitzt am Anker")
	g._release_all_hooks()


## LMB gehalten bis zum Ziel: Schlag startet von selbst, trifft mit vollem Tempo, Guardian fliegt durch.
func _test_auto_slash() -> void:
	print("Auto-Schlag beim Anflug + Durchschnitt")
	var d := _dummy()
	d.global_position = Vector3(0, 1.0, -45)
	await _place(Vector3(0, 14, 0))
	g.velocity = Vector3(0, 0, -45)
	g.hard_lock = d
	g._fire_combat_hook(d)
	Input.action_press("attack")
	g._attack_held_t = 1.0
	var hits := d.hits_taken
	var hit_speed := 0.0
	var passed := false
	for i in 120:
		await physics_frame
		if d.hits_taken > hits and hit_speed == 0.0:
			hit_speed = g.knife.swing_speed()
		if hit_speed > 0.0 and g.global_position.z < d.global_position.z - 1.0:
			passed = true
			break
	Input.action_release("attack")
	_check(d.hits_taken > hits, "Treffer ohne Loslassen")
	_check(hit_speed > 50.0, "Treffer mit vollem Anflug-Tempo (%.0f m/s)" % hit_speed)
	_check(passed, "Guardian fliegt durch den Gegner hindurch")
	_check(g.combat_hook() == null, "Combat-Seil geloest")
	await _frames(30)
	_check(g.get_collision_exceptions().is_empty(), "Durchflug-Ausnahme laeuft ab")
	g.release_hard_lock()


func _test_crit() -> void:
	print("Aufgeladener Crit")
	var d := _dummy()
	d.global_position = Vector3(0, 1.0, -45)
	await _place(Vector3(0, 14, 0))
	g.velocity = Vector3(0, 0, -45)
	g._fire_combat_hook(d)
	Input.action_press("attack")
	g._attack_held_t = 1.0
	var window := false
	for i in 120:
		await physics_frame
		if g.crit_ready():
			window = true
			break
	_check(window, "Crit-Fenster oeffnet sich kurz vor dem Ziel")
	var hit := {}
	g.knife.hit_landed.connect(func(_t: Node, _dmg: float, info: Dictionary) -> void:
		if hit.is_empty():
			hit.merge(info), CONNECT_ONE_SHOT)
	Input.action_release("attack")
	for i in 120:
		await physics_frame
		if not hit.is_empty():
			break
	_check(hit.get("crit", false), "Schlag bei Ankunft ist ein Crit")
	_check(not g.knife.crit_next, "Crit verbraucht")
	await _frames(30)


func _test_fx() -> void:
	print("Kampf-Effekte")
	var fx := g.get_node("CombatFX") as CombatFX
	await _frames(60)  # Effekte des Anflug-Tests abklingen lassen
	var before := fx.get_child_count()
	g.knife.request_slash(null)
	await _process_frames(2)
	var arcs := g.get_children().filter(func(c: Node) -> bool:
		return c is MeshInstance3D and (c as MeshInstance3D).material_override is ShaderMaterial)
	_check(not arcs.is_empty(), "Slash-Bogen erscheint am Guardian")
	fx.burst(g.global_position, Color.WHITE, 10, 5.0)
	fx.dust(g.global_position, 6, 3.0)
	var parts := fx.get_children().filter(func(c: Node) -> bool: return c is CPUParticles3D)
	_check(parts.size() >= 2, "Funken + Staub erzeugt")
	fx.shockwave(g.global_position, Color.WHITE, 3.0)
	var rings := fx.get_children().filter(func(c: Node) -> bool:
		return c is MeshInstance3D and (c as MeshInstance3D).mesh is TorusMesh)
	_check(rings.size() == 1, "Schockwellen-Ring am Treffer")
	var scr := GDScript.new()
	scr.source_code = "extends Node\nvar hp := 0.0\n"
	scr.reload()
	var dead := Node.new()
	dead.set_script(scr)
	_check(CombatFX.is_kill(dead) and not CombatFX.is_kill(null), "Todesstoss erkannt (Finisher)")
	dead.free()
	await _frames(60)
	_check(fx.get_child_count() <= before, "Einmal-Effekte raeumen sich auf (%d -> %d)" % [before, fx.get_child_count()])
	_check(Engine.time_scale == 1.0, "kein Hit-Stop im Headless-Test")


## Kamera nah am Guardian (Blick von unten): Koerper + Effekte durchsichtig, Seile bleiben.
func _test_near_fade() -> void:
	print("Nah-Ausblenden")
	var fx := g.get_node("CombatFX") as CombatFX
	var body := g.find_children("Body", "MeshInstance3D", true, false).front() as GeometryInstance3D
	var ropes := g.get_node("Ropes") as GeometryInstance3D
	await _process_frames(5)
	_check(g.near_fade == 0.0 and body.transparency == 0.0, "normaler Abstand: voll sichtbar")
	var dist := g.tp_distance
	g.tp_distance = 1.2
	fx.dust(g.global_position, 4, 2.0)
	await _process_frames(5)
	var dust := fx.get_children().filter(func(c: Node) -> bool: return c is CPUParticles3D)
	_check(g.near_fade > 0.5 and body.transparency > 0.4, "Kamera nah: Koerper durchsichtig (%.2f)" % body.transparency)
	_check(not dust.is_empty() and (dust.back() as GeometryInstance3D).transparency > 0.4, "Effekte durchsichtig")
	_check(ropes.transparency == 0.0, "Seile bleiben sichtbar")
	g.tp_distance = dist
	await _process_frames(5)
	_check(g.near_fade == 0.0 and body.transparency == 0.0, "zurueck auf Abstand: wieder sichtbar")


func _test_hud() -> void:
	print("HUD")
	var story := world.get_node("StoryHUD") as StoryHUD
	var vp := story.get_viewport().get_visible_rect().size
	_check(story.clock.get_global_rect().position.x > vp.x * 0.6 and story.clock.get_global_rect().position.y < 40.0,
			"Uhr kompakt oben rechts")
	var dbg := world.get_node("HUD") as DebugHUD
	_check(dbg.get_children().filter(func(c: Node) -> bool: return c is Label).is_empty(),
			"kein Debug-Text mehr im Bild")
	var hud := world.get_node("MinimalHUD") as MinimalHUD
	_check(_key_matches("toggle_controls_overlay", KEY_TAB), "Tab blendet die Uebersicht ein")
	hud.toggle_controls_overlay()
	await _process_frames(2)
	var info := hud.get_node("%InfoGrid") as GridContainer
	var texts := info.get_children().map(func(l: Label) -> String: return l.text)
	_check(texts.has("Tempo") and texts.has("FPS") and texts.has("Treffer"), "Uebersicht enthaelt die Live-Werte")
	_check((hud.get_node("%StatusGrid") as GridContainer).get_child_count() >= 6, "Uebersicht enthaelt den Status")
	hud.toggle_controls_overlay()
	g.velocity = Vector3(0, 0, -33)
	await _process_frames(1)
	_check((hud.get_node("%SpeedValue") as Label).text == "33", "Tempo-Anzeige unten")
	g.dash_charges = 1
	await _process_frames(1)
	_check(hud.dash_label.visible and hud.dash_label.get_parsed_text() == MinimalHUD.DASH_PIP.repeat(g.air_dash_charges),
			"Windstoss-Ladungen neben dem Tempo")


# --- Hilfen ---------------------------------------------------------------
func _dummy() -> TrainingDummy:
	for c in arena.get_children():
		if c is TrainingDummy:
			return c
	return null


func _place(pos: Vector3) -> void:
	g._release_all_hooks()
	g.global_position = pos
	g.velocity = Vector3.ZERO
	g._yaw = 0.0
	g._vel_history.clear()
	g.reset_physics_interpolation()
	await _frames(2)


func _key_matches(action: String, key: Key) -> bool:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = true
	return InputMap.event_is_action(ev, action, true)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _process_frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [FAIL] ") + label)
	if not ok:
		_fails += 1
