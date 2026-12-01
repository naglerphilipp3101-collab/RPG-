extends RefCounted
## Speichern und Laden des Spielstands als JSON-Datei.
## Ort unter Windows: %APPDATA%\Godot\app_userdata\RPG\savegame.json

const VERSION := 5 # 2: Berufe als Skill 0–300, Charakterlevel, Attribute, Tageszeit. 3: Waffen mit 2 Seiten (M6).
## 4: Skillbäume mit Verbesserungen und kleinen Passiven (1 Punkt je Knoten). 5: Quests, Gold, Ansehen, Blaupausen (M8)


static func has_save(path: String) -> bool:
	return FileAccess.file_exists(path)


static func save(tree: SceneTree, path: String) -> bool:
	var player = tree.get_first_node_in_group("player")
	if player == null:
		return false
	var data := {
		"version": VERSION,
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"next_uid": Game._next_uid,
		"time_of_day": Game.time_of_day,
		"day": Game.day,
		"spielzeit": Game.spielzeit,
		"info": {"level": int(player.char_level), "welt": Game.world_id, "ort": _ort(tree, player)},
		"player": player.to_save(),
	}
	# Erst in eine temporäre Datei schreiben, dann ersetzen: so bleibt bei einem Absturz der alte Stand erhalten
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_error("Speichern fehlgeschlagen: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	var dir := DirAccess.open(path.get_base_dir())
	if dir.file_exists(path.get_file()):
		dir.remove(path.get_file())
	return dir.rename(tmp.get_file(), path.get_file()) == OK


static func load_into(tree: SceneTree, path: String) -> bool:
	if not has_save(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var data = JSON.parse_string(file.get_as_text())
	if not data is Dictionary or not data.has("player"):
		push_error("Spielstand beschädigt: %s" % path)
		return false
	var player = tree.get_first_node_in_group("player")
	if player == null:
		return false
	Game._next_uid = maxi(Game._next_uid, int(data.get("next_uid", 1)))
	Game.time_of_day = fposmod(float(data.get("time_of_day", Game.START_HOUR)), 24.0)
	Game.day = maxi(int(data.get("day", 1)), 1)
	Game.spielzeit = float(data.get("spielzeit", 0.0))
	var player_data: Dictionary = data["player"]
	player_data["_version"] = int(data.get("version", 1))
	player.from_save(player_data)
	return true


static func delete(path: String) -> void:
	if has_save(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func saved_at(path: String) -> String:
	if not has_save(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	var data = JSON.parse_string(file.get_as_text())
	if data is Dictionary:
		return String(data.get("saved_at", "")).replace("T", "  ")
	return ""


## Kurzinfo für die Spielstandliste: saved_at, level, spielzeit (s), ort. Leer, wenn es keinen Spielstand gibt.
static func info(path: String) -> Dictionary:
	if not has_save(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var data = JSON.parse_string(file.get_as_text())
	if not data is Dictionary:
		return {"kaputt": true}
	var i: Dictionary = data.get("info", {})
	var level := int(i.get("level", 0))
	if level == 0 and data.get("player") is Dictionary:
		level = int(data["player"].get("char_level", 1))
	return {
		"saved_at": String(data.get("saved_at", "")).replace("T", "  "),
		"unix": Time.get_unix_time_from_datetime_string(String(data.get("saved_at", "1970-01-01T00:00:00"))),
		"level": maxi(level, 1),
		"spielzeit": float(data.get("spielzeit", 0.0)),
		"ort": String(i.get("ort", "")),
	}


## Neuester Spielstand-Platz (für „Spiel fortsetzen“), 0 = keiner.
static func neuester_platz() -> int:
	var best := 0
	var zeit := -1.0
	for p in range(1, Game.SPIELSTAND_PLAETZE + 1):
		var i := info(Game.spielstand_pfad(p))
		if i.has("unix") and float(i["unix"]) > zeit:
			zeit = float(i["unix"])
			best = p
	return best


static func spielzeit_text(sekunden: float) -> String:
	var m := int(sekunden / 60.0)
	return "%d Std. %02d Min." % [m / 60, m % 60]


static func _ort(tree: SceneTree, player) -> String:
	# Nächster Weltmarker (Dorf, Stadt …) als Ortsname, sonst die Welt
	var best := ""
	var abstand := INF
	for m in tree.get_nodes_in_group("welt_marker"):
		if m is Node3D and m.has_meta("name"):
			var d: float = (m as Node3D).global_position.distance_to(player.global_position)
			if d < abstand:
				abstand = d
				best = String(m.get_meta("name"))
	if best != "":
		return "bei " + best
	return "Insel Morvane" if Game.world_id.begins_with("insel") else "Testwiese"
