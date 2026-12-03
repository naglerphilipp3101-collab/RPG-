class_name RuestungsKlasse
extends RefCounted
## Rüstungsklasse nach getragenem Gewicht (Konzept 12.11.): bis 12 kg leicht (Ausweichrolle),
## bis 22 kg mittel (kürzerer Ausweichschritt), darüber schwer (kleiner Seitschritt).
## Zählt Kopf, Brust, Hände, Beine, Füße und Schild. Wirkt im Kampf noch nicht, nur Anzeige.

const SLOTS := ["head", "chest", "hands", "legs", "feet", "shield"]
const LEICHT_BIS := 12.0
const MITTEL_BIS := 22.0


static func gewicht(player) -> float:
	var summe := 0.0
	for s in SLOTS:
		if player.equipment.has(s):
			summe += float(Game.item(player.equipment[s]["id"]).get("weight", 0.0))
	return summe


static func klasse(player) -> String:
	var g := gewicht(player)
	if g <= LEICHT_BIS:
		return "leicht"
	return "mittel" if g <= MITTEL_BIS else "schwer"


static func text(player) -> String:
	return "%s (%.1f kg)" % [klasse(player), gewicht(player)]


static func beschreibung(k: String) -> String:
	return {"leicht": "Ausweichrolle", "mittel": "kürzerer Ausweichschritt", "schwer": "kleiner Seitschritt"}.get(k, "")
