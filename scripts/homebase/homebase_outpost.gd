class_name HomebaseOutpost
extends Node3D
## Homebase-Vorposten (26 x 26 x 10 m, Tor auf -Z): wiederverwendbares Camp-Prefab der Aussenlager.
## Dasselbe Skript traegt das HQ-Sanctuary (scenes/homebase_sanctuary.tscn): dort hat jede Station ihr
## eigenes Areal im zerstoerten Expeditionslager (Geometrie: sanctuary_ruins.gd, Verteidigung: camp_defense.gd).
## SafeZone (Gruppe "safe_zone"): Feld-Spirits bleiben hier in FOLLOW_PROTECT.
## Vier Stationen: Spirit-Altar (Mitte), Lagertruhe, Schmied, Haendler – alle InteractionStation.


func stations() -> Array[InteractionStation]:
	var out: Array[InteractionStation] = []
	for c in get_children():
		if c is InteractionStation:
			out.append(c)
	return out
