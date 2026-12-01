extends Control
## Pausenmenü (Esc): Fortsetzen, Speichern, Laden, Einstellungen, Aussehen ändern, Hauptmenü, Beenden.
## Das Spiel steht still, solange es offen ist.

const SaveGame := preload("res://scripts/save_game.gd")
const SpielstandUI := preload("res://scripts/spielstand_ui.gd")
const EinstellungenUI := preload("res://scripts/einstellungen_ui.gd")

signal resume_requested
signal aussehen_requested

var status_label: Label
var _unterfenster: Control = null # Spielstandliste oder Einstellungen


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var panel := UiStil.fenster_aufbauen(self, Vector2(220, 300), 0.0)
	visible = false

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 11)
	panel.add_child(box)
	var title := UiStil.titel("Pause")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	box.add_child(UiStil.trenner())

	box.add_child(_button("Fortsetzen", func() -> void: resume_requested.emit()))
	box.add_child(_button("Speichern", _on_save))
	box.add_child(_button("Spiel laden", _on_load))
	box.add_child(_button("Einstellungen", func() -> void: _unter(EinstellungenUI.new())))
	box.add_child(_button("Aussehen ändern", func() -> void: aussehen_requested.emit()))
	box.add_child(_button("Hauptmenü", func() -> void:
		UiStil.rueckfrage(self, "Zum Hauptmenü? Das Spiel wird vorher gespeichert.", "Hauptmenü", _zum_hauptmenue)))
	box.add_child(_button("Speichern & Beenden", func() -> void:
		UiStil.rueckfrage(self, "Spiel speichern und beenden?", "Beenden", _on_quit)))

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 13)
	status_label.add_theme_color_override("font_color", UiStil.TEXT_SCHWACH)
	box.add_child(status_label)


func open() -> void:
	_update_status()
	visible = true


func close() -> void:
	unterfenster_schliessen()
	visible = false


## Schließt eine offene Spielstandliste / Einstellungen. Gibt true zurück, wenn eins offen war.
func unterfenster_schliessen() -> bool:
	if _unterfenster and is_instance_valid(_unterfenster):
		if _unterfenster.has_method("schliessen"):
			_unterfenster.schliessen()
		else:
			_unterfenster.queue_free()
		_unterfenster = null
		_update_status()
		return true
	_unterfenster = null
	return false


func _unter(fenster: Control) -> void:
	unterfenster_schliessen()
	_unterfenster = fenster
	add_child(fenster)


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = "MenueKnopf"
	b.add_theme_font_size_override("font_size", 18)
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(action)
	return b


func _platz() -> int:
	for p in range(1, Game.SPIELSTAND_PLAETZE + 1):
		if Game.spielstand_pfad(p) == Game.SAVE_PATH:
			return p
	return 1


func _update_status(extra := "") -> void:
	var when := SaveGame.saved_at(Game.SAVE_PATH)
	var text := "Platz %d · zuletzt gespeichert: %s" % [_platz(), when] if when != "" else "Platz %d · noch nicht gespeichert" % _platz()
	if not Game.saving_enabled:
		text = "Speichern ist im Testmodus aus"
	status_label.text = text if extra == "" else extra + "\n" + text


func _on_save() -> void:
	if not Game.saving_enabled:
		_update_status()
		return
	var liste = SpielstandUI.new()
	liste.modus = "speichern"
	liste.aktueller_platz = _platz()
	liste.gewaehlt.connect(func(platz: int) -> void:
		Game.SAVE_PATH = Game.spielstand_pfad(platz)
		var ok := SaveGame.save(get_tree(), Game.SAVE_PATH)
		unterfenster_schliessen()
		_update_status("Gespeichert!" if ok else "Speichern fehlgeschlagen"), CONNECT_DEFERRED)
	_unter(liste)


func _on_load() -> void:
	var liste = SpielstandUI.new()
	liste.modus = "laden"
	liste.aktueller_platz = _platz()
	liste.gewaehlt.connect(func(platz: int) -> void:
		# Szene neu aufbauen und den Platz ohne Hauptmenü laden
		Game.SAVE_PATH = Game.spielstand_pfad(platz)
		Game.start_aktion = "laden"
		get_tree().paused = false
		get_tree().reload_current_scene(), CONNECT_DEFERRED)
	_unter(liste)


func _zum_hauptmenue() -> void:
	if Game.saving_enabled:
		SaveGame.save(get_tree(), Game.SAVE_PATH)
	Game.start_aktion = ""
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_quit() -> void:
	if Game.saving_enabled:
		SaveGame.save(get_tree(), Game.SAVE_PATH)
	get_tree().quit()
