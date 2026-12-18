extends Node
## Globale Spieldaten (aus data/*.json), Hilfsfunktionen und Tastenbelegung.

## Berufe gehen von Skill 0 bis 300; alle 50 Punkte kommt ein Tier dazu, Aufspüren 25 Punkte später.
const MAX_PROFESSION_LEVEL := 300
const SKILL_PER_TIER := 50
const TRACK_OFFSET := 25
const TIER_NAMES := ["I", "II", "III", "IV", "V", "VI"]
const TIER_COLORS := [
	Color(0.65, 0.65, 0.65),
	Color(0.4, 0.78, 0.4),
	Color(0.35, 0.6, 1.0),
	Color(0.7, 0.45, 0.95),
	Color(1.0, 0.62, 0.2),
	Color(0.92, 0.25, 0.3),
]
## Charakterlevel und Attribute (Werte in data/attributes.json)
const MAX_CHAR_LEVEL := 100
const DEATH_XP_LOSS := 0.2 # Anteil der Erfahrung im aktuellen Level, der beim Tod verloren geht
## Tag/Nacht: Länge eines ganzen Tages in Sekunden Spielzeit, Startzeit eines neuen Spiels
const DAY_LENGTH := 2880.0
const START_HOUR := 10.0

## Anzeigenamen der Ausrüstungswerte; Prozentwerte werden als % dargestellt.
const STAT_NAMES := {
	"damage": "Schaden", "damage_pct": "Schaden", "crit": "Kritische Trefferchance", "bleed": "Blutungschance",
	"heavy": "Schwerer Angriff", "block": "Blockstärke", "armor": "Rüstung", "health": "Leben",
	"power": "Abbaukraft", "gather": "Abbaukraft",
	"attack_speed": "Angriffstempo", "cooldown_pct": "kürzere Abklingzeiten", "stamina_regen_pct": "Ausdauer-Regeneration",
	"damage_reduction": "Schadensreduktion", "move_speed_pct": "Laufgeschwindigkeit", "block_pct": "weniger Blockkosten",
	"dodge_cost_pct": "weniger Ausweichkosten", "reload_pct": "schneller Nachladen/Spannen", "crit_damage": "Kritischer Schaden",
	"stagger_immune": "Kein Taumeln", "lifesteal": "Lebensraub", "armor_pct": "Rüstung", "heavy_cost_pct": "weniger Kosten schwerer Angriff",
}
const PERCENT_STATS := ["damage_pct", "crit", "bleed", "heavy", "gather", "attack_speed", "cooldown_pct",
	"stamina_regen_pct", "damage_reduction", "move_speed_pct", "block_pct", "dodge_cost_pct", "reload_pct", "crit_damage",
	"lifesteal", "armor_pct", "heavy_cost_pct"]
const SLOT_NAMES := {
	"weapon": "Waffe", "weapon2": "Zweitwaffe", "weapon3": "Drittwaffe", "shield": "Schild", "head": "Kopf", "chest": "Brust", "legs": "Beine",
	"ring": "Ring", "tool": "Werkzeug",
}
const MAX_MASTERY_LEVEL := 20
const DEFAULT_WEAPON_TYPE := "sword_shield" # ohne angelegte Waffe kämpft man mit einem einfachen Schwert
const WEAPON_DAMAGE_BY_TIER := {1: [22, 27], 2: [30, 36]}
const SKILL_KEYS := ["Q", "E", "R"]
const ULTIMATE_KEY := "X"
const ULTIMATE_CHARGE := 100.0
## Schnellplätze auf 1–4. Platz 3 und 4 werden in M8 über Level-Quests freigeschaltet.
const QUICK_SLOTS := [
	{"kind": "potion", "name": "Trank"},
	{"kind": "food", "name": "Essen"},
	{"kind": "food", "name": "2. Mahlzeit", "unlock": "Level-Quest ab Level 10"},
	{"kind": "potion", "name": "2. Trank", "unlock": "Level-Quest ab Level 20"},
]
## Skillbaum wie in New World: Meisterschaft Stufe n gibt n Punkte (Stufe 20 = 20), jeder Knoten kostet 1 Punkt.
## Eine Seite hat bis zu 19 Knoten (4 Fähigkeiten, 8 Verbesserungen, 6 kleine Passiven, große Passive, Ultimative),
## beide Seiten zusammen also mehr als Punkte: man stellt sich sein Build selbst zusammen.
const NODE_COSTS := {"passive": 1, "active": 1, "ultimate": 1, "upgrade": 1, "minor": 1}
## Punkte, die in einer Seite stecken müssen: große Passive, Fähigkeiten 3 und 4, untere kleine Passiven, Ultimative.
const TREE_POINTS_PASSIVE := 3
const TREE_POINTS_LOWER := 3
const TREE_POINTS_MINOR_LOWER := 4
const TREE_POINTS_ULTIMATE := 7
## Raster einer Seite (Spalte, Zeile): Fähigkeiten außen mit ihren Verbesserungen darunter,
## kleine Passiven innen, große Passive in der Mitte, Ultimative unten.
const TREE_SKILL_POS := [Vector2(0, 0), Vector2(3, 0), Vector2(0, 3), Vector2(3, 3)]
const TREE_MINOR_POS := [Vector2(1, 0), Vector2(2, 0), Vector2(1, 1), Vector2(2, 1), Vector2(1, 3), Vector2(2, 3)]
const TREE_PASSIVE_POS := Vector2(1.5, 2)
const TREE_ULTIMATE_POS := Vector2(1.5, 5)
## Waffen vor M6 (Einhand/Zweihand getrennt) -> heutige Waffe; gilt für Spielstände und Gegenstände
const OLD_WEAPON_TYPES := {
	"sword_1h": "sword_shield", "axe_1h": "axe", "axe_2h": "axe", "mace_1h": "hammer", "mace_2h": "hammer",
	"sword_2h": "greatsword", "daggers": "knife",
}
const OLD_ITEM_IDS := {
	"copper_hatchet": "copper_greataxe", "iron_hatchet": "iron_greataxe",
	"copper_mace": "copper_warhammer", "iron_morningstar": "iron_warhammer",
	"training_sword_1h": "training_sword_shield", "training_axe_1h": "training_axe", "training_axe_2h": "training_axe",
	"training_mace_1h": "training_hammer", "training_mace_2h": "training_hammer", "training_sword_2h": "training_greatsword",
	"training_daggers": "training_knife",
}
const BASE_TOOL_POWER := 10.0
## Spielstand, in den gespeichert wird (Platz 1 = alte Datei savegame.json, siehe spielstand_pfad())
var SAVE_PATH := "user://savegame.json"
const SPIELSTAND_PLAETZE := 5
const AUTOSAVE_INTERVAL := 60.0

## Wird bei automatischen Tests abgeschaltet, damit der echte Spielstand unangetastet bleibt.
var saving_enabled := true
## Welche Welt geladen ist ("insel" oder "testwiese"); Positionen im Spielstand gelten nur für dieselbe Welt.
var world_id := "testwiese"

var weapons: Dictionary = {}
var enemies: Dictionary = {}
var items: Dictionary = {}
var gathering: Dictionary = {}
var professions: Dictionary = {}
var recipes: Dictionary = {}
var stations: Dictionary = {}
var attributes: Dictionary = {} # data/attributes.json
var quests: Dictionary = {} # alle Dateien in data/quests/ zusammen: Quest-id -> Quest
var npcs: Dictionary = {} # data/npcs.json "npcs"
var quest_orte: Dictionary = {} # data/npcs.json "orte"
var _next_uid := 1
## Uhrzeit in Stunden (0–24) und gezählte Tage; gespeichert im Spielstand, gesteuert von scripts/tageszeit.gd
var time_of_day := START_HOUR
var day := 1
## Was das Hauptmenü beim nächsten Start der Szene tun soll: "" = Hauptmenü zeigen, "laden" = SAVE_PATH laden, "neu" = neues Spiel
var start_aktion := ""
## Kampfsystem mit Baustein-Slots (data/kampf_bausteine.json, scripts/kampf_bausteine.gd).
## Vorerst nur in der Sandbox an; das normale Spiel nutzt noch die Skillbäume.
var kampf_daten: Dictionary = {}
var _kampf_index: Dictionary = {} # Baustein-id -> [Waffenart, Baustein]
var kampf_bausteine := false
## Sandbox (Hauptmenü): alles auf Max, kein Speichern
var sandbox := false
## Zustände auf Gegnern (Blutung, Brennend, Schock …): art = "gesetzt" oder "tick"
signal zustand_ereignis(gegner, zustand: String, art: String)
## Gespielte Zeit im aktuellen Spielstand in Sekunden (läuft nur, solange das Spiel nicht pausiert ist)
var spielzeit := 0.0


func _enter_tree() -> void:
	_setup_input()
	Einstellungen.laden()
	weapons = _load_json("res://data/weapons.json")
	enemies = _load_json("res://data/enemies.json")
	items = _load_json("res://data/items.json")
	gathering = _load_json("res://data/gathering.json")
	professions = _load_json("res://data/professions.json")
	recipes = _load_json("res://data/recipes.json")
	stations = _load_json("res://data/stations.json")
	attributes = _load_json("res://data/attributes.json")
	_load_quests()
	_generate_weapon_items()
	_build_weapon_trees()
	_kampf_laden()


func _ready() -> void:
	Einstellungen.anwenden.call_deferred(get_tree())


func _process(delta: float) -> void:
	if not get_tree().paused:
		spielzeit += delta


static func spielstand_pfad(platz: int) -> String:
	return "user://savegame.json" if platz <= 1 else "user://savegame_%d.json" % platz


## Quests aus allen JSON-Dateien in data/quests/ (eine Datei je Reihe oder Ort), dazu NPCs und Orte.
func _load_quests() -> void:
	quests.clear()
	var dir := DirAccess.open("res://data/quests")
	if dir:
		var dateien := Array(dir.get_files())
		dateien.sort()
		for datei: String in dateien:
			if datei.ends_with(".json"):
				var inhalt := _load_json("res://data/quests/" + datei)
				for id in inhalt:
					if not String(id).begins_with("_"):
						quests[id] = inhalt[id]
	var npc_daten := _load_json("res://data/npcs.json")
	npcs = npc_daten.get("npcs", {})
	quest_orte = npc_daten.get("orte", {})


## Erzeugt aus data/weapons.json die Waffen-Gegenstände, ihre Rezepte und die Übungswaffen.
func _generate_weapon_items() -> void:
	for type in weapons:
		var w: Dictionary = weapons[type]
		var ranged: bool = w.get("class", "melee") == "ranged"
		var base_weight := 2.5 if ranged else (2.0 if int(w.get("hands", 1)) == 1 else 4.0)
		for entry in w.get("items", []):
			var def: Dictionary = entry
			var tier := int(def.get("tier", 1))
			var id: String = def["id"]
			items[id] = {
				"name": def["name"], "tier": tier, "weight": base_weight + 0.5 * (tier - 1),
				"category": w["name"], "slot": "weapon", "weapon_type": type,
				"color": [0.9, 0.55, 0.3] if tier == 1 else [0.6, 0.62, 0.68],
				"stats": {"damage": WEAPON_DAMAGE_BY_TIER.get(tier, [22, 27])},
				"description": "%s der Stufe %s." % [w["name"], tier_name(tier)],
			}
			recipes[id] = {
				"station": w.get("station", "engineer" if ranged else "weaponsmith"), "level": required_skill(tier),
				"xp": 40 if tier == 1 else 90, "output": id, "ingredients": def.get("ingredients", {}),
			}
		var training_id: String = "training_" + type
		items[training_id] = {
			"name": "Übungswaffe (%s)" % w["name"], "tier": 1, "weight": 1.0, "category": w["name"],
			"slot": "weapon", "weapon_type": type, "color": [0.7, 0.6, 0.45], "stats": {"damage": [18, 18]},
			"description": "Kostenlose Übungswaffe vom Waffenständer im Dorf.",
		}
		recipes[training_id] = {"station": "armory", "level": 0, "xp": 0, "output": training_id, "ingredients": {}}


# --- Kampf-Bausteine ----------------------------------------------------

func _kampf_laden() -> void:
	kampf_daten = _load_json("res://data/kampf_bausteine.json")
	_kampf_index.clear()
	var waffen: Dictionary = kampf_daten.get("waffen", {})
	for typ in waffen:
		for art in ["basics", "effekte", "reaktionen"]:
			for b in waffen[typ].get(art, []):
				b["typ"] = art
				_kampf_index[String(b["id"])] = [typ, b]


func kampf_waffe(typ: String) -> Dictionary:
	return kampf_daten.get("waffen", {}).get(typ, {})


func kampf_baustein(id: String) -> Dictionary:
	return _kampf_index[id][1] if _kampf_index.has(id) else {}


func kampf_baustein_waffe(id: String) -> String:
	return String(_kampf_index[id][0]) if _kampf_index.has(id) else ""


func zustand_name(id: String) -> String:
	return String(kampf_daten.get("zustaende", {}).get(id, {}).get("name", id))


# --- Waffen & Skillbäume ------------------------------------------------

func weapon_type_of(item_id: String) -> String:
	return item(item_id).get("weapon_type", "")


func weapon_def(type: String) -> Dictionary:
	return weapons.get(type, weapons.get(DEFAULT_WEAPON_TYPE, {}))


func mastery_xp_to_next(level: int) -> int:
	return int(80.0 * pow(level, 1.4))


## Ergänzt jede Waffenseite um eine flache Knotenliste: Fähigkeiten mit ihren Verbesserungen, kleine Passiven,
## große Passive, Ultimative. Jeder Knoten bekommt "type" (active/upgrade/minor/passive/ultimate), "side" (0 oder 1),
## "pos" (Raster), "req" (Knoten davor, sonst "") und "points" (nötige Punkte in dieser Seite).
func _build_weapon_trees() -> void:
	for type in weapons:
		var sides: Array = weapons[type].get("sides", [])
		for i in sides.size():
			var side: Dictionary = sides[i]
			var nodes: Array = []
			var skills: Array = side["skills"]
			# Seiten ohne ausgebauten Baum (noch keine kleinen Passiven): Fähigkeiten und Passive frei wählbar
			var full: bool = not side.get("minors", []).is_empty()
			for k in skills.size():
				var skill: Dictionary = skills[k]
				var pos: Vector2 = TREE_SKILL_POS[k % TREE_SKILL_POS.size()]
				_tree_node(skill, "active", pos, "", TREE_POINTS_LOWER if k >= 2 and full else 0, nodes)
				var before: String = skill["id"]
				var upgrades: Array = skill.get("upgrades", [])
				for u in upgrades.size():
					var upgrade: Dictionary = upgrades[u]
					upgrade["skill"] = skill["id"]
					_tree_node(upgrade, "upgrade", pos + Vector2(0, u + 1), before, 0, nodes)
					before = upgrade["id"]
			var minors: Array = side.get("minors", [])
			for k in minors.size():
				var minor: Dictionary = minors[k]
				var req := String(minors[k - 2]["id"]) if k in [2, 3] else "" # zweite Reihe hängt an der ersten
				_tree_node(minor, "minor", TREE_MINOR_POS[k % TREE_MINOR_POS.size()], req, TREE_POINTS_MINOR_LOWER if k >= 4 else 0, nodes)
			_tree_node(side["passive"], "passive", TREE_PASSIVE_POS, "", TREE_POINTS_PASSIVE if full else 0, nodes)
			# Ulti ab 7 Punkten; Seiten ohne ausgebauten Baum (noch zu wenige Knoten) brauchen alle übrigen
			_tree_node(side["ultimate"], "ultimate", TREE_ULTIMATE_POS, "", mini(TREE_POINTS_ULTIMATE, nodes.size() - 1), nodes)
			for n in nodes:
				n["side"] = i
			side["nodes"] = nodes


func _tree_node(node: Dictionary, kind: String, pos: Vector2, req: String, points: int, nodes: Array) -> void:
	node["type"] = kind
	node["pos"] = pos
	node["req"] = String(node.get("req", req))
	node["points"] = int(node.get("points", points))
	nodes.append(node)


## Fähigkeit mit allen freigeschalteten Verbesserungen: "add" addiert, "mul" multipliziert, "set" setzt.
## Schlüssel sind Pfade wie "cooldown", "effects.stun" oder "effects.expose.0" (Zahl = Listenplatz).
func effective_skill(node: Dictionary, unlocked: Array) -> Dictionary:
	var skill: Dictionary = node.get("skill", {}).duplicate(true)
	for upgrade in node.get("upgrades", []):
		if not unlocked.has(upgrade["id"]):
			continue
		for op in ["set", "add", "mul"]:
			var changes: Dictionary = upgrade.get(op, {})
			for path in changes:
				_change_path(skill, String(path).split("."), op, changes[path])
	return skill


func _change_path(target, keys: PackedStringArray, op: String, value) -> void:
	for i in keys.size() - 1:
		var key = int(keys[i]) if target is Array else keys[i]
		if target is Dictionary and not target.has(key):
			target[key] = {}
		target = target[key]
	var last = int(keys[-1]) if target is Array else keys[-1]
	var has_value: bool = (target is Dictionary and target.has(last)) or (target is Array and last < target.size())
	match op:
		"set": target[last] = value if not (value is Array or value is Dictionary) else value.duplicate(true)
		"add": target[last] = (float(target[last]) if has_value else 0.0) + float(value)
		"mul": target[last] = (float(target[last]) if has_value else 0.0) * float(value)


## Farben der Magie-Elemente (Geschosse, Flächen, Stabkristall).
const ELEMENT_COLORS := {
	"fire": Color(1.0, 0.45, 0.12), "ice": Color(0.55, 0.85, 1.0), "lightning": Color(0.7, 0.78, 1.0),
	"life": Color(0.5, 1.0, 0.55), "void": Color(0.65, 0.3, 0.95),
}


func element_color(element: String) -> Color:
	return ELEMENT_COLORS.get(element, Color(1.0, 0.85, 0.5))


## Element einer Waffenart ("" bei Waffen ohne Magie).
func element_of(type: String) -> String:
	return String(weapon_def(type).get("element", ""))


func weapon_sides(type: String) -> Array:
	return weapon_def(type).get("sides", [])


## Alle Knoten eines Skillbaums als flache Liste (beide Seiten).
func tree_nodes(type: String) -> Array:
	var result: Array = []
	for side in weapon_sides(type):
		result.append_array(side.get("nodes", []))
	return result


func tree_node(type: String, node_id: String) -> Dictionary:
	for node in tree_nodes(type):
		if node["id"] == node_id:
			return node
	return {}


func node_cost(node: Dictionary) -> int:
	return int(node.get("cost", NODE_COSTS.get(node.get("type", "active"), 1)))


## Mechanik-Parameter der Passiven (aus weapons.json "params").
func passive_param(node: Dictionary, key: String, fallback := 0.0) -> float:
	return float(node.get("params", {}).get(key, fallback))


## Beschreibung eines Skillbaum-Knotens für Tooltips und Anzeige.
func describe_node(node: Dictionary) -> String:
	var kind: String = node.get("type", "")
	var kinds := {"active": "Fähigkeit", "upgrade": "Verbesserung", "minor": "Passiver Bonus", "passive": "Große Passive",
		"ultimate": "Ultimative"}
	var lines: Array[String] = [String(node.get("name", "")) + "   ·   " + String(kinds.get(kind, "")), String(node.get("desc", ""))]
	if kind == "active":
		lines.append("Abklingzeit %s s" % str(node.get("skill", {}).get("cooldown", 10)))
	elif kind == "upgrade":
		var skill_node := tree_node_any(String(node.get("skill", "")))
		lines.append("Verbessert: %s" % skill_node.get("name", ""))
	elif kind == "ultimate":
		lines.append("Taste %s, lädt sich durch Treffer und erlittenen Schaden auf. Nur eine Ultimative ist aktiv." % ULTIMATE_KEY)
	if kind in ["passive", "minor"]:
		var stats: Dictionary = node.get("stats", {})
		for stat in stats:
			lines.append(format_stat(stat, stats[stat]))
		if kind == "passive":
			lines.append("Nur eine große Passive je Waffe ist aktiv.")
	return "\n".join(lines)


## Knoten über alle Waffen suchen (für Verbesserungen, die ihre Fähigkeit nennen).
func tree_node_any(node_id: String) -> Dictionary:
	for type in weapons:
		var node := tree_node(type, node_id)
		if not node.is_empty():
			return node
	return {}


func node_short_name(node: Dictionary) -> String:
	return String(node.get("name", node.get("id", "")))


func _load_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Konnte %s nicht öffnen" % path)
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		return parsed
	push_error("Ungültiges JSON in %s" % path)
	return {}


# --- Gegenstände & Berufe -----------------------------------------------

func item(id: String) -> Dictionary:
	return items.get(id, {"name": id, "tier": 1, "weight": 0.0})


func item_name(id: String) -> String:
	return item(id).get("name", id)


func item_color(id: String) -> Color:
	var c: Array = item(id).get("color", [0.5, 0.5, 0.5])
	return Color(float(c[0]), float(c[1]), float(c[2]))


func tier_color(tier: int) -> Color:
	return TIER_COLORS[clampi(tier - 1, 0, TIER_COLORS.size() - 1)]


func tier_name(tier: int) -> String:
	return TIER_NAMES[clampi(tier - 1, 0, TIER_NAMES.size() - 1)]


func profession_name(id: String) -> String:
	return professions.get(id, {}).get("name", id)


# --- Ausrüstung ---------------------------------------------------------

func is_gear(id: String) -> bool:
	return item(id).has("slot")


## Ausrüstungsslot im Inventar des Spielers, z. B. "weapon" oder "tool:mining".
func equip_key(id: String) -> String:
	var def := item(id)
	if def.get("slot", "") == "tool":
		return "tool:" + String(def.get("profession", ""))
	return def.get("slot", "")


## Anzahl der Plätze für Zusatzmaterialien: höheres Tier = mehr Plätze.
func modifier_slots(id: String) -> int:
	return int(item(id).get("tier", 1))


## Darf das Zusatzmaterial `mod_id` in die Ausrüstung `gear_id`?
func modifier_fits(mod_id: String, gear_id: String) -> bool:
	var mod: Dictionary = item(mod_id).get("modifier", {})
	return mod.get("slots", []).has(item(gear_id).get("slot", ""))


## Erzeugt ein Ausrüstungsstück mit zufälligen Werten innerhalb der Spanne aus items.json.
func roll_gear(id: String, modifiers: Array) -> Dictionary:
	var def := item(id)
	var quality := randf()
	var stats := {}
	var ranges: Dictionary = def.get("stats", {})
	for stat in ranges:
		var r: Array = ranges[stat]
		stats[stat] = roundi(lerpf(float(r[0]), float(r[1]), quality))
	for mod_id in modifiers:
		var mod: Dictionary = item(mod_id).get("modifier", {})
		var stat: String = mod.get("stat", "")
		stats[stat] = stats.get(stat, 0) + mod.get("value", 0)
	var gear := {"uid": _next_uid, "id": id, "stats": stats, "quality": quality, "mods": modifiers.duplicate()}
	_next_uid += 1
	return gear


func format_stat(stat: String, value) -> String:
	var label: String = STAT_NAMES.get(stat, stat)
	if PERCENT_STATS.has(stat):
		return "+%d %% %s" % [roundi(float(value) * 100.0), label]
	return "%s  %d" % [label, int(value)]


func gear_tooltip(gear: Dictionary) -> String:
	var def := item(gear["id"])
	var tier := int(def.get("tier", 1))
	var lines: Array[String] = [
		String(def.get("name", gear["id"])),
		"Tier %s  ·  %s  ·  Qualität %d %%" % [tier_name(tier), def.get("category", ""), roundi(float(gear["quality"]) * 100.0)],
		"",
	]
	var stats: Dictionary = gear["stats"]
	for stat in stats:
		lines.append(format_stat(stat, stats[stat]))
	var mods: Array = gear.get("mods", [])
	if not mods.is_empty():
		lines.append("")
		for mod_id in mods:
			lines.append("Zusatz: " + item_name(mod_id))
	lines.append("")
	lines.append(String(def.get("description", "")))
	return "\n".join(lines)


## Benötigte Erfahrung für den nächsten Skillpunkt eines Berufs (Skill 0–300, zusammen etwa 22 000 EP).
func xp_to_next(level: int) -> int:
	return int(4.0 + 0.02 * pow(level, 1.6))


## Skill, ab dem ein Tier abgebaut bzw. hergestellt werden kann (Tier 1 = 0, Tier 2 = 50 … Tier 6 = 250).
func required_skill(tier: int) -> int:
	return (clampi(tier, 1, TIER_NAMES.size()) - 1) * SKILL_PER_TIER


## Skill, ab dem Vorkommen eines Tiers auf dem Kompass erscheinen (25 Punkte nach dem Abbauen).
func track_skill(tier: int) -> int:
	return required_skill(tier) + TRACK_OFFSET


# --- Charakterlevel & Attribute -----------------------------------------

## Benötigte Erfahrung von `level` auf das nächste Charakterlevel.
func char_xp_to_next(level: int) -> int:
	return int(100.0 * pow(level, 1.5))


## Attributspunkte, die das Erreichen von `level` bringt: 2 bis Level 25, dann 3, 4 und ab Level 76 5.
func attribute_points_for_level(level: int) -> int:
	if level <= 1:
		return 0
	return 2 + int((level - 1) / 25.0) if level <= MAX_CHAR_LEVEL else 0


## Alle Attributspunkte bis einschließlich `level` (Level 100 = 348).
func attribute_points_total(level: int) -> int:
	var total := 0
	for l in range(2, mini(level, MAX_CHAR_LEVEL) + 1):
		total += attribute_points_for_level(l)
	return total


func attribute_ids() -> Array:
	return attributes.get("order", [])


func attribute_def(id: String) -> Dictionary:
	return attributes.get("attributes", {}).get(id, {})


func attribute_name(id: String) -> String:
	return attribute_def(id).get("name", id)


func attribute_base() -> int:
	return int(attributes.get("base", 5))


## Würfelt Beute aus einer Liste von {item, min, max, chance, level}.
## Mit pick_one wird genau ein Eintrag gewichtet nach chance gewählt.
## `rare_mult` erhöht die Chance seltener Einträge (Chance unter 50 %), z. B. durch Attributsschwellen.
func roll_drops(entries: Array, level := 0, pick_one := false, rare_mult := 1.0) -> Dictionary:
	var eligible: Array[Dictionary] = []
	for e in entries:
		var entry: Dictionary = e
		if level >= int(entry.get("level", 0)):
			eligible.append(entry)
	var result := {}
	if pick_one:
		var total := 0.0
		for entry in eligible:
			total += _drop_chance(entry, rare_mult)
		var roll := randf() * total
		for entry in eligible:
			roll -= _drop_chance(entry, rare_mult)
			if roll <= 0.0:
				_add_drop(result, entry)
				break
		return result
	for entry in eligible:
		if randf() <= _drop_chance(entry, rare_mult):
			_add_drop(result, entry)
	return result


func _drop_chance(entry: Dictionary, rare_mult: float) -> float:
	var chance := float(entry.get("chance", 1.0))
	return chance * rare_mult if chance < 0.5 else chance


func _add_drop(result: Dictionary, entry: Dictionary) -> void:
	var amount := randi_range(int(entry.get("min", 1)), int(entry.get("max", 1)))
	if amount > 0:
		var id: String = entry["item"]
		result[id] = int(result.get(id, 0)) + amount


# --- Eingabe ------------------------------------------------------------

func _setup_input() -> void:
	_add_key("move_forward", KEY_W)
	_add_key("move_back", KEY_S)
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("jump", KEY_SPACE)
	_add_key("dodge", KEY_SHIFT)
	_add_key("sprint", KEY_CTRL)
	_add_key("skill_1", KEY_Q)
	_add_key("skill_2", KEY_E)
	_add_key("skill_3", KEY_R)
	_add_key("ultimate", KEY_X)
	_add_key("interact", KEY_F)
	_add_key("quick_1", KEY_1)
	_add_key("quick_2", KEY_2)
	_add_key("quick_3", KEY_3)
	_add_key("quick_4", KEY_4)
	_add_key("swap_weapon", KEY_T)
	_add_mouse("weapon_next", MOUSE_BUTTON_WHEEL_DOWN)
	_add_mouse("weapon_prev", MOUSE_BUTTON_WHEEL_UP)
	_add_key("skill_tree", KEY_K)
	_add_key("character", KEY_P)
	_add_key("questlog", KEY_J)
	_add_key("debug_fly", KEY_F3)
	_add_key("freie_kamera", KEY_F4)
	_add_key("zeitlupe", KEY_G) # G statt Z: Tasten zählen nach US-Lage, Z wäre auf deutschen Tastaturen das Y
	_add_key("standbild", KEY_V)
	_add_key("fly_down", KEY_C)
	_add_key("world_map", KEY_M)
	_add_key("minimap_zoom", KEY_N)
	_add_key("tageszeit", KEY_L)
	_add_key("inventory", KEY_TAB)
	_add_key("inventory", KEY_I)
	_add_key("toggle_help", KEY_F1)
	_add_key("fehler_melden", KEY_B) # nicht F9: damit pausiert der Godot-Editor das Spiel
	_add_mouse("attack", MOUSE_BUTTON_LEFT)
	_add_mouse("block", MOUSE_BUTTON_RIGHT)


func _ensure_action(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)


func _add_key(action: String, key: Key) -> void:
	_ensure_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)


func _add_mouse(action: String, button: MouseButton) -> void:
	_ensure_action(action)
	var event := InputEventMouseButton.new()
	event.button_index = button
	InputMap.action_add_event(action, event)
