class_name HealthBar3D
extends MeshInstance3D
## Lebensbalken ueber einem Gegner (ersetzt die HP-Zahl). Billboard-Quad mit Shader:
## set_ratio() zieht den Fuellstand sofort ab, ein helles Segment zeigt den gerade
## verlorenen Schaden und laeuft kurz danach nach.

const SHADER := preload("res://assets/shaders/health_bar.gdshader")
## Wartezeit, bevor das Schadens-Segment nachlaeuft (s).
const LAG_DELAY := 0.35
## Nachlauf-Tempo (Anteil der Max-HP pro Sekunde).
const LAG_SPEED := 0.8

static var _material: ShaderMaterial

var _ratio := 1.0
var _lag := 1.0
var _lag_wait := 0.0


static func create(width: float, height: float) -> HealthBar3D:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	var bar := HealthBar3D.new()
	bar.name = "HealthBar"
	var quad := QuadMesh.new()
	quad.size = Vector2(width, height)
	bar.mesh = quad
	bar.material_override = _material
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Billboard dreht das Quad -> AABB grosszuegig, sonst wird es von der Seite gecullt.
	bar.extra_cull_margin = width
	return bar


func get_ratio() -> float:
	return _ratio


func set_ratio(r: float) -> void:
	r = clampf(r, 0.0, 1.0)
	if r >= _ratio:
		_lag = r  # Heilung/Respawn: kein Nachlauf-Segment
	else:
		_lag_wait = LAG_DELAY
	_ratio = r
	set_instance_shader_parameter("ratio", _ratio)
	set_instance_shader_parameter("lag", _lag)


func _process(delta: float) -> void:
	if _lag <= _ratio:
		return
	if _lag_wait > 0.0:
		_lag_wait -= delta
		return
	_lag = maxf(_lag - LAG_SPEED * delta, _ratio)
	set_instance_shader_parameter("lag", _lag)
