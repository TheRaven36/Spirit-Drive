class_name CreatureData
extends Resource
## Datenblatt einer Tierart des Oekosystems (reine Daten). Alle Arten liegen im FaunaCatalog
## (res://data/ecosystem/fauna_catalog.tres).
##   NEUTRAL      Pflanzenfresser/Kaefer ohne Spirit-Bezug: Alltags-/Garten-Material (Dung, Fell, Chitin).
##   PACK         Kleines spirit-gepraegtes Rudel mit GENAU einem Verhaltensprofil (behavior).
##   ALPHA        Grosses Jagd-Monster: jagt neutrale Tiere, hochwertiger Material-Loot.
##   SPIRIT_BOSS  Hauptboss mit abgespaltener Spirit-Essenz ("Muttertier" seines Spirits).
##   FLYER        Luft-Add: bewegt sich frei im Luftraum (Profil DIVE oder AIR_RANGED), riskantes Grapple-Ziel.

enum Kind { NEUTRAL, PACK, ALPHA, SPIRIT_BOSS, FLYER }
## Profil eines Klein-Tiers. PACK: Fernkampf mit Momentum-Stoerung, Wandklammern, defensives Eingreifen.
## FLYER: Sturzflug aus der Hoehe (DIVE) oder Stoer-Beschuss aus der Luft (AIR_RANGED).
enum Behavior { NONE, RANGED, WALL_CLING, DEFENSIVE, DIVE, AIR_RANGED }
## Telegraph beim Verstaerkung-Rufen: Schrei oder meditatives In-sich-Gehen (beides mit Aura).
enum CallStyle { ROAR, MEDITATE }

@export var id: StringName
@export var display_name := ""
@export var kind := Kind.NEUTRAL
## Spirit-Element (PACK/ALPHA/SPIRIT_BOSS): Saeule, Signalfarbe, Aura.
@export var element: SpiritData.Element = SpiritData.Element.FIRE
@export var max_hp := 30.0
@export var color := Color.WHITE
## Regionen, in denen die Art lebt (WorldSectorData.Region).
@export var regions: Array[int] = []
## Material beim Erlegen durch Spieler/Spirit (je Eintrag ein LootPickup).
@export var loot: PackedStringArray = []

@export_group("Gruppe / Population")
## Gruppengroesse (min, max) beim Spawnen.
@export var group_size := Vector2i(2, 4)
## Population in der Welt: sinkt beim Erlegen, waechst je Spieltag nach, faellt nie unter population_min
## (die Art bleibt Teil der Welt, auch nach dem Boss-Sieg).
@export var population_max := 12.0
@export var population_min := 2.0
@export var regrowth_per_day := 6.0

@export_group("Klein-Tier")
@export var behavior := Behavior.NONE
@export var body_size := 0.8
@export var move_speed := 6.0
@export var attack_damage := 3.0
## Neutral: hinterlaesst alle drop_interval Sekunden drop_item (z. B. Dung), hoechstens MAX_DROPS.
@export var drop_item := ""
@export var drop_interval := 0.0

@export_group("Gross-Monster")
@export var size_scale := 1.0
## Brechbare Ruestungszonen: Koerperteil (TrainingGiant.PARTS) -> Ruestungspunkte.
@export var armor_zones := {}
@export var call_style := CallStyle.ROAR
## Art der gerufenen Adds (PACK-ID).
@export var add_species: StringName
@export var adds_per_call := 2
## Hoechstens so viele Rudel-Tiere gleichzeitig im Raum (inkl. der ohnehin vorhandenen).
@export var max_adds_in_room := 6
@export var call_cooldown := 18.0
## Dauer des Telegraphen (Aura blueht auf) – in diesem Fenster ist der Ruf unterbrechbar.
@export var call_channel_time := 1.8
## Sektoren, in denen ein Alpha lebt bzw. der Boss zuhause ist (erster Eintrag).
@export var home_sectors: Array[StringName] = []

@export_group("Spirit-Boss")
## Reihenfolge der Freischaltung (1-9). Boss n braucht den Sieg ueber Boss n-1.
@export var boss_order := 0
## Zusaetzlich noetiger Hauptauftrag (QuestLog-ID), leer = keiner.
@export var unlock_quest := ""


func is_big() -> bool:
	return kind == Kind.ALPHA or kind == Kind.SPIRIT_BOSS


func element_color() -> Color:
	return SpiritLibrary.get_spirit(element).theme_color


func lives_in(region: int) -> bool:
	return regions.has(region)
