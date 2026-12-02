class_name Einstellungen
extends RefCounted
## Spieleinstellungen (Grafik, Ton, Maus, Tastenbelegung), gespeichert in user://einstellungen.cfg.
## Windows: %APPDATA%\Godot\app_userdata\RPG\einstellungen.cfg

const PFAD := "user://einstellungen.cfg"
const STANDARD := {
	"vollbild": false,
	"vsync": true,
	"fps_grenze": 0, # 0 = keine Grenze
	"aufloesung_3d": 1.0, # Renderskala der 3D-Welt
	"sichtfeld": 70.0,
	"lautstaerke_gesamt": 0.8,
	"lautstaerke_musik": 0.7,
	"lautstaerke_effekte": 0.8,
	"maus_empfindlichkeit": 1.0,
	"maus_y_umkehren": false,
	"schadenszahlen": true,
	"minimap_drehen": false,
}
## Belegbare Tasten: [Aktion, Anzeigename, Gruppe]
const TASTEN := [
	["move_forward", "Vorwärts", "Bewegung"], ["move_back", "Rückwärts", "Bewegung"],
	["move_left", "Links", "Bewegung"], ["move_right", "Rechts", "Bewegung"],
	["jump", "Springen", "Bewegung"], ["dodge", "Ausweichen", "Bewegung"], ["sprint", "Sprinten", "Bewegung"],
	["attack", "Angriff", "Kampf"], ["block", "Blocken / Zielen", "Kampf"],
	["skill_1", "Fähigkeit 1", "Kampf"], ["skill_2", "Fähigkeit 2", "Kampf"], ["skill_3", "Fähigkeit 3", "Kampf"],
	["ultimate", "Ultimative", "Kampf"], ["swap_weapon", "Waffe wechseln", "Kampf"],
	["quick_1", "Heiltrank", "Kampf"], ["quick_2", "Essen", "Kampf"],
	["interact", "Interagieren", "Welt"], ["tageszeit", "Tag/Nacht (Test)", "Welt"],
	["inventory", "Inventar", "Menüs"], ["character", "Charakter", "Menüs"], ["skill_tree", "Waffenrang", "Menüs"],
	["questlog", "Questtagebuch", "Menüs"], ["world_map", "Karte", "Menüs"], ["minimap_zoom", "Minimap-Zoom", "Menüs"],
	["toggle_help", "Hilfe", "Menüs"], ["fehler_melden", "Fehler melden", "Menüs"],
]
const BUSSE := {"lautstaerke_musik": "Musik", "lautstaerke_effekte": "Effekte"}

static var werte: Dictionary = {}
static var _standard_tasten: Dictionary = {} # Aktion -> Array[InputEvent] vor eigenen Belegungen
static var _geladen := false


static func wert(schluessel: String) -> Variant:
	if not _geladen:
		laden()
	return werte.get(schluessel, STANDARD.get(schluessel))


static func setzen(schluessel: String, v: Variant) -> void:
	werte[schluessel] = v


## Liest die Datei und belegt Tasten um. Wird von Game nach dem Anlegen der Standardtasten aufgerufen.
static func laden() -> void:
	_geladen = true
	werte = STANDARD.duplicate()
	if _standard_tasten.is_empty():
		for t in TASTEN:
			if InputMap.has_action(t[0]):
				_standard_tasten[t[0]] = InputMap.action_get_events(t[0]).duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(PFAD) != OK:
		return
	for k in STANDARD:
		werte[k] = cfg.get_value("einstellungen", k, STANDARD[k])
	for t in TASTEN:
		var code: String = cfg.get_value("tasten", t[0], "")
		var ev := event_aus_text(code)
		if ev:
			InputMap.action_erase_events(t[0])
			InputMap.action_add_event(t[0], ev)


static func speichern() -> void:
	var cfg := ConfigFile.new()
	for k in werte:
		cfg.set_value("einstellungen", k, werte[k])
	for t in TASTEN:
		if not InputMap.has_action(t[0]):
			continue
		var evs := InputMap.action_get_events(t[0])
		if not _gleich(evs, _standard_tasten.get(t[0], [])) and evs.size() > 0:
			cfg.set_value("tasten", t[0], event_als_text(evs[0]))
	cfg.save(PFAD)


## Grafik und Ton anwenden (Kamera-Werte liest player.gd selbst).
static func anwenden(tree: SceneTree) -> void:
	if tree == null:
		return
	var win := tree.root
	if not OS.has_feature("headless") and DisplayServer.get_name() != "headless":
		var modus := DisplayServer.WINDOW_MODE_FULLSCREEN if wert("vollbild") else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != modus and not (modus == DisplayServer.WINDOW_MODE_WINDOWED and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED):
			DisplayServer.window_set_mode(modus)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if wert("vsync") else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(wert("fps_grenze"))
	win.scaling_3d_scale = clampf(float(wert("aufloesung_3d")), 0.5, 1.0)
	for k in BUSSE:
		if AudioServer.get_bus_index(BUSSE[k]) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, BUSSE[k])
	_lautstaerke(0, float(wert("lautstaerke_gesamt")))
	for k in BUSSE:
		_lautstaerke(AudioServer.get_bus_index(BUSSE[k]), float(wert(k)))


static func _lautstaerke(bus: int, anteil: float) -> void:
	if bus < 0:
		return
	AudioServer.set_bus_mute(bus, anteil <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(anteil, 0.001)))


static func taste_setzen(aktion: String, ev: InputEvent) -> void:
	InputMap.action_erase_events(aktion)
	InputMap.action_add_event(aktion, ev)


static func tasten_zuruecksetzen() -> void:
	for aktion in _standard_tasten:
		InputMap.action_erase_events(aktion)
		for ev in _standard_tasten[aktion]:
			InputMap.action_add_event(aktion, ev)


## Lesbarer Name der Belegung, z. B. "Tab / I" oder "Linke Maustaste".
static func tasten_text(aktion: String) -> String:
	if not InputMap.has_action(aktion):
		return "–"
	var teile: Array[String] = []
	for ev in InputMap.action_get_events(aktion):
		teile.append(event_name(ev))
	return " / ".join(teile) if teile.size() > 0 else "–"


static func event_name(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		# Anzeige nach der echten Tastaturbelegung (deutsche Tastatur: Z/Y richtig)
		var sichtbar := DisplayServer.keyboard_get_keycode_from_physical(code) if k.physical_keycode != KEY_NONE else code
		var namen := {KEY_SPACE: "Leertaste", KEY_SHIFT: "Umschalt", KEY_CTRL: "Strg", KEY_ALT: "Alt", KEY_TAB: "Tab",
			KEY_ESCAPE: "Esc", KEY_ENTER: "Eingabe", KEY_BACKSPACE: "Rücktaste", KEY_UP: "Pfeil hoch", KEY_DOWN: "Pfeil runter",
			KEY_LEFT: "Pfeil links", KEY_RIGHT: "Pfeil rechts", KEY_CAPSLOCK: "Feststell"}
		if namen.has(code):
			return namen[code]
		return OS.get_keycode_string(sichtbar)
	if ev is InputEventMouseButton:
		var namen := {MOUSE_BUTTON_LEFT: "Linke Maustaste", MOUSE_BUTTON_RIGHT: "Rechte Maustaste",
			MOUSE_BUTTON_MIDDLE: "Mittlere Maustaste", MOUSE_BUTTON_WHEEL_UP: "Mausrad hoch", MOUSE_BUTTON_WHEEL_DOWN: "Mausrad runter",
			MOUSE_BUTTON_XBUTTON1: "Maustaste 4", MOUSE_BUTTON_XBUTTON2: "Maustaste 5"}
		return namen.get((ev as InputEventMouseButton).button_index, "Maustaste")
	return "?"


static func event_als_text(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var k := ev as InputEventKey
		return "k:%d" % (k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode)
	if ev is InputEventMouseButton:
		return "m:%d" % (ev as InputEventMouseButton).button_index
	return ""


static func event_aus_text(code: String) -> InputEvent:
	if code.begins_with("k:"):
		var ev := InputEventKey.new()
		ev.physical_keycode = int(code.substr(2)) as Key
		return ev
	if code.begins_with("m:"):
		var ev := InputEventMouseButton.new()
		ev.button_index = int(code.substr(2)) as MouseButton
		return ev
	return null


static func _gleich(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if event_als_text(a[i]) != event_als_text(b[i]):
			return false
	return true
