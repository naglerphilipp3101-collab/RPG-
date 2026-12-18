extends Control
## Kampfstil (K, wenn das Kampfsystem mit Baustein-Slots an ist): je Slot ein Basic, 2 Effekte, 2 Reaktionen wählen.
## Gesperrte Bausteine zeigen den nötigen Waffenrang. Zweiter Reiter: gemeinsame Zustände und Elementreaktionen.

var player = null
var spalten: Array = [] # je Slot {"basic": OptionButton, "basic_text": Label, "effekte": [[OptionButton, Label] ×2], "reaktionen": [...]}
var kopf_label: Label
var seite_slots: Control
var seite_zustaende: Control
var _baut := false


func _ready() -> void:
	visible = false
	var panel := UiStil.fenster_aufbauen(self, Vector2(640, 360))
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	panel.add_child(root)
	var kopf := HBoxContainer.new()
	kopf.add_theme_constant_override("separation", 18)
	root.add_child(kopf)
	kopf.add_child(UiStil.titel("Kampfstil", 26))
	kopf.add_child(UiStil.reiterleiste(["Slots", "Zustände und Reaktionen"], _reiter))
	var platz := Control.new()
	platz.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kopf.add_child(platz)
	kopf_label = _label("", 14, UiStil.TEXT_SCHWACH)
	kopf_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kopf.add_child(kopf_label)
	root.add_child(UiStil.trenner())

	seite_slots = HBoxContainer.new()
	seite_slots.size_flags_vertical = Control.SIZE_EXPAND_FILL
	seite_slots.add_theme_constant_override("separation", 14)
	root.add_child(seite_slots)
	var tasten: Array = Game.kampf_daten.get("regeln", {}).get("tasten", ["Linksklick", "Rechtsklick", "Q"])
	for i in 3:
		var feld := PanelContainer.new()
		feld.add_theme_stylebox_override("panel", UiStil.feld())
		feld.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seite_slots.add_child(feld)
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size = Vector2(0, 560)
		feld.add_child(scroll)
		var spalte := VBoxContainer.new()
		spalte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spalte.add_theme_constant_override("separation", 6)
		scroll.add_child(spalte)
		spalte.add_child(UiStil.titel("Slot %d · %s" % [i + 1, tasten[i]], 20))
		var s := {"effekte": [], "reaktionen": []}
		spalte.add_child(_label("Basic", 15, UiStil.TITEL))
		s["basic"] = _auswahl(spalte, i, "basic", 0)
		s["basic_text"] = _text(spalte)
		for art in ["effekte", "reaktionen"]:
			spalte.add_child(_label("Effekte" if art == "effekte" else "Reaktionen", 15, UiStil.TITEL))
			for k in 2:
				var o := _auswahl(spalte, i, art, k)
				s[art].append([o, _text(spalte)])
		spalten.append(s)

	seite_zustaende = ScrollContainer.new()
	seite_zustaende.size_flags_vertical = Control.SIZE_EXPAND_FILL
	seite_zustaende.visible = false
	root.add_child(seite_zustaende)
	var info := RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = true
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_font_size_override("normal_font_size", 15)
	info.add_theme_font_size_override("bold_font_size", 15)
	info.text = _zustaende_text()
	seite_zustaende.add_child(info)
	root.add_child(_label("Ein Baustein wirkt nur in seinem Slot. Zähler-Reaktionen: jede Folge in einer Serie braucht 2 Zähler mehr und kostet Ausdauer.",
		13, UiStil.TEXT_SCHWACH))


func _reiter(i: int) -> void:
	seite_slots.visible = i == 0
	seite_zustaende.visible = i == 1


func _auswahl(eltern: Control, slot: int, art: String, platz: int) -> OptionButton:
	var o := OptionButton.new()
	o.add_theme_font_size_override("font_size", 15)
	o.custom_minimum_size = Vector2(0, 34)
	o.fit_to_longest_item = false
	o.item_selected.connect(func(idx: int) -> void: _gewaehlt(slot, art, platz, o, idx))
	eltern.add_child(o)
	return o


func _text(eltern: Control) -> Label:
	var l := _label("", 13, Color(0.82, 0.82, 0.8))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(340, 0)
	eltern.add_child(l)
	return l


func open(p) -> void:
	player = p
	visible = true
	_aktualisieren()


func close() -> void:
	visible = false


func _aktualisieren() -> void:
	if player == null or player.kampf == null:
		return
	var k = player.kampf
	var w: Dictionary = k.waffe()
	kopf_label.text = "%s  ·  Waffenrang %d  ·  Zähler: %s" % [Game.weapon_def(player.weapon_type).get("name", ""), k.rang(), k.zaehler_name()]
	_baut = true
	for i in 3:
		var s: Dictionary = spalten[i]
		var belegt: Dictionary = k.slot(i)
		_fuellen(s["basic"], w.get("basics", []), String(belegt.get("basic", "")), false, k)
		s["basic_text"].text = String(k.basic(i).get("text", ""))
		for art in ["effekte", "reaktionen"]:
			var ids: Array = belegt.get(art, [])
			for platz in 2:
				var id: String = ids[platz] if platz < ids.size() else ""
				var paar: Array = s[art][platz]
				_fuellen(paar[0], w.get(art, []), id, true, k)
				var b := Game.kampf_baustein(id)
				paar[1].text = String(b.get("text", "")) if not b.is_empty() else ""
	_baut = false


func _fuellen(o: OptionButton, liste: Array, gewaehlt: String, leer: bool, k) -> void:
	o.clear()
	if leer:
		o.add_item("— leer —")
		o.set_item_metadata(0, "")
	for b in liste:
		var name := String(b["name"])
		var gesperrt: bool = not k.frei(b)
		if gesperrt:
			name += "   (Rang %d)" % int(b.get("rang", 0))
		o.add_item(name)
		var idx := o.item_count - 1
		o.set_item_metadata(idx, String(b["id"]))
		o.set_item_disabled(idx, gesperrt)
		o.set_item_tooltip(idx, String(b.get("text", "")))
		if String(b["id"]) == gewaehlt:
			o.select(idx)
	if o.selected < 0 and o.item_count > 0:
		o.select(0)


func _gewaehlt(slot: int, art: String, platz: int, o: OptionButton, idx: int) -> void:
	if _baut or player == null or player.kampf == null:
		return
	player.kampf.setzen(slot, art, platz, String(o.get_item_metadata(idx)))
	_aktualisieren()


func _zustaende_text() -> String:
	var t := "[b]Zustände[/b] (gelten für alle Waffen)\n"
	var z: Dictionary = Game.kampf_daten.get("zustaende", {})
	for id in z:
		var f: Array = z[id]["farbe"]
		t += "[color=#%s]● %s[/color]  %s\n" % [Color(float(f[0]), float(f[1]), float(f[2])).to_html(false), z[id]["name"], z[id]["text"]]
	t += "\n[b]Elementreaktionen[/b] (lösen aus, sobald zwei Zustände auf einem Gegner zusammentreffen)\n"
	for e in Game.kampf_daten.get("elementreaktionen", []):
		t += "[color=#f0d890]%s[/color]  %s\n" % [e["name"], e["text"]]
	t += "\n[b]Bremse gegen Endlosschleifen[/b]\n"
	t += "Folgeangriffe (Wirbelwind, Beben …) kosten Ausdauer, jeder weitere in einer Serie 6 mehr. "
	t += "Jede Folge hebt die Zähler-Schwelle um 2, die Serie endet nach 4 s ohne Folge. "
	t += "Treffer von Folgeangriffen geben nur halben Zähler, nach der dritten Generation löst nichts mehr aus."
	return t


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
