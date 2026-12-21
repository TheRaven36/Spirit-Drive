class_name CombatFX
extends Node3D
## Kampf-, Bewegungs- und Tempo-Effekte des Guardians (nur Optik, keine Spiel-Logik):
##   Sounds ......... Haken (Abschuss/Einrasten), Slash, Treffer (schwer ab hohem Tempo), Landung, Fahrtwind
##                    (synthetisiert von tools/build_sfx.gd, assets/audio/)
##   Landen/Springen  Staub-Ring (staerker bei hohem Fall-Tempo, harte Landung = Wackeln), Wall-Run = Staubspur
##   Hakenflug ...... sichtbarer Hakenkopf an der Seilspitze (GrappleHook.shot / visual_tip)
##   Einrasten ...... Funken am Anker; am Gegner groesser + FOV-Kick + kurzes Wackeln
##   Anflug-Spur .... leuchtendes Band hinter dem Guardian bei hohem Tempo / im Combat-Anflug
##   Nachbilder ..... halbtransparente Abbilder der aktuellen Pose im Combat-Anflug und bei schnellen Schlaegen
##   Speedlines ..... Bildschirm-Streifen, Staerke = Tempo (Shader assets/shaders/speed_lines.gdshader)
##   Slash-Bogen .... Sichel in Klingenfarbe, Groesse + Helligkeit wachsen mit dem Anflug-Tempo
##   Treffer ........ Funken, Licht-Blitz, Schockwellen-Ring, Kreuz-Schnitt (ab hohem Tempo), Hit-Stop + Wackeln;
##                    Todesstoss = Finisher (langer Hit-Stop, grosser Ring, doppelte Funken);
##                    schwere Treffer/Kill/Slam = Impact-Frame (Bild kurz invertiert)
##   Slam ........... Sturz: Nachbilder + Speedlines; Aufschlag: Bodenrisse, Brocken-Ring, Staubpilz, Druckwellen
##   Crit ........... Fenster offen (LMB halten, Ziel nah): Gold-Blitz an der Klinge + Ton = jetzt loslassen;
##                    Crit-Treffer: Gold-Funken, grosser Ring, Impact-Frame
##   Grapple-Shift .. Einrasten an der Welt: Zug-Ring + FOV-Stoss; Ausklinken mit Schwung: Druckring + Nachbilder
## Haengt als Kind "CombatFX" am Guardian und hoert nur auf dessen Signale.

@export_group("Tempo")
## Ab diesem Tempo (m/s) beginnen Speedlines und Spur ...
@export var fx_speed_min := 26.0
## ... volle Staerke bei diesem Tempo.
@export var fx_speed_max := 80.0
@export_group("Treffer")
## Hit-Stop (s Echtzeit) bei langsamen ... und bei Top-Tempo-Treffern.
@export var hitstop_min := 0.03
@export var hitstop_max := 0.11
## Kamera-Wackeln (m) bei langsamen ... und bei Top-Tempo-Treffern.
@export var shake_min := 0.03
@export var shake_max := 0.2
## Ab diesem Tempo-Anteil (0..1) kommt der Kreuz-Schnitt dazu.
@export var cross_slash_from := 0.35

const SFX := {
	"hook_fire": preload("res://assets/audio/hook_fire.wav"),
	"hook_latch": preload("res://assets/audio/hook_latch.wav"),
	"slash": preload("res://assets/audio/slash.wav"),
	"hit": preload("res://assets/audio/hit.wav"),
	"hit_heavy": preload("res://assets/audio/hit_heavy.wav"),
	"land": preload("res://assets/audio/land.wav"),
}
const WIND := preload("res://assets/audio/wind_loop.wav")
## Fahrtwind: leise bis voll (dB) ueber speed_factor.
const WIND_DB_MIN := -40.0
const WIND_DB_MAX := -6.0
const ARC_SHADER := preload("res://assets/shaders/slash_arc.gdshader")
const SPEED_SHADER := preload("res://assets/shaders/speed_lines.gdshader")
const TRAIL_POINTS := 24
const TRAIL_WIDTH := 0.07
const TRAIL_TIME := 0.2
## Bogen-Mesh: Oeffnungswinkel (rad), Innen-/Aussenradius (Einheitsgroesse, skaliert per Node).
const ARC_SPAN := 3.6
const ARC_INNER := 0.45
const ARC_SEGMENTS := 28
const HITSTOP_SCALE := 0.06
## Nachbilder: Abstand (s) und Lebensdauer (s).
const GHOST_EVERY := 0.05
const GHOST_LIFE := 0.25
## Staub beim Landen ab diesem Fall-Tempo (m/s), Kamera-Wackeln ab einer harten Landung.
const LAND_DUST_MIN := 3.0
const HARD_LANDING := 22.0
## Aufprall-Tempo (Fall + halbe Waagerechte), ab dem die Staubwolke voll ist; ab LAND_DEBRIS fliegen Brocken.
const LAND_FULL := 45.0
const LAND_DEBRIS := 0.35
const DUST_COLOR := Color(0.82, 0.8, 0.76, 0.8)
## Kantenlaenge eines Staub-Puffs (m) bei Skalierung 1.
const DUST_PUFF := 1.0
const DEBRIS_COLOR := Color(0.42, 0.4, 0.38)
## Wall-Run: Staub-Takt, Brocken-Takt; Laufstaub am Boden ab diesem Tempo.
const WALL_FULL := 35.0
const WALL_DUST_EVERY := 0.05
const WALL_DEBRIS_EVERY := 0.22
const RUN_DUST_SPEED := 14.0
const RUN_DUST_EVERY := 0.08
## Schockwellen-Ring am Treffer: Radius (m) bei langsamen ... und Top-Tempo-Treffern, Dauer (s).
const RING_RADIUS := Vector2(1.2, 3.5)
const RING_TIME := 0.22
## Todesstoss: laengerer Hit-Stop, grosser Ring, doppelte Funken – der Kill soll sich verdient anfuehlen.
const KILL_HITSTOP := 0.18
const KILL_RING := 6.0
const KILL_SHAKE := 0.3
## Impact-Frame (Bild invertiert) bei schweren Treffern ab diesem Tempo-Anteil; Dauer in Echtzeit.
const IMPACT_FRAME_FROM := 0.8
const IMPACT_FRAME_TIME := 0.06
const CRIT_COLOR := Color(1.0, 0.8, 0.25)
## Windstoss: heller Luftdruck-Puff (Wolke + Ring hinter dem Guardian).
const DASH_COLOR := Color(0.8, 0.93, 1.0, 0.85)
## Perfekter Schwung: kurzer Zeit-Stopp (s) vor dem Kick – der Moment soll "einrasten".
const PERFECT_HITSTOP := 0.05
## Speedline-Stoss (Abklingrate je s) fuer Tempo-Wechsel (Einrasten, Ausklinken, Slam).
const SPEED_PULSE_DECAY := 2.5
## Bodenrisse: Anzahl Aeste (min, max), Lebensdauer, Farben (dunkler Riss, glimmender Kern).
const CRACK_BRANCHES := Vector2i(6, 11)
const CRACK_LIFE := 2.5
const CRACK_WIDTH := 0.35
const CRACK_COLOR := Color(0.05, 0.04, 0.05, 0.9)
const CRACK_GLOW := Color(1.0, 0.55, 0.3, 0.9)
## Harte Landung ohne Slam: ab diesem Fall-Tempo reisst der Boden leicht.
const CRACK_LANDING := 32.0
const IMPACT_SHADER_CODE := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float amount = 0.0;
void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	COLOR = vec4(mix(c, vec3(1.0) - c, amount), 1.0);
}
"""

var guardian: GuardianController
var _heads: Array[MeshInstance3D] = []
var _speed_mat: ShaderMaterial
var _speed_layer: CanvasLayer
var _trail: MeshInstance3D
var _trail_mesh: ImmediateMesh
var _trail_pts: Array = []  # [pos, alter]
var _trail_mat: StandardMaterial3D
var _arc_mesh: ArrayMesh
## Echtzeit-Ende des Hit-Stops (Time.get_ticks_msec), 0 = keiner.
var _hitstop_until := 0
var _was_floor := true
var _fall_speed := 0.0
var _wall_dust_t := 0.0
var _wall_debris_t := 0.0
var _dust_quad: QuadMesh
var _run_dust_t := 0.0
var _air_speed := 0.0
var _was_wall := false
var _ghost_t := 0.0
var _body: MeshInstance3D
var _wind: AudioStreamPlayer
var _speed_pulse := 0.0
var _ghost_force := 0.0
var _impact_rect: ColorRect
var _crit_cue := false
static var _headless := DisplayServer.get_name() == "headless"


func _ready() -> void:
	guardian = get_parent() as GuardianController
	top_level = true
	global_transform = Transform3D.IDENTITY
	_arc_mesh = _build_arc_mesh()
	var bodies := guardian.find_children("Body", "MeshInstance3D", true, false)
	_body = bodies.front() as MeshInstance3D if not bodies.is_empty() else null
	_build_hook_heads()
	_build_speed_lines()
	_build_trail()
	_build_wind()
	_build_impact_frame()
	guardian.hook_latched.connect(_on_hook_latched)
	guardian.slam_started.connect(_on_slam_started)
	guardian.slammed.connect(_on_slammed)
	guardian.rope_flung.connect(_on_rope_flung)
	guardian.swing_perfect.connect(_on_swing_perfect)
	guardian.air_dashed.connect(_on_air_dashed)
	guardian.hook_fired.connect(func(_h: GrappleHook) -> void: sfx("hook_fire", -6.0, randf_range(0.95, 1.1)))
	# Kinder sind vor dem Guardian bereit -> Messer direkt holen (guardian.knife ist noch leer).
	var knife := guardian.get_node("Knife") as KnifeCombat
	knife.slash_started.connect(_on_slash_started)
	knife.hit_landed.connect(_on_hit)


func _process(delta: float) -> void:
	_tick_hitstop()
	_update_hook_heads()
	var dash := guardian.combat_hook() != null
	var k := speed_factor()
	_speed_pulse = move_toward(_speed_pulse, 0.0, SPEED_PULSE_DECAY * delta)
	_ghost_force -= delta
	var goal := clampf(k + (0.35 if dash else 0.0) + _speed_pulse, 0.0, 1.0) * (1.0 - guardian.near_fade)
	var cur: float = _speed_mat.get_shader_parameter("strength")
	_speed_mat.set_shader_parameter("strength", lerpf(cur, goal, 1.0 - exp(-8.0 * delta)))
	_speed_mat.set_shader_parameter("tint", Color.WHITE.lerp(guardian.knife.trail_color, 0.35) if dash else Color.WHITE)
	_update_trail(delta, dash or k > 0.05)
	_update_ground_fx(delta)
	var wind_k := clampf(guardian.velocity.length() / fx_speed_max, 0.0, 1.0)
	_wind.volume_db = lerpf(WIND_DB_MIN, WIND_DB_MAX, sqrt(wind_k))
	_wind.pitch_scale = lerpf(0.8, 1.5, wind_k)
	var fast_slash := guardian.knife.swing_progress >= 0.0 and guardian.knife.swing_speed() > fx_speed_min
	_update_ghosts(delta, dash or fast_slash or guardian.is_slamming() or _ghost_force > 0.0)
	_update_crit_cue()


## Crit-Fenster geht auf (LMB gehalten, Ankunft kurz bevor): einmal Gold-Blitz an der Klinge + heller Ton.
func _update_crit_cue() -> void:
	var in_window := Input.is_action_pressed("attack") and guardian.crit_ready()
	if in_window and not _crit_cue:
		var blade := guardian.knife_tp.global_position if guardian.knife_tp.visible else guardian.global_position
		flash(blade, CRIT_COLOR, 0.5, 0.12)
		sfx("hook_latch", -6.0, 1.7)
	_crit_cue = in_window


## Nachbild der aktuellen Pose (Skinning eingefroren), blendet schnell aus.
func _update_ghosts(delta: float, emit: bool) -> void:
	_ghost_t -= delta
	if not emit or _ghost_t > 0.0 or _body == null or guardian.first_person or _headless:
		return
	_ghost_t = GHOST_EVERY
	var mi := MeshInstance3D.new()
	mi.mesh = _body.bake_mesh_from_current_skeleton_pose()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var col := guardian.knife.trail_color if guardian.combat_hook() or guardian.knife.swing_progress >= 0.0 \
			else GuardianController.ROPE_COLOR
	var mat := _glow_mat(col, 1.3)
	mat.albedo_color.a = 0.35
	mi.material_override = mat
	add_child(mi)
	mi.global_transform = _body.global_transform
	var tw := mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, GHOST_LIFE)
	tw.tween_callback(mi.queue_free)


## Landung, Absprung, Laufstaub und Wand-Kontakt (Zustandswechsel des Guardians).
func _update_ground_fx(delta: float) -> void:
	var on_floor := guardian.is_on_floor()
	var feet := guardian.global_position + Vector3.DOWN * 0.85
	if not on_floor:
		_fall_speed = maxf(-guardian.velocity.y, 0.0)
		_air_speed = Vector2(guardian.velocity.x, guardian.velocity.z).length()
	elif not _was_floor and _fall_speed > LAND_DUST_MIN:
		_land(feet, _fall_speed, _air_speed)
	if _was_floor and not on_floor and guardian.velocity.y > 1.0:
		dust(feet, 8, 3.0)
	_was_floor = on_floor
	_update_run_dust(delta, on_floor, feet)
	_update_wall_fx(delta, feet)


## Staubwolke beim Aufkommen: je schneller, desto groesser (Ring, Pilz, Spritzer in Laufrichtung, Brocken).
func _land(feet: Vector3, fall: float, horizontal: float) -> void:
	var k := clampf((fall + horizontal * 0.5) / LAND_FULL, 0.0, 1.0)
	var size := lerpf(1.0, 2.8, k)
	dust(feet, int(lerpf(12, 80, k)), lerpf(4.0, 18.0, k), size)
	dust(feet, int(lerpf(4, 28, k)), lerpf(1.5, 6.0, k), size * 1.3, Vector3.UP)
	var move := Vector3(guardian.velocity.x, 0.0, guardian.velocity.z)
	if move.length() > RUN_DUST_SPEED:
		dust(feet, int(lerpf(6, 30, k)), move.length() * 0.4, size, (move.normalized() + Vector3.UP * 0.4).normalized())
	if k > LAND_DEBRIS:
		debris(feet + Vector3.UP * 0.2, Vector3.UP, int(lerpf(4, 16, k)), lerpf(5.0, 11.0, k))
		shockwave(feet + Vector3.UP * 0.1, DUST_COLOR, lerpf(2.5, 7.0, k))
	if fall > CRACK_LANDING:
		cracks(feet, lerpf(1.5, 3.5, k), Color(CRACK_GLOW, 0.0))
	sfx("land", lerpf(-14.0, -2.0, k), randf_range(0.9, 1.1))
	if fall > HARD_LANDING and not _headless:
		guardian.add_camera_shake(lerpf(0.03, 0.14, k))


## Staubfahne hinter den Fuessen beim schnellen Laufen.
func _update_run_dust(delta: float, on_floor: bool, feet: Vector3) -> void:
	_run_dust_t -= delta
	var flat := Vector3(guardian.velocity.x, 0.0, guardian.velocity.z)
	if not on_floor or flat.length() < RUN_DUST_SPEED or _run_dust_t > 0.0:
		return
	_run_dust_t = RUN_DUST_EVERY
	var k := clampf(flat.length() / fx_speed_max, 0.0, 1.0)
	dust(feet, int(lerpf(2, 7, k)), lerpf(1.5, 4.0, k), lerpf(0.8, 1.6, k), (-flat.normalized() + Vector3.UP).normalized())


## Wand-Kontakt: Aufprall-Wolke + Brocken beim Ansetzen, Staub und Geroell waehrend des Laufs, Stoss beim Absprung.
func _update_wall_fx(delta: float, feet: Vector3) -> void:
	var on_wall := guardian.state == GuardianController.State.WALLRUN
	var n := guardian.wall_normal()
	var contact := feet - n * 0.35
	var k := clampf(guardian.velocity.length() / WALL_FULL, 0.0, 1.0)
	if on_wall and not _was_wall:
		dust(contact + Vector3.UP * 0.6, int(lerpf(12, 36, k)), lerpf(3.0, 9.0, k), 1.4, n)
		debris(contact + Vector3.UP * 1.0, n, int(lerpf(5, 12, k)), lerpf(3.0, 6.0, k))
	elif _was_wall and not on_wall and not guardian.is_on_floor():
		dust(contact + Vector3.UP * 0.4, 14, 5.0, 1.3, n)
	_was_wall = on_wall
	if not on_wall:
		return
	_wall_dust_t -= delta
	_wall_debris_t -= delta
	if _wall_dust_t <= 0.0:
		_wall_dust_t = WALL_DUST_EVERY
		dust(contact, int(lerpf(5, 12, k)), lerpf(2.0, 5.0, k), lerpf(1.6, 2.6, k), (n + Vector3.UP * 0.3).normalized())
	if _wall_debris_t <= 0.0:
		_wall_debris_t = WALL_DEBRIS_EVERY
		debris(contact + Vector3.UP * randf_range(0.2, 1.4), n, int(lerpf(2, 5, k)), 2.5)


## 0..1 zwischen fx_speed_min und fx_speed_max.
func speed_factor() -> float:
	return clampf((guardian.velocity.length() - fx_speed_min) / (fx_speed_max - fx_speed_min), 0.0, 1.0)


# --- Hakenkopf ------------------------------------------------------------
func _build_hook_heads() -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = 0.09
	mesh.height = 0.32
	mesh.radial_segments = 6
	mesh.rings = 1
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = _glow_mat(GuardianController.ROPE_COLOR, 2.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_heads.append(mi)


func _update_hook_heads() -> void:
	for i in guardian.hooks.size():
		var h := guardian.hooks[i]
		var head := _heads[i]
		head.visible = h.active and not guardian.first_person
		if not head.visible:
			continue
		var dir := h.visual_tip - guardian.global_position
		if dir.length() < 0.05:
			continue
		head.global_transform = Transform3D(_basis_along(dir.normalized()), h.visual_tip)
		var col := GuardianController.ROPE_COLOR_COMBAT if h.combat else GuardianController.ROPE_COLOR
		(head.material_override as StandardMaterial3D).albedo_color = col * 2.0


## Basis, deren Y-Achse entlang `dir` zeigt (Zylinder/Kegel ausrichten).
static func _basis_along(dir: Vector3) -> Basis:
	var x := dir.cross(Vector3.UP)
	if x.length() < 0.01:
		x = dir.cross(Vector3.RIGHT)
	x = x.normalized()
	return Basis(x, dir, x.cross(dir))


func _on_hook_latched(h: GrappleHook) -> void:
	var on_enemy := h.combat or GuardianController.hit_receiver_of(h.target) != null
	var col := GuardianController.ROPE_COLOR_COMBAT if h.combat else GuardianController.ROPE_COLOR
	burst(h.anchor_world(), col, 26 if on_enemy else 12, 9.0 if on_enemy else 5.0)
	flash(h.anchor_world(), col, 0.6 if on_enemy else 0.25, 0.12)
	sfx("hook_latch", -4.0 if on_enemy else -10.0, randf_range(0.9, 1.1) * (0.85 if on_enemy else 1.0))
	if not on_enemy:
		_movement_shift(h)
	if on_enemy and not _headless:
		guardian.add_fov_kick(4.0)
		guardian.add_camera_shake(0.06)


## Seil rastet an der Welt ein: Zug-Ring Richtung Anker, Speedline-Stoss, leichter FOV-Stoss.
func _movement_shift(h: GrappleHook) -> void:
	var to := h.anchor_world() - guardian.global_position
	if to.length() < 0.1:
		return
	shockwave(guardian.global_position + to.normalized() * 1.2, GuardianController.ROPE_COLOR, 1.6, to)
	_speed_pulse = maxf(_speed_pulse, 0.45)
	if not _headless:
		guardian.add_fov_kick(2.5)


## Ausklinken mit Schwung: Druckring in Flugrichtung, Nachbilder, kraeftiger FOV-Stoss.
func _on_rope_flung(vel: Vector3) -> void:
	var pos := guardian.global_position
	shockwave(pos - vel.normalized() * 0.8, GuardianController.ROPE_COLOR.lerp(Color.WHITE, 0.4), 2.4, vel)
	burst(pos, GuardianController.ROPE_COLOR, 12, 6.0)
	sfx("hook_fire", -8.0, 0.7)
	_speed_pulse = maxf(_speed_pulse, 0.7)
	_ghost_force = 0.3
	if not _headless:
		guardian.add_fov_kick(5.0)


## Perfekt getimtes Loslassen: goldener Doppelring, Funken, Mini-Zeitstopp, kraeftiger FOV-Stoss.
func _on_swing_perfect(q: float, vel: Vector3) -> void:
	var pos := guardian.global_position
	var dir := vel.normalized()
	shockwave(pos - dir * 0.6, CRIT_COLOR, 3.0 + 2.0 * q, vel)
	shockwave(pos - dir * 2.0, CRIT_COLOR.lerp(Color.WHITE, 0.5), 1.8 + q, vel)
	flash(pos, CRIT_COLOR, 1.2 + q, 0.25)
	burst(pos, CRIT_COLOR, 18 + int(12 * q), 9.0)
	sfx("hook_latch", -4.0, 1.4 + 0.3 * q)
	sfx("slash", -10.0, 0.6)
	hitstop(PERFECT_HITSTOP * q)
	_speed_pulse = 1.0
	_ghost_force = 0.6
	if not _headless:
		guardian.add_fov_kick(6.0 + 4.0 * q)
		guardian.add_camera_shake(0.1 + 0.1 * q)


## Windstoss: Druckluft-Wolke nach hinten, Ring, Nachbilder, Zisch-Sound.
func _on_air_dashed(vel: Vector3) -> void:
	var pos := guardian.global_position
	var dir := vel.normalized()
	dust(pos - dir * 0.8, 14, 12.0, 1.4, -dir)
	shockwave(pos - dir * 1.0, DASH_COLOR, 2.6, vel)
	burst(pos, DASH_COLOR, 10, 7.0)
	sfx("hook_fire", -5.0, 0.55)
	_speed_pulse = maxf(_speed_pulse, 0.85)
	_ghost_force = maxf(_ghost_force, 0.45)
	if not _headless:
		guardian.add_fov_kick(6.0)
		guardian.add_camera_shake(0.06)


# --- Sound ----------------------------------------------------------------
## Einmal-Sound (nicht positionell – alles passiert direkt am Spieler), raeumt sich selbst auf.
func sfx(sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = SFX[sound]
	p.volume_db = volume_db
	p.pitch_scale = pitch
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


func _build_wind() -> void:
	_wind = AudioStreamPlayer.new()
	_wind.stream = WIND  # Schleife per Import-Einstellung (wind_loop.wav.import: loop_mode Forward)
	_wind.volume_db = WIND_DB_MIN
	add_child(_wind)
	_wind.play()


# --- Speedlines + Spur ----------------------------------------------------
func _build_speed_lines() -> void:
	_speed_layer = CanvasLayer.new()
	_speed_layer.layer = 1
	add_child(_speed_layer)
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_mat = ShaderMaterial.new()
	_speed_mat.shader = SPEED_SHADER
	_speed_mat.set_shader_parameter("strength", 0.0)
	rect.material = _speed_mat
	_speed_layer.add_child(rect)


func _build_trail() -> void:
	_trail_mesh = ImmediateMesh.new()
	_trail = MeshInstance3D.new()
	_trail.mesh = _trail_mesh
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_mat = _glow_mat(Color.WHITE, 1.0)
	_trail_mat.vertex_color_use_as_albedo = true
	_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail.material_override = _trail_mat
	add_child(_trail)


## Band hinter dem Guardian: Punkte altern, Breite und Deckkraft nehmen nach hinten ab.
func _update_trail(delta: float, emit: bool) -> void:
	for p: Array in _trail_pts:
		p[1] += delta
	while not _trail_pts.is_empty() and _trail_pts[0][1] > TRAIL_TIME:
		_trail_pts.pop_front()
	if emit:
		_trail_pts.append([guardian.get_global_transform_interpolated().origin, 0.0])
		if _trail_pts.size() > TRAIL_POINTS:
			_trail_pts.pop_front()
	_trail_mesh.clear_surfaces()
	if _trail_pts.size() < 2:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var col := guardian.knife.trail_color if guardian.combat_hook() else Color(0.75, 0.92, 1.0)
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _trail_pts.size():
		var p: Vector3 = _trail_pts[i][0]
		var nxt: Vector3 = _trail_pts[mini(i + 1, _trail_pts.size() - 1)][0]
		var prv: Vector3 = _trail_pts[maxi(i - 1, 0)][0]
		var along := (nxt - prv).normalized()
		var side := along.cross(cam.global_position - p).normalized()
		var life := 1.0 - (_trail_pts[i][1] as float) / TRAIL_TIME
		var w := TRAIL_WIDTH * life
		# Nahe der Kamera ausblenden: die Spur liegt in der Verfolger-Kamera sonst quer im Bild.
		var a := 0.4 * life * life * smoothstep(4.0, 10.0, cam.global_position.distance_to(p))
		_trail_mesh.surface_set_color(Color(col, a))
		_trail_mesh.surface_add_vertex(p + side * w)
		_trail_mesh.surface_set_color(Color(col, a))
		_trail_mesh.surface_add_vertex(p - side * w)
	_trail_mesh.surface_end()


# --- Slash ----------------------------------------------------------------
func _on_slash_started(combo: int) -> void:
	var speed := guardian.knife.swing_speed()
	var k := clampf(speed / fx_speed_max, 0.0, 1.0)
	sfx("slash", lerpf(-8.0, 0.0, k), lerpf(1.15, 0.85, k) * randf_range(0.95, 1.05))
	var fwd := guardian.aim_forward()
	var arc := MeshInstance3D.new()
	arc.mesh = _arc_mesh
	arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = ARC_SHADER
	mat.set_shader_parameter("color", guardian.knife.trail_color)
	mat.set_shader_parameter("intensity", 1.2 + 1.5 * k)
	arc.material_override = mat
	# Am Guardian (ohne eigene Rotation) -> der Bogen fliegt im Anflug mit.
	guardian.add_child(arc)
	# Bogen liegt quer zum Blick (sonst sieht man ihn aus der Verfolger-Kamera nur als Linie):
	# lokale Y = zur Kamera, -Z = Bildschirm-oben, X = rechts. Je Combo gedreht/gespiegelt:
	# 0 Vorhand rechts -> links (schraeg), 1 Rueckhand links -> rechts, 2 Ueberkopf oben -> unten.
	var cb := guardian.camera.global_basis
	var b := Basis(cb.x, cb.z, -cb.y)
	match combo % 3:
		0: b = b * Basis(Vector3.UP, 0.4)
		1: b = b * Basis(Vector3.UP, -0.4) * Basis.from_scale(Vector3(-1, 1, 1))
		2: b = b * Basis(Vector3.UP, -PI * 0.5)
	var size := lerpf(1.6, 4.2, k)
	# Kreismitte unter den Guardian versetzen -> die Sichel laeuft auf Brust-/Schulterhoehe vor ihm durch.
	var center := b * Vector3.BACK * size * 0.7 + cb.z * 0.6 + Vector3.UP * 0.3
	if guardian.first_person:
		center = b * Vector3.BACK * size * 0.7 - cb.z * 1.8 + Vector3.UP * 0.5  # vor der Kamera
	arc.transform = Transform3D(b.scaled(Vector3.ONE * size), center)
	var dur := lerpf(0.2, 0.32, k)
	var tw := arc.create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("head", v), 0.0, 1.6, dur)
	tw.parallel().tween_method(func(v: float) -> void: mat.set_shader_parameter("fade", v), 1.0, 0.0, dur) \
			.set_delay(dur * 0.35)
	tw.tween_callback(arc.queue_free)


## Sichel im lokalen XZ-Raum um -Z (vorne), uv.x entlang des Bogens (rechts -> links),
## uv.y = innen 0 .. aussen 1. Die Enden laufen spitz zu.
func _build_arc_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev_in := Vector3.ZERO
	var prev_out := Vector3.ZERO
	for i in ARC_SEGMENTS + 1:
		var u := float(i) / ARC_SEGMENTS
		var ang := -ARC_SPAN * 0.5 + ARC_SPAN * u
		var dir := Vector3(-sin(ang), 0.0, -cos(ang))
		var taper := sin(PI * u)
		var p_out := dir
		var p_in := dir * lerpf(1.0, ARC_INNER, taper)
		if i > 0:
			var u0 := float(i - 1) / ARC_SEGMENTS
			_arc_vert(st, prev_in, Vector2(u0, 0))
			_arc_vert(st, prev_out, Vector2(u0, 1))
			_arc_vert(st, p_out, Vector2(u, 1))
			_arc_vert(st, prev_in, Vector2(u0, 0))
			_arc_vert(st, p_out, Vector2(u, 1))
			_arc_vert(st, p_in, Vector2(u, 0))
		prev_in = p_in
		prev_out = p_out
	return st.commit()


static func _arc_vert(st: SurfaceTool, p: Vector3, uv: Vector2) -> void:
	st.set_uv(uv)
	st.set_normal(Vector3.UP)
	st.add_vertex(p)


# --- Treffer --------------------------------------------------------------
func _on_hit(target: Node, _damage: float, info: Dictionary) -> void:
	var pos: Vector3 = info.get("hit_position", guardian.global_position)
	var col := guardian.knife.trail_color
	if info.get("pierce", false):
		burst(pos, col, 8, 5.0)  # Splash-Treffer an Nebenteilen: nur Funken
		return
	var k := clampf(float(info.get("speed", 0.0)) / fx_speed_max, 0.0, 1.0)
	if info.get("is_plunge", false):
		k = minf(k + 0.3, 1.0)
	var crit: bool = info.get("crit", false)
	if crit:
		k = maxf(k, 0.7)
		col = CRIT_COLOR
		burst(pos, CRIT_COLOR, 40, 18.0)
		shockwave(pos, CRIT_COLOR, RING_RADIUS.y * 1.6)
		sfx("hook_latch", 0.0, 1.4)
	sfx("hit_heavy" if k > 0.5 else "hit", lerpf(-4.0, 2.0, k), randf_range(0.92, 1.08))
	burst(pos, col, int(lerpf(14, 60, k)), lerpf(6.0, 16.0, k))
	burst(pos, Color.WHITE, int(lerpf(6, 24, k)), lerpf(8.0, 22.0, k))
	flash(pos, col.lerp(Color.WHITE, 0.4), lerpf(0.35, 1.0, k), lerpf(0.08, 0.14, k))
	if k >= cross_slash_from:
		cross_slash(pos, col, k)
	var kill := is_kill(target)
	shockwave(pos, col.lerp(Color.WHITE, 0.3), KILL_RING if kill else lerpf(RING_RADIUS.x, RING_RADIUS.y, k))
	if kill:
		burst(pos, col, 70, 20.0)
		flash(pos, Color.WHITE, 1.6, 0.2)
	if kill or crit or k >= IMPACT_FRAME_FROM:
		impact_frame()
	_speed_pulse = maxf(_speed_pulse, k * 0.5)
	if _headless:
		return  # Tests: keine Zeitlupe, keine Kamera-Wackler
	hitstop(KILL_HITSTOP if kill else lerpf(hitstop_min, hitstop_max, k))
	guardian.add_camera_shake(KILL_SHAKE if kill else lerpf(shake_min, shake_max, k))
	guardian.add_fov_kick(6.0 if kill else lerpf(1.0, 4.0, k))


## Treffer war der Todesstoss (Ziel tot bzw. ohne Leben)?
static func is_kill(target: Node) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if target.has_method("is_alive"):
		return not target.call("is_alive")
	var hp: Variant = target.get("hp")
	return hp != null and float(hp) <= 0.0


## Schockwellen-Ring: duenner Leuchtring quer zur Blickrichtung, reisst auf und blendet aus.
func shockwave(pos: Vector3, col: Color, radius: float, normal := Vector3.ZERO) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.92
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 6
	var mi := MeshInstance3D.new()
	mi.mesh = torus
	var mat := _glow_mat(col, 2.2)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# Ohne normal zur Kamera gedreht (Ring im Bild), sonst quer zu normal (z. B. flach am Boden).
	var cam := get_viewport().get_camera_3d()
	var to_cam := (cam.global_position - pos).normalized() if cam != null else Vector3.UP
	mi.global_transform = Transform3D(_basis_along(to_cam if normal == Vector3.ZERO else normal.normalized()), pos)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * radius, RING_TIME).from(Vector3.ONE * 0.2) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, RING_TIME).from(0.9)
	tw.tween_callback(mi.queue_free)


## Kurzer Treffer-Stopp: Zeit laeuft fuer `duration` Echtzeit-Sekunden fast still.
## Gemessen in Echtzeit, weil time_scale auch die Physik-Ticks verlangsamt.
func hitstop(duration: float) -> void:
	_hitstop_until = maxi(_hitstop_until, Time.get_ticks_msec() + int(duration * 1000.0))
	Engine.time_scale = HITSTOP_SCALE


func _tick_hitstop() -> void:
	if _hitstop_until > 0 and Time.get_ticks_msec() >= _hitstop_until:
		_hitstop_until = 0
		Engine.time_scale = 1.0


func _exit_tree() -> void:
	if _hitstop_until > 0:
		Engine.time_scale = 1.0


## Zwei gekreuzte Lichtstreifen quer zum Blick – der "Schnitt durch die Luft" bei Top-Tempo.
func cross_slash(pos: Vector3, col: Color, k: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var length := lerpf(2.5, 8.0, k)
	for a: float in [0.6, -0.9]:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(length, 0.035, 0.035)
		mi.mesh = box
		mi.material_override = _glow_mat(col.lerp(Color.WHITE, 0.5), 2.5)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_transform = Transform3D(cam.global_basis * Basis(Vector3.BACK, a), pos)
		var tw := mi.create_tween()
		tw.tween_property(mi, "scale", Vector3(1.0, 2.0, 2.0), 0.05).from(Vector3(0.2, 1.0, 1.0))
		tw.tween_property(mi, "scale", Vector3(1.15, 0.0, 0.0), 0.28).set_ease(Tween.EASE_IN)
		tw.tween_callback(mi.queue_free)


## Funken-Explosion (Einmal-Partikel, raeumt sich selbst auf).
func burst(pos: Vector3, col: Color, amount: int, speed: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = maxi(amount, 1)
	p.lifetime = 0.45
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -14, 0)
	p.damping_min = 2.0
	p.damping_max = 5.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var m := BoxMesh.new()
	m.size = Vector3(0.04, 0.22, 0.04)
	m.material = _glow_mat(col, 3.0)
	p.mesh = m
	p.particle_flag_align_y = true
	add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)


## Staub: ohne dir flacher Ring am Boden, sonst Wolke als Kegel entlang dir. Waechst und blendet aus.
func dust(pos: Vector3, amount: int, speed: float, size := 1.0, dir := Vector3.ZERO) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = maxi(amount, 1)
	p.lifetime = lerpf(0.6, 1.2, clampf(size - 1.0, 0.0, 1.0))
	# Flacher Ring: alle Richtungen, aber ohne Y-Anteil (flatness = 1)
	p.direction = Vector3.RIGHT if dir == Vector3.ZERO else dir
	p.spread = 180.0 if dir == Vector3.ZERO else 45.0
	p.flatness = 1.0 if dir == Vector3.ZERO else 0.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.25 * size
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, 1.5, 0)
	p.damping_min = speed * 1.2
	p.damping_max = speed * 2.0
	p.scale_amount_min = 0.6 * size
	p.scale_amount_max = 1.4 * size
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, DUST_COLOR)
	grad.set_color(1, Color(DUST_COLOR, 0.0))
	p.color_ramp = grad
	p.angle_max = 360.0
	p.mesh = _dust_mesh()
	add_child(p)
	# Ring-Wolken etwas anheben, damit die Puffs nicht halb im Boden stecken
	p.global_position = pos + (Vector3.UP * DUST_PUFF * 0.3 * size if dir == Vector3.ZERO else Vector3.ZERO)
	p.emitting = true
	p.finished.connect(p.queue_free)


## Weicher Staub-Puff: Billboard-Quad mit radialem Verlauf (einmal gebaut, von allen Wolken geteilt).
func _dust_mesh() -> QuadMesh:
	if _dust_quad != null:
		return _dust_quad
	var grad := Gradient.new()
	grad.set_color(0, Color.WHITE)
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	# Weicher Uebergang, wo der Puff in Boden/Wand schneidet
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = DUST_PUFF
	_dust_quad = QuadMesh.new()
	_dust_quad.size = Vector2.ONE * DUST_PUFF
	_dust_quad.material = mat
	return _dust_quad


# --- Slam -------------------------------------------------------------------
func _on_slam_started() -> void:
	sfx("hook_fire", -4.0, 0.6)
	_speed_pulse = maxf(_speed_pulse, 0.6)
	if not _headless:
		guardian.add_fov_kick(6.0)


## Aufschlag: Krater aus Rissen, Brocken-Ring, Staubpilz, Druckwellen am Boden und im Bild.
func _on_slammed(pos: Vector3, k: float) -> void:
	_was_floor = true  # kein zusaetzlicher Lande-Staub in diesem Frame
	_fall_speed = 0.0
	var radius := lerpf(guardian.slam_radius.x, guardian.slam_radius.y, k)
	var col := guardian.knife.trail_color
	cracks(pos, radius * 0.6, col)
	debris(pos + Vector3.UP * 0.3, Vector3.UP, int(lerpf(16, 44, k)), lerpf(9.0, 17.0, k), 65.0)
	dust(pos, int(lerpf(40, 110, k)), lerpf(10.0, 24.0, k), lerpf(2.0, 3.5, k))
	dust(pos, int(lerpf(12, 36, k)), lerpf(4.0, 9.0, k), lerpf(2.0, 3.0, k), Vector3.UP)
	shockwave(pos + Vector3.UP * 0.15, DUST_COLOR, radius, Vector3.UP)
	shockwave(pos + Vector3.UP * 1.0, col.lerp(Color.WHITE, 0.5), radius * 0.5)
	flash(pos + Vector3.UP * 0.5, col.lerp(Color.WHITE, 0.5), lerpf(0.8, 1.6, k), 0.15)
	sfx("land", 2.0, 0.7)
	sfx("hit_heavy", lerpf(-4.0, 2.0, k), 0.6)
	if k > 0.5:
		impact_frame()
	if _headless:
		return
	hitstop(lerpf(0.05, 0.13, k))
	guardian.add_camera_shake(lerpf(0.15, 0.4, k))
	guardian.add_fov_kick(lerpf(4.0, 9.0, k))


## Bodenrisse: gezackte Aeste vom Aufschlagpunkt (dunkler Riss + glimmender Kern), blenden aus.
func cracks(pos: Vector3, length: float, glow: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := randi_range(CRACK_BRANCHES.x, CRACK_BRANCHES.y)
	for i in n:
		var ang := TAU * (i + randf_range(-0.3, 0.3)) / n
		var pts := _crack_path(Vector2.from_angle(ang), length * randf_range(0.6, 1.0))
		_crack_strip(st, pts, CRACK_WIDTH, CRACK_COLOR, 0.02)
		if glow.a > 0.0:
			_crack_strip(st, pts, CRACK_WIDTH * 0.35, glow, 0.03)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var up := guardian.get_floor_normal() if guardian.is_on_floor() else Vector3.UP
	mi.global_transform = Transform3D(_basis_along(up), pos)
	var tw := mi.create_tween()
	tw.tween_interval(CRACK_LIFE)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.8)
	tw.tween_callback(mi.queue_free)


## Zickzack-Pfad eines Risses (2D, wird auf XZ gelegt), wird zur Spitze hin unruhiger.
static func _crack_path(dir: Vector2, length: float) -> PackedVector2Array:
	var pts := PackedVector2Array([dir * 0.3])
	var steps := 5
	for j in range(1, steps + 1):
		var side := dir.orthogonal() * randf_range(-0.25, 0.25) * length / steps * j * 0.6
		pts.append(dir * length * j / steps + side)
	return pts


## Ein Riss als Band aus Vierecken, Breite laeuft zur Spitze auf 0 aus (Ebene XZ, lift ueber dem Boden).
static func _crack_strip(st: SurfaceTool, pts: PackedVector2Array, width: float, col: Color, lift: float) -> void:
	for j in pts.size() - 1:
		var a := pts[j]
		var b := pts[j + 1]
		var side := (b - a).orthogonal().normalized()
		var wa := width * (1.0 - float(j) / (pts.size() - 1))
		var wb := width * (1.0 - float(j + 1) / (pts.size() - 1))
		var quad := [a + side * wa, a - side * wa, b - side * wb, b + side * wb]
		for idx: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.add_vertex(Vector3(quad[idx].x, lift, quad[idx].y))


# --- Impact-Frame -----------------------------------------------------------
func _build_impact_frame() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	_impact_rect = ColorRect.new()
	_impact_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_impact_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = IMPACT_SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_impact_rect.material = mat
	_impact_rect.visible = false
	layer.add_child(_impact_rect)


## Anime-Impact: Bild fuer einen Wimpernschlag invertiert (Echtzeit, unabhaengig vom Hit-Stop).
func impact_frame() -> void:
	# Kamera nah am Guardian (Blick von unten): kein Bild-Invertieren, das ist dort nur Reizueberflutung.
	if guardian.near_fade > 0.5:
		return
	var mat := _impact_rect.material as ShaderMaterial
	_impact_rect.visible = true
	mat.set_shader_parameter("amount", 0.85)
	var tw := _impact_rect.create_tween().set_ignore_time_scale(true)
	tw.tween_property(mat, "shader_parameter/amount", 0.0, IMPACT_FRAME_TIME).set_delay(IMPACT_FRAME_TIME * 0.5)
	tw.tween_callback(func() -> void: _impact_rect.visible = false)


## Kleine Gesteinsbrocken: fliegen entlang dir weg, trudeln und fallen mit Schwerkraft.
func debris(pos: Vector3, dir: Vector3, amount: int, speed: float, spread := 50.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = maxi(amount, 1)
	p.lifetime = 1.1
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -22, 0)
	p.angular_velocity_min = -540.0
	p.angular_velocity_max = 540.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(0.8, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var m := BoxMesh.new()
	m.size = Vector3(0.18, 0.13, 0.15)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = DEBRIS_COLOR
	mat.roughness = 1.0
	m.material = mat
	p.mesh = m
	add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)


## Kurzer Licht-Blitz (Kugel, waechst und blendet aus).
func flash(pos: Vector3, col: Color, radius: float, dur: float) -> void:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 12
	s.rings = 6
	mi.mesh = s
	var mat := _glow_mat(col, 1.6)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = pos
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * radius * 2.0, dur).from(Vector3.ONE * radius * 0.4)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, dur).from(0.55)
	tw.tween_callback(mi.queue_free)


## Unbeleuchtetes Leucht-Material (Alpha-Mischung: auch vor hellem Nebel sichtbar, Werte > 1 = Bloom).
static func _glow_mat(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col.r * energy, col.g * energy, col.b * energy, col.a)
	return m
