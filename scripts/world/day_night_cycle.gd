class_name DayNightCycle
extends Node
## Tag-/Nacht-Uhr + Wetter (Welt-Zustand, ein Knoten in world.tscn, kein Singleton).
## Zeit in Tagen (days, 0.5 = Mittag des ersten Tages). Phasen DAWN/DAY/DUSK/NIGHT nach Stunde,
## Wetter wird zu jedem neuen Tag reproduzierbar aus weather_seed gewuerfelt.
## Wirkung: Sonne (Hoehe, Licht, Farbe), Himmel (sky.gdshader: Verlauf, Wolken je Wetter) + Nebel
##   (Nacht dunkel mit Mond-Ambient, Morgen-/Abendrot warm), Regen –
##   und monster_modifiers() als Abfrage fuer
##   Monster-Auftauchen/-Verhalten in den Sektoren (Spawn-Rate, Aggression, Sichtweite).
## ticked(days) treibt zeitabhaengige Systeme (Garten: Aussenwelt-Zeit).

signal ticked(days: float)
signal phase_changed(phase: Phase)
signal weather_changed(weather: Weather)

enum Phase { DAWN, DAY, DUSK, NIGHT }
enum Weather { CLEAR, CLOUDY, FOG, RAIN, STORM }

const PHASE_NAMES := ["Morgengrauen", "Tag", "Abenddaemmerung", "Nacht"]
const WEATHER_NAMES := ["Klar", "Bewoelkt", "Nebel", "Regen", "Sturm"]
## Beginn (Stunde) von DAWN, DAY, DUSK, NIGHT.
const PHASE_START := [5.0, 7.0, 18.0, 20.0]
const WEATHER_WEIGHTS := [5.0, 3.0, 2.0, 2.0, 1.0]
const WEATHER_FOG := [0.00022, 0.0004, 0.006, 0.0018, 0.0026]
const WEATHER_LIGHT := [1.0, 0.75, 0.6, 0.55, 0.4]
## Monster-Faktoren je Phase und Wetter (multipliziert): spawn, aggression, sight.
const MONSTER_PHASE := [
	{"spawn": 1.2, "aggression": 1.1, "sight": 0.85},
	{"spawn": 1.0, "aggression": 1.0, "sight": 1.0},
	{"spawn": 1.2, "aggression": 1.1, "sight": 0.85},
	{"spawn": 1.6, "aggression": 1.3, "sight": 0.6},
]
const MONSTER_WEATHER := [
	{"spawn": 1.0, "aggression": 1.0, "sight": 1.0},
	{"spawn": 1.0, "aggression": 1.0, "sight": 0.9},
	{"spawn": 1.1, "aggression": 1.0, "sight": 0.5},
	{"spawn": 1.2, "aggression": 1.0, "sight": 0.8},
	{"spawn": 1.3, "aggression": 1.25, "sight": 0.7},
]
const NIGHT_ENERGY := 0.18
const MOON_COLOR := Color(0.55, 0.65, 1.0)
const SUN_COLOR := Color(1.0, 0.95, 0.85)
const NIGHT_SKY := Color(0.05, 0.08, 0.18)
## Nachts verschwimmt die Welt in dunklem Blau statt in hellem Tagesnebel.
const NIGHT_FOG := Color(0.1, 0.13, 0.21)
const NIGHT_HORIZON := Color(0.14, 0.18, 0.32)
## Morgen-/Abendrot: Horizont, Nebel und Sonne faerben sich warm, solange die Sonne tief steht.
const DUSK_TINT := Color(1.0, 0.48, 0.22)
## Sonnenhoehe (sin), bis zu der das Abendrot wirkt.
const DUSK_WIDTH := 0.35
## Zenit in der Daemmerung: violett ueber dem gluehenden Horizont.
const DUSK_SKY := Color(0.24, 0.17, 0.32)
## Der Himmel vernebelt wie Gelaende in dieser Entfernung (m): klar -> Wolken sichtbar,
## Nebelwetter -> Himmel so dicht wie die ferne Welt (keine helleren Silhouetten vor dunklem Himmel).
const SKY_FOG_DISTANCE := 600.0
## Wolkendecke je Wetter (0 = klar, 1 = geschlossen).
const WEATHER_CLOUDS := [0.4, 0.62, 0.55, 0.78, 0.9]
## Wolkenzug pro Spieltag (Verschiebung in Wolken-Koordinaten).
const CLOUD_DRIFT := Vector2(6.0, 2.0)
## Regen-Partikel: Anteil der Tropfen je Wetter (0 = trocken).
const WEATHER_RAIN := [0.0, 0.0, 0.0, 0.6, 1.0]
## Groesster Sonnen-Neigungswinkel (rad) mittags.
const SUN_MAX_PITCH := 1.3

## Echtzeit-Sekunden pro Spieltag (Standard 24 min -> 1 Spielstunde = 1 min).
@export var day_length_sec := 1440.0
@export var start_hour := 7.0
@export var weather_seed := 1
@export var sun_path: NodePath
@export var environment_path: NodePath
## Regen-Emitter (GPUParticles3D, folgt dem Guardian); leer = kein sichtbarer Regen.
@export var rain_path: NodePath

var days := 0.0
var phase := Phase.DAY
var weather := Weather.CLEAR

var _sun: DirectionalLight3D
var _env: Environment
var _sky_day := Color.WHITE
var _horizon_day := Color.WHITE
var _fog_day := Color.WHITE
var _rain: GPUParticles3D


func _ready() -> void:
	days = start_hour / 24.0
	phase = phase_at(hour())
	weather = weather_for_day(day_index())
	_sun = get_node_or_null(sun_path) as DirectionalLight3D
	var we := get_node_or_null(environment_path) as WorldEnvironment
	_env = we.environment if we != null else null
	if _sky_material() != null:
		_sky_day = _sky_material().get_shader_parameter(&"top_color")
		_horizon_day = _sky_material().get_shader_parameter(&"horizon_color")
	if _env != null:
		_fog_day = _env.fog_light_color
	_rain = get_node_or_null(rain_path) as GPUParticles3D


func _process(delta: float) -> void:
	advance(delta / day_length_sec)
	_apply_visuals()


## Zeit vorspulen (auch fuer Tests/Schlafen): Phasen- und Wetterwechsel inklusive.
func advance(d: float) -> void:
	var prev_day := day_index()
	days += d
	ticked.emit(d)
	var p := phase_at(hour())
	if p != phase:
		phase = p
		phase_changed.emit(phase)
	if day_index() != prev_day:
		var w := weather_for_day(day_index())
		if w != weather:
			weather = w
			weather_changed.emit(weather)


func hour() -> float:
	return fposmod(days, 1.0) * 24.0


func day_index() -> int:
	return floori(days)


func is_night() -> bool:
	return phase == Phase.NIGHT


static func phase_at(h: float) -> Phase:
	if h >= PHASE_START[Phase.NIGHT] or h < PHASE_START[Phase.DAWN]:
		return Phase.NIGHT
	if h >= PHASE_START[Phase.DUSK]:
		return Phase.DUSK
	return Phase.DAY if h >= PHASE_START[Phase.DAY] else Phase.DAWN


func weather_for_day(day: int) -> Weather:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(weather_seed * 1000 + day)
	return rng.rand_weighted(PackedFloat32Array(WEATHER_WEIGHTS)) as Weather


## Sonnenhoehe -1 (Mitternacht) .. 1 (Mittag); 0 um 6 und 18 Uhr.
func sun_elevation() -> float:
	return sin((hour() - 6.0) / 12.0 * PI)


## 0 = Nacht, 1 = voller Tag, weicher Uebergang in der Daemmerung.
func daylight() -> float:
	return smoothstep(-0.15, 0.25, sun_elevation())


func monster_modifiers() -> Dictionary:
	var out := {}
	for k: String in MONSTER_PHASE[phase]:
		out[k] = MONSTER_PHASE[phase][k] * MONSTER_WEATHER[weather][k]
	return out


func time_text() -> String:
	var minutes := roundi(hour() * 60.0) % (24 * 60)
	return "Tag %d · %02d:%02d · %s" % [day_index() + 1, minutes / 60, minutes % 60, WEATHER_NAMES[weather]]


# --- Darstellung --------------------------------------------------------------
func _apply_visuals() -> void:
	var light := daylight()
	var dusk := dusk_glow()
	if _sun != null:
		# Nachts steht derselbe Licht-Node als Mond flach am Himmel.
		_sun.rotation.x = -maxf(absf(sun_elevation()), 0.15) * SUN_MAX_PITCH
		_sun.rotation.y = 0.6 + (hour() - 12.0) / 24.0 * PI
		_sun.light_energy = lerpf(NIGHT_ENERGY, 1.0, light) * WEATHER_LIGHT[weather]
		_sun.light_color = MOON_COLOR.lerp(SUN_COLOR, light).lerp(DUSK_TINT, dusk * light * 0.6)
	if _env != null:
		_env.fog_density = WEATHER_FOG[weather]
		_env.fog_sky_affect = 1.0 - exp(-_env.fog_density * SKY_FOG_DISTANCE)
		# Der Nachthimmel ist fast schwarz: nachts kommt das Umgebungslicht aus ambient_light_color
		# (Mondblau der Szene), tags aus dem Himmel.
		_env.ambient_light_sky_contribution = light
		_env.fog_light_color = NIGHT_FOG.lerp(_fog_day, light).lerp(DUSK_TINT * 0.8, dusk * 0.35)
	if _sky_material() != null:
		var sky := _sky_material()
		sky.set_shader_parameter(&"top_color", NIGHT_SKY.lerp(_sky_day, light).lerp(DUSK_SKY, dusk * 0.5))
		sky.set_shader_parameter(&"horizon_color",
				NIGHT_HORIZON.lerp(_horizon_day, light).lerp(DUSK_TINT, dusk * 0.75))
		sky.set_shader_parameter(&"cloud_cover", WEATHER_CLOUDS[weather])
		sky.set_shader_parameter(&"cloud_offset", CLOUD_DRIFT * days)
	if _rain != null:
		_rain.emitting = WEATHER_RAIN[weather] > 0.0
		_rain.amount_ratio = WEATHER_RAIN[weather]


## 1 = Sonne genau am Horizont (Morgen-/Abendrot), 0 = hoch am Himmel oder tief in der Nacht.
func dusk_glow() -> float:
	return clampf(1.0 - absf(sun_elevation()) / DUSK_WIDTH, 0.0, 1.0)


func _sky_material() -> ShaderMaterial:
	if _env == null or _env.sky == null:
		return null
	return _env.sky.sky_material as ShaderMaterial
