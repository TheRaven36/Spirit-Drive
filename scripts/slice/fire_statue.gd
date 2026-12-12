class_name FireStatue
extends InteractionStation
## Statue des Feuer-Spirits – Landmark und Hoehepunkt des ersten Areals.
## Ruhend: dunkle Silhouette, Glut in der Schale pulsiert warm (Blickfang schon vom Startpunkt).
## [F] in Reichweite: Statue erwacht (Licht-/Partikel-Impuls) und schaltet den Feuer-Spirit-Begleiter
## (FireSpiritCompanion unter dem Guardian) dauerhaft frei. Kein Fenster.

signal activated
signal notice(text: String)

const STONE := Color("#2f343c")
const FIRE := Color("#f97316")
const GOLD := Color("#facc15")
const DORMANT_ENERGY := 6.0
const ACTIVE_ENERGY := 22.0
const DORMANT_RANGE := 18.0
const ACTIVE_RANGE := 34.0
const PULSE_SPEED := 1.6
const BOWL_HEIGHT := 15.5
const AWAKE_TIME := 1.2
## Glut-Halo um die Schale: Billboard ohne Nebel – die Landmark liest sich auch aus 120 m.
const HALO_SIZE := 14.0
const HALO_ALPHA_DORMANT := 0.5
const HALO_ALPHA_ACTIVE := 0.75

var is_active := false

var _flame_mat: StandardMaterial3D
var _flame: MeshInstance3D
var _light: OmniLight3D
var _embers: CPUParticles3D
var _halo_mat: StandardMaterial3D
var _t := 0.0


func _ready() -> void:
	super._ready()
	_prompt.text = "[F] Statue erwecken"
	_prompt.position.y = 4.0
	_build_statue()


## Robe, erhobene Arme, Glut-Schale ueber dem Kopf – klare Silhouette aus wenigen Formen.
func _build_statue() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	_block(body, BoxMesh.new(), Vector3(6, 2, 6), Vector3(0, 1, 0))
	_block(body, BoxMesh.new(), Vector3(4.5, 1, 4.5), Vector3(0, 2.5, 0))
	var robe := CylinderMesh.new()
	robe.top_radius = 0.9
	robe.bottom_radius = 2.0
	_block(body, robe, Vector3(1, 7, 1), Vector3(0, 6.5, 0))
	_block(body, SphereMesh.new(), Vector3(1.4, 1.6, 1.4), Vector3(0, 10.8, 0))
	for sx in [-1.0, 1.0]:
		_block(body, BoxMesh.new(), Vector3(0.6, 4.5, 0.6), Vector3(1.5 * sx, 12.0, 0), Vector3(0, 0, -0.45 * sx))
	var bowl := CylinderMesh.new()
	bowl.top_radius = 1.6
	bowl.bottom_radius = 0.8
	_block(body, bowl, Vector3(1, 0.8, 1), Vector3(0, 14.6, 0))
	_build_flame()


func _block(body: StaticBody3D, mesh: PrimitiveMesh, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = STONE
	mat.roughness = 0.9
	mat.rim_enabled = true
	mat.rim = 0.4
	mesh.material = mat
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	m.rotation = rot
	if mesh is BoxMesh:
		(mesh as BoxMesh).size = size
	else:
		m.scale = size
	add_child(m)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size if mesh is BoxMesh else Vector3(size.x * 2.0, size.y, size.z * 2.0) * 0.8
	col.shape = box
	col.position = pos
	col.rotation = rot
	body.add_child(col)


func _build_flame() -> void:
	_flame_mat = StandardMaterial3D.new()
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat.albedo_color = GOLD
	_flame_mat.emission_enabled = true
	_flame_mat.emission = FIRE
	_flame_mat.emission_energy_multiplier = 3.0
	var cone := PrismMesh.new()
	cone.size = Vector3(1.6, 2.2, 1.6)
	cone.material = _flame_mat
	_flame = MeshInstance3D.new()
	_flame.mesh = cone
	_flame.position.y = BOWL_HEIGHT + 0.6
	_flame.scale = Vector3.ONE * 0.5
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flame)
	_light = OmniLight3D.new()
	_light.light_color = FIRE
	_light.position.y = BOWL_HEIGHT + 1.5
	_light.omni_range = DORMANT_RANGE
	_light.light_energy = DORMANT_ENERGY
	add_child(_light)
	_embers = CPUParticles3D.new()
	var dot := SphereMesh.new()
	dot.radius = 0.08
	dot.height = 0.16
	dot.material = _flame_mat
	_embers.mesh = dot
	_embers.position.y = BOWL_HEIGHT + 0.4
	_embers.amount = 24
	_embers.lifetime = 2.0
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_embers.emission_sphere_radius = 0.8
	_embers.direction = Vector3.UP
	_embers.spread = 20.0
	_embers.gravity = Vector3(0, 1.0, 0)
	_embers.initial_velocity_min = 0.5
	_embers.initial_velocity_max = 1.5
	add_child(_embers)
	_build_halo()


func _build_halo() -> void:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	_halo_mat = StandardMaterial3D.new()
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo_mat.disable_fog = true
	_halo_mat.albedo_texture = tex
	_halo_mat.albedo_color = Color(FIRE, HALO_ALPHA_DORMANT)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * HALO_SIZE
	quad.material = _halo_mat
	var halo := MeshInstance3D.new()
	halo.mesh = quad
	halo.position.y = BOWL_HEIGHT + 1.2
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)


## [F]: statt eines Fensters direkt erwecken.
func open() -> void:
	if guardian == null or is_active:
		return
	var companion := guardian.get_node_or_null("FireSpirit") as FireSpiritCompanion
	if companion:
		companion.unlock()
	set_active(true, true)
	notice.emit("Der Feuer-Spirit schliesst sich dir an  –  Klinge entflammt, [%s] Glut-Burst"
			% MinimalHUD.key_text("spirit_burst"))
	activated.emit()


## Aktiver Zustand (auch beim Laden eines Spielstands, dann ohne Impuls).
func set_active(on: bool, burst := false) -> void:
	is_active = on
	_prompt.visible = false
	set_deferred("monitoring", not on)  # erweckt = keine Interaktion mehr
	if not on:
		return
	_embers.amount = 64
	_embers.initial_velocity_max = 4.0
	var tw := create_tween().set_parallel()
	var t := AWAKE_TIME if burst else 0.01
	tw.tween_property(_flame, "scale", Vector3(1.4, 2.0, 1.4), t).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_light, "omni_range", ACTIVE_RANGE, t)
	if burst:
		_light.light_energy = ACTIVE_ENERGY * 3.0  # Licht-Impuls, faellt in _process zurueck


func _process(delta: float) -> void:
	_t += delta
	var pulse := 0.5 + 0.5 * sin(_t * PULSE_SPEED * TAU * 0.5)
	var goal := (ACTIVE_ENERGY if is_active else DORMANT_ENERGY) * (0.8 + 0.4 * pulse)
	_light.light_energy = lerpf(_light.light_energy, goal, 1.0 - exp(-3.0 * delta))
	_flame_mat.emission_energy_multiplier = (6.0 if is_active else 2.0) * (0.8 + 0.4 * pulse)
	_halo_mat.albedo_color.a = (HALO_ALPHA_ACTIVE if is_active else HALO_ALPHA_DORMANT) * (0.7 + 0.3 * pulse)
