extends Control
## Liste der Spielstand-Plätze (Game.SPIELSTAND_PLAETZE) für Laden, neues Spiel und Speichern.
## modus: "laden" (nur belegte Plätze), "neu" (belegte nach Rückfrage überschreiben), "speichern".

const SaveGame := preload("res://scripts/save_game.gd")

signal gewaehlt(platz: int)
signal geschlossen

var modus := "laden"
var aktueller_platz := 0 # Platz des laufenden Spiels (wird markiert)
var _liste: VBoxContainer
var _titel: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var panel := UiStil.fenster_aufbauen(self, Vector2(470, 330), 0.0, 0.35)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	_titel = UiStil.titel("")
	_titel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_titel)
	box.add_child(UiStil.trenner())
	_liste = VBoxContainer.new()
	_liste.add_theme_constant_override("separation", 8)
	_liste.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_liste)
	var zurueck := Button.new()
	zurueck.text = "Zurück"
	zurueck.custom_minimum_size = Vector2(160, 40)
	zurueck.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	zurueck.pressed.connect(_schliessen)
	box.add_child(zurueck)
	aktualisieren()


func aktualisieren() -> void:
	_titel.text = {"laden": "Spiel laden", "neu": "Neues Spiel – Platz wählen", "speichern": "Spiel speichern"}.get(modus, "Spielstände")
	for c in _liste.get_children():
		c.queue_free()
	for platz in range(1, Game.SPIELSTAND_PLAETZE + 1):
		_liste.add_child(_zeile(platz))


func _zeile(platz: int) -> Control:
	var pfad := Game.spielstand_pfad(platz)
	var info := SaveGame.info(pfad)
	var belegt := not info.is_empty()
	var feld := PanelContainer.new()
	feld.add_theme_stylebox_override("panel", UiStil.feld(10, platz == aktueller_platz))
	var reihe := HBoxContainer.new()
	reihe.add_theme_constant_override("separation", 14)
	feld.add_child(reihe)
	var nr := UiStil.titel(str(platz), 30)
	nr.custom_minimum_size = Vector2(36, 0)
	nr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reihe.add_child(nr)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	reihe.add_child(text)
	var oben := Label.new()
	var unten := Label.new()
	unten.add_theme_font_size_override("font_size", 13)
	unten.add_theme_color_override("font_color", UiStil.TEXT_SCHWACH)
	if info.get("kaputt", false):
		oben.text = "Spielstand beschädigt"
		oben.add_theme_color_override("font_color", UiStil.SCHLECHT)
	elif belegt:
		oben.text = "Level %d   ·   %s" % [info["level"], info["ort"] if info["ort"] != "" else "Morvane"]
		unten.text = "Gespielt: %s   ·   gespeichert %s" % [SaveGame.spielzeit_text(info["spielzeit"]), info["saved_at"]]
		if platz == aktueller_platz:
			unten.text += "   ·   aktuelles Spiel"
	else:
		oben.text = "Leerer Platz"
		oben.add_theme_color_override("font_color", UiStil.TEXT_SCHWACH)
	text.add_child(oben)
	text.add_child(unten)

	var knopf := Button.new()
	knopf.custom_minimum_size = Vector2(150, 38)
	knopf.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	match modus:
		"laden":
			knopf.text = "Laden"
			knopf.disabled = not belegt or info.get("kaputt", false)
			knopf.pressed.connect(func() -> void: gewaehlt.emit(platz))
		"neu":
			knopf.text = "Hier beginnen"
			knopf.pressed.connect(func() -> void:
				if belegt:
					UiStil.rueckfrage(self, "Platz %d ist belegt. Den Spielstand überschreiben?\nDer alte Fortschritt geht verloren." % platz,
						"Überschreiben", func() -> void: gewaehlt.emit(platz))
				else:
					gewaehlt.emit(platz))
		_:
			knopf.text = "Hier speichern"
			knopf.pressed.connect(func() -> void:
				if belegt and platz != aktueller_platz:
					UiStil.rueckfrage(self, "Platz %d überschreiben?" % platz, "Überschreiben", func() -> void: gewaehlt.emit(platz))
				else:
					gewaehlt.emit(platz))
	reihe.add_child(knopf)
	if belegt and modus != "speichern" and platz != aktueller_platz:
		var weg := Button.new()
		weg.text = "Löschen"
		weg.custom_minimum_size = Vector2(100, 38)
		weg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		weg.pressed.connect(func() -> void:
			UiStil.rueckfrage(self, "Spielstand auf Platz %d endgültig löschen?" % platz, "Löschen", func() -> void:
				SaveGame.delete(pfad)
				aktualisieren()))
		reihe.add_child(weg)
	return feld


func _schliessen() -> void:
	geschlossen.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_schliessen()
