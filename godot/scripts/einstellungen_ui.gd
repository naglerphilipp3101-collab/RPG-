extends Control
## Einstellungen: Grafik, Ton, Steuerung, Tastenbelegung. Änderungen gelten sofort und werden beim Schließen gespeichert.
## eingebettet = true: ohne eigenen Rahmen/Abdunklung (als Seite im Spielmenü), sonst eigenes Fenster.

signal geschlossen

var eingebettet := false
var bleibt := false # im Spiel: Fenster wird nur versteckt (open/close), sonst beim Schließen entfernt
var _seiten: Array[Control] = []
var _warte_auf_taste := "" # Aktion, die gerade neu belegt wird
var _tasten_knoepfe: Dictionary = {} # Aktion -> Button
var _hinweis: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var inhalt := VBoxContainer.new()
	inhalt.add_theme_constant_override("separation", 10)
	if eingebettet:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inhalt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(inhalt)
	else:
		var panel := UiStil.fenster_aufbauen(self, Vector2(560, 370), 0.0, 0.35)
		panel.add_child(inhalt)
		var t := UiStil.titel("Einstellungen")
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inhalt.add_child(t)
		inhalt.add_child(UiStil.trenner())
	inhalt.add_child(UiStil.reiterleiste(["Grafik", "Ton", "Steuerung", "Tastenbelegung"], _seite_zeigen))

	var bereich := PanelContainer.new()
	bereich.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bereich.add_theme_stylebox_override("panel", UiStil.feld(16))
	inhalt.add_child(bereich)
	_seiten = [_grafik(), _ton(), _steuerung(), _tasten()]
	for s in _seiten:
		bereich.add_child(s)
	_seite_zeigen(0)

	_hinweis = Label.new()
	_hinweis.add_theme_color_override("font_color", UiStil.TEXT_SCHWACH)
	_hinweis.add_theme_font_size_override("font_size", 13)
	_hinweis.text = "Änderungen gelten sofort und werden gespeichert."
	if not eingebettet:
		var unten := HBoxContainer.new()
		unten.add_child(_hinweis)
		_hinweis.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var zurueck := Button.new()
		zurueck.text = "Zurück"
		zurueck.custom_minimum_size = Vector2(160, 40)
		zurueck.pressed.connect(schliessen)
		unten.add_child(zurueck)
		inhalt.add_child(unten)
	else:
		inhalt.add_child(_hinweis)


func _seite_zeigen(i: int) -> void:
	_warte_auf_taste = ""
	for j in _seiten.size():
		_seiten[j].visible = j == i


func schliessen() -> void:
	Einstellungen.speichern()
	_warte_auf_taste = ""
	geschlossen.emit()
	if bleibt:
		visible = false
	elif not eingebettet:
		queue_free()


func open(_p = null) -> void:
	_tasten_beschriften()
	visible = true


func close() -> void:
	if visible:
		schliessen()


## Wird beim Verlassen der eingebetteten Seite aufgerufen.
func speichern() -> void:
	_warte_auf_taste = ""
	Einstellungen.speichern()


# ---------- Seiten ----------

func _raster() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 30)
	g.add_theme_constant_override("v_separation", 12)
	return g


func _name(g: GridContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(260, 0)
	g.add_child(l)


func _schalter(g: GridContainer, text: String, schluessel: String) -> void:
	_name(g, text)
	var c := CheckBox.new()
	c.text = "an" if Einstellungen.wert(schluessel) else "aus"
	c.button_pressed = bool(Einstellungen.wert(schluessel))
	c.toggled.connect(func(an: bool) -> void:
		c.text = "an" if an else "aus"
		_aendern(schluessel, an))
	g.add_child(c)


func _regler(g: GridContainer, text: String, schluessel: String, von: float, bis: float, schritt: float, anzeige: Callable) -> void:
	_name(g, text)
	var reihe := HBoxContainer.new()
	reihe.add_theme_constant_override("separation", 12)
	var s := HSlider.new()
	s.min_value = von
	s.max_value = bis
	s.step = schritt
	s.value = float(Einstellungen.wert(schluessel))
	s.custom_minimum_size = Vector2(320, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var wert_l := Label.new()
	wert_l.custom_minimum_size = Vector2(70, 0)
	wert_l.text = anzeige.call(s.value)
	s.value_changed.connect(func(v: float) -> void:
		wert_l.text = anzeige.call(v)
		_aendern(schluessel, v))
	reihe.add_child(s)
	reihe.add_child(wert_l)
	g.add_child(reihe)


func _auswahl(g: GridContainer, text: String, schluessel: String, namen: Array, werte: Array) -> void:
	_name(g, text)
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(220, 34)
	for i in namen.size():
		o.add_item(namen[i], i)
	o.selected = maxi(werte.find(Einstellungen.wert(schluessel)), 0)
	o.item_selected.connect(func(i: int) -> void: _aendern(schluessel, werte[i]))
	g.add_child(o)


func _aendern(schluessel: String, v: Variant) -> void:
	Einstellungen.setzen(schluessel, v)
	Einstellungen.anwenden(get_tree())
	Einstellungen.speichern()


func _prozent(v: float) -> String:
	return "%d %%" % roundi(v * 100.0)


func _grafik() -> Control:
	var g := _raster()
	_schalter(g, "Vollbild", "vollbild")
	_schalter(g, "Vertikale Synchronisation (VSync)", "vsync")
	_auswahl(g, "Bildrate begrenzen", "fps_grenze", ["Keine Grenze", "30 FPS", "60 FPS", "120 FPS", "144 FPS"], [0, 30, 60, 120, 144])
	_regler(g, "Auflösung der 3D-Welt", "aufloesung_3d", 0.5, 1.0, 0.05, _prozent)
	_regler(g, "Sichtfeld", "sichtfeld", 55.0, 100.0, 1.0, func(v: float) -> String: return "%d°" % roundi(v))
	_schalter(g, "Minimap mit der Blickrichtung drehen", "minimap_drehen")
	return g


func _ton() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	var g := _raster()
	_regler(g, "Gesamtlautstärke", "lautstaerke_gesamt", 0.0, 1.0, 0.05, _prozent)
	_regler(g, "Musik", "lautstaerke_musik", 0.0, 1.0, 0.05, _prozent)
	_regler(g, "Effekte", "lautstaerke_effekte", 0.0, 1.0, 0.05, _prozent)
	box.add_child(g)
	var l := Label.new()
	l.text = "Das Spiel hat noch keine Musik und Geräusche. Die Regler wirken, sobald es sie gibt."
	l.add_theme_color_override("font_color", UiStil.TEXT_SCHWACH)
	l.add_theme_font_size_override("font_size", 13)
	box.add_child(l)
	return box


func _steuerung() -> Control:
	var g := _raster()
	_regler(g, "Mausempfindlichkeit", "maus_empfindlichkeit", 0.2, 3.0, 0.05, func(v: float) -> String: return "%.2f×" % v)
	_schalter(g, "Maus Y-Achse umkehren", "maus_y_umkehren")
	_schalter(g, "Schadenszahlen anzeigen", "schadenszahlen")
	return g


func _tasten() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)
	var gruppe := ""
	var g: GridContainer = null
	for t in Einstellungen.TASTEN:
		if not InputMap.has_action(t[0]):
			continue
		if t[2] != gruppe:
			gruppe = t[2]
			var u := UiStil.titel(gruppe, 19)
			u.theme_type_variation = "Untertitel"
			box.add_child(u)
			g = GridContainer.new()
			g.columns = 4
			g.add_theme_constant_override("h_separation", 20)
			g.add_theme_constant_override("v_separation", 6)
			box.add_child(g)
		var l := Label.new()
		l.text = t[1]
		l.custom_minimum_size = Vector2(170, 0)
		g.add_child(l)
		var b := Button.new()
		b.custom_minimum_size = Vector2(230, 32)
		b.text = Einstellungen.tasten_text(t[0])
		b.focus_mode = Control.FOCUS_NONE
		var aktion: String = t[0]
		b.pressed.connect(func() -> void: _taste_abfragen(aktion))
		g.add_child(b)
		_tasten_knoepfe[aktion] = b
	var zurueck := Button.new()
	zurueck.text = "Standardbelegung wiederherstellen"
	zurueck.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	zurueck.pressed.connect(func() -> void:
		Einstellungen.tasten_zuruecksetzen()
		Einstellungen.speichern()
		_tasten_beschriften())
	box.add_child(zurueck)
	return scroll


func _tasten_beschriften() -> void:
	for a in _tasten_knoepfe:
		_tasten_knoepfe[a].text = Einstellungen.tasten_text(a)


func _taste_abfragen(aktion: String) -> void:
	_tasten_beschriften()
	_warte_auf_taste = aktion
	_tasten_knoepfe[aktion].text = "Taste drücken … (Esc: abbrechen)"


func _input(event: InputEvent) -> void:
	if _warte_auf_taste == "" or not is_visible_in_tree():
		return
	var neu: InputEvent = null
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).physical_keycode == KEY_ESCAPE:
			_warte_auf_taste = ""
			_tasten_beschriften()
			get_viewport().set_input_as_handled()
			return
		neu = Einstellungen.event_aus_text("k:%d" % (event as InputEventKey).physical_keycode)
	elif event is InputEventMouseButton and event.pressed:
		neu = Einstellungen.event_aus_text("m:%d" % (event as InputEventMouseButton).button_index)
	if neu == null:
		return
	get_viewport().set_input_as_handled()
	var aktion := _warte_auf_taste
	_warte_auf_taste = ""
	# Taste war schon belegt? Dann der anderen Aktion wegnehmen und Bescheid geben
	var text := Einstellungen.event_als_text(neu)
	for t in Einstellungen.TASTEN:
		if t[0] == aktion or not InputMap.has_action(t[0]):
			continue
		for ev in InputMap.action_get_events(t[0]):
			if Einstellungen.event_als_text(ev) == text:
				InputMap.action_erase_event(t[0], ev)
				_hinweis.text = "%s war schon für „%s“ belegt und ist dort entfernt." % [Einstellungen.event_name(neu), t[1]]
	Einstellungen.taste_setzen(aktion, neu)
	Einstellungen.speichern()
	_tasten_beschriften()


func _unhandled_input(event: InputEvent) -> void:
	if not eingebettet and not bleibt and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		schliessen()
