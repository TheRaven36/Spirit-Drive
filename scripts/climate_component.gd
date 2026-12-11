class_name ClimateComponent
extends Node
## Klima eines Guardians (Komponente, Kind "Climate" am Spieler – pro Spieler eine Instanz, Coop-ready).
##
## Temperatur = Grundwert der Region (aktueller Sektor) + Tageszeit (Sonnenhoehe) + Wetter.
## Konter: SafeZone (Lager/Homebase) = angenehm; Feld-Spirit Wasser kuehlt bei Hitze,
## Feuer waermt bei Kaelte (jeweils spirit_buffer Grad).
##
## Hitze (>= heat_threshold): Stufe 1 = langsamer HP-Verlust, nach heat_severe_time Stufe 2 = deutlich mehr.
##   Hitze toetet nicht (Untergrenze 1 HP) – es gibt noch keinen Tod/Respawn-Ablauf.
## Kaelte (<= cold_threshold): Stufe 1..3, alle cold_step_time eine Stufe mehr. movement_factor()
##   bremst Lauf-Tempo und Seil-Winde des Guardians stufenweise.
## Ausserhalb von Hitze/Kaelte baut sich die Exposition doppelt so schnell wieder ab.

signal stages_changed(heat_stage: int, cold_stage: int)

const REGION := WorldSectorData.Region
## Grundtemperatur je Region (°C). Unbekannter Sektor (z. B. Hoehlen-Arena) = comfort.
const REGION_TEMP := {
	REGION.HEADQUARTERS: 18.0, REGION.STEM: 16.0, REGION.CENTER: 18.0,
	REGION.LOOP_NATURE: 17.0, REGION.LOOP_SWAMP: 22.0, REGION.LOOP_MOUNTAIN: 2.0,
	REGION.LOOP_DESERT: 34.0, REGION.HARDCORE_FIRE: 48.0, REGION.HARDCORE_ICE: -18.0,
}
## Wetter-Versatz (°C) in DayNightCycle.Weather-Reihenfolge: Klar, Bewoelkt, Nebel, Regen, Sturm.
const WEATHER_OFFSET := [2.0, -1.0, -2.0, -4.0, -6.0]
## Mittag +DAY_SWING, Mitternacht -DAY_SWING.
const DAY_SWING := 8.0
## HP pro Sekunde je Hitze-Stufe 0/1/2.
const HEAT_DRAIN := [0.0, 0.5, 3.0]
## Tempo-Faktor je Kaelte-Stufe 0..3.
const COLD_FACTORS := [1.0, 0.85, 0.7, 0.55]
const HEAT_MIN_HP := 1.0
const RECOVERY_RATE := 2.0

@export var guardian_path := NodePath("..")
@export var world_map_path: NodePath
@export var cycle_path: NodePath
@export var comfort := 20.0
@export var heat_threshold := 38.0
@export var cold_threshold := 0.0
@export var heat_severe_time := 20.0
@export var cold_step_time := 20.0
@export var spirit_buffer := 12.0

var temperature := 20.0
var heat_exposure := 0.0
var cold_exposure := 0.0
var heat_stage := 0
var cold_stage := 0

var _guardian: GuardianController
var _map: WorldMapManager
var _cycle: DayNightCycle


func _ready() -> void:
	_guardian = get_node_or_null(guardian_path) as GuardianController
	_map = get_node_or_null(world_map_path) as WorldMapManager
	_cycle = get_node_or_null(cycle_path) as DayNightCycle
	temperature = comfort


func _physics_process(delta: float) -> void:
	step(effective_temperature(), delta)


## Umgebung ohne Konter: Region + Tageszeit + Wetter.
func ambient_temperature() -> float:
	var t := region_temperature()
	if _cycle:
		t += DAY_SWING * _cycle.sun_elevation() + WEATHER_OFFSET[_cycle.weather]
	return t


func region_temperature() -> float:
	if _map == null or _guardian == null or _map.map == null:
		return comfort
	var data := _map.map.sector(_map.current_sector(_guardian))
	return REGION_TEMP.get(data.region, comfort) + data.temperature_offset if data else comfort


## Gefuehlte Temperatur: SafeZone = comfort, passender Feld-Spirit puffert.
func effective_temperature() -> float:
	if _guardian and _map and _map.is_in_safe_zone(_guardian):
		return comfort
	return buffered(ambient_temperature())


func buffered(t: float) -> float:
	var s := _field_element()
	if t > comfort and s == SpiritData.Element.WATER:
		return maxf(t - spirit_buffer, comfort)
	if t < comfort and s == SpiritData.Element.FIRE:
		return minf(t + spirit_buffer, comfort)
	return t


func _field_element() -> int:
	var roster := _guardian.spirit_roster if _guardian else null
	var s := roster.field_spirit() if roster else null
	return s.element if s else -1


## Ein Zeitschritt bei Temperatur `t`: Exposition, Stufen, Hitze-Schaden.
func step(t: float, delta: float) -> void:
	temperature = t
	heat_exposure = _expose(heat_exposure, t >= heat_threshold, delta)
	cold_exposure = _expose(cold_exposure, t <= cold_threshold, delta)
	var hs := 0 if t < heat_threshold else (2 if heat_exposure >= heat_severe_time else 1)
	var cs := 0 if t > cold_threshold else mini(1 + floori(cold_exposure / cold_step_time), COLD_FACTORS.size() - 1)
	if hs != heat_stage or cs != cold_stage:
		heat_stage = hs
		cold_stage = cs
		stages_changed.emit(hs, cs)
	_drain(delta)


func _expose(value: float, active: bool, delta: float) -> float:
	return value + delta if active else maxf(value - delta * RECOVERY_RATE, 0.0)


func _drain(delta: float) -> void:
	var hc := _guardian.health if _guardian else null
	if hc == null or heat_stage == 0:
		return
	hc.take_damage(minf(HEAT_DRAIN[heat_stage] * delta, hc.hp - HEAT_MIN_HP))


## Bremsfaktor fuer Lauf-Tempo und Seil-Winde (1.0 = keine Kaelte).
func movement_factor() -> float:
	return COLD_FACTORS[cold_stage]


func status_text() -> String:
	if heat_stage > 0:
		return "Hitze %s  %d°" % ["I".repeat(heat_stage), roundi(temperature)]
	if cold_stage > 0:
		return "Kaelte %s  %d°" % ["I".repeat(cold_stage), roundi(temperature)]
	return ""
