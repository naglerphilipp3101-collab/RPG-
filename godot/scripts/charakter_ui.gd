extends Control
## Charakterfenster (P) mit fünf Reitern:
## Attribute (Punkte verteilen, Schwellen mit ihren Boni), Waffenrang (alle Meisterschaften),
## Tradeskills (Sammeln, Veredeln, Herstellen), Ruf (Fraktionen und Regionen), Biografie (alle eigenen Werte).

const SaveGame := preload("res://scripts/save_game.gd")
const SEITEN := ["Attribute", "Waffenrang", "Tradeskills", "Ruf", "Biografie"]
const BERUF_GRUPPEN := {"gathering": "Sammeln", "refining": "Veredeln", "crafting": "Herstellen"}
## Fraktionen aus KONZEPT.md: [Name, Held, Farbe]
const FRAKTIONEN := [
	["New Light", "Idarin", Color(0.95, 0.95, 0.92)], ["Eternal Wrath", "Ivancor", Color(0.4, 0.6, 1.0)],
	["Deaths Dance", "Nemesis", Color(0.5, 0.45, 0.55)], ["Archo's Legacy", "Himena", Color(0.45, 0.85, 0.45)],
	["Sentinels", "Novac", Color(0.95, 0.35, 0.3)], ["Obex", "Sanura", Color(1.0, 0.85, 0.3)],
]

signal waffenrang_zeigen(waffentyp: String) # Klick auf eine Waffe: Skillbaum dieser Waffe öffnen

var player = null
var selected := "strength" # Attribut, dessen Schwellen rechts angezeigt werden
var seite := 0

var level_label: Label
var level_bar: ProgressBar
var gold_label: Label
var _reiter: HBoxContainer
var _seiten: Array[Control] = []
# Attribute
var points_label: Label
var attribute_box: VBoxContainer
var detail_title: Label
var detail_text: Label
var threshold_box: VBoxContainer
var status_label: Label
# übrige Seiten (werden beim Anzeigen neu gefüllt)
var _waffen_raster: GridContainer
var _berufe_reihe: HBoxContainer
var _ruf_reihe: HBoxContainer
var _bio_reihe: HBoxContainer


func _ready() -> void:
	var panel := UiStil.fenster_aufbauen(self, Vector2(640, 360), 30.0)
	visible = false

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	panel.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	root.add_child(header)
	header.add_child(UiStil.titel("Charakter"))
	level_label = _label("", 16, UiStil.TEXT)
	level_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(level_label)
	level_bar = ProgressBar.new()
	level_bar.show_percentage = false
	level_bar.max_value = 1.0
	level_bar.step = 0.001
	level_bar.custom_minimum_size = Vector2(240, 9)
	level_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(level_bar)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	gold_label = _label("", 17, Color(1.0, 0.84, 0.4))
	gold_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(gold_label)
	root.add_child(UiStil.trenner())

	_reiter = UiStil.reiterleiste(SEITEN, func(i: int) -> void:
		seite = i
		_refresh.call_deferred())
	root.add_child(_reiter)

	var bereich := PanelContainer.new()
	bereich.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bereich.add_theme_stylebox_override("panel", UiStil.feld(16))
	root.add_child(bereich)
	_seiten = [_attribute_seite(), _waffen_seite(), _berufe_seite(), _ruf_seite(), _bio_seite()]
	for s in _seiten:
		bereich.add_child(s)

	status_label = _label("", 14, UiStil.AKZENT)
	root.add_child(status_label)
	root.add_child(_label("Reiter oben wechseln die Seite   ·   P / Esc: schließen", 12, UiStil.TEXT_SCHWACH))


func open(p) -> void:
	if player != p:
		player = p
		player.equipment_changed.connect(_on_player_changed, CONNECT_DEFERRED)
	status_label.text = ""
	visible = true
	_refresh()


## Öffnet direkt einen Reiter (0 Attribute … 4 Biografie).
func seite_zeigen(i: int) -> void:
	seite = i
	if _reiter:
		(_reiter.get_child(i) as Button).button_pressed = true
	if visible:
		_refresh()


func close() -> void:
	visible = false


func _on_player_changed() -> void:
	if visible:
		_refresh()


func _refresh() -> void:
	var level: int = player.char_level
	if level >= Game.MAX_CHAR_LEVEL:
		level_label.text = "Level %d (max.)" % level
		level_bar.value = 1.0
	else:
		level_label.text = "Level %d   ·   %d / %d EP" % [level, player.char_xp, Game.char_xp_to_next(level)]
		level_bar.value = float(player.char_xp) / Game.char_xp_to_next(level)
	gold_label.text = "%d Gold" % int(player.gold)
	for i in _seiten.size():
		_seiten[i].visible = i == seite
	match seite:
		0: _attribute_fuellen()
		1: _waffen_fuellen()
		2: _berufe_fuellen()
		3: _ruf_fuellen()
		4: _bio_fuellen()


# ================= Attribute =================

func _attribute_seite() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	var oben := HBoxContainer.new()
	oben.add_theme_constant_override("separation", 16)
	box.add_child(oben)
	points_label = _label("", 18, UiStil.GUT)
	oben.add_child(points_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	oben.add_child(spacer)
	var reset := Button.new()
	reset.text = "Punkte zurücksetzen"
	reset.pressed.connect(func() -> void:
		UiStil.rueckfrage(self, "Alle Attributspunkte zurücksetzen?", "Zurücksetzen", func() -> void:
			player.reset_attributes()
			status_label.text = ""
			_refresh.call_deferred()))
	oben.add_child(reset)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 28)
	box.add_child(body)
	attribute_box = VBoxContainer.new()
	attribute_box.custom_minimum_size = Vector2(520, 0)
	attribute_box.add_theme_constant_override("separation", 8)
	body.add_child(attribute_box)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	body.add_child(right)
	detail_title = UiStil.titel("", 22)
	right.add_child(detail_title)
	detail_text = _label("", 13, UiStil.TEXT_SCHWACH)
	detail_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(detail_text)
	right.add_child(UiStil.trenner())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	threshold_box = VBoxContainer.new()
	threshold_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	threshold_box.add_theme_constant_override("separation", 4)
	scroll.add_child(threshold_box)
	box.add_child(_label("+ : 1 Punkt   ·   +5 : fünf Punkte   ·   Klick auf ein Attribut: Schwellen und ihre Boni anzeigen", 12, UiStil.TEXT_SCHWACH))
	return box


func _attribute_fuellen() -> void:
	points_label.text = "Freie Attributspunkte: %d" % player.attribute_points_free()
	_leeren(attribute_box)
	for id in Game.attribute_ids():
		attribute_box.add_child(_make_attribute_row(id))
	_show_thresholds()


func _make_attribute_row(id: String) -> Control:
	var def := Game.attribute_def(id)
	var value: int = player.attribute_value(id)
	var c: Array = def.get("color", [1, 1, 1])
	var color := Color(float(c[0]), float(c[1]), float(c[2]))
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", UiStil.feld(8, id == selected))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	row.add_child(line)

	var name_button := Button.new()
	name_button.flat = true
	name_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_button.custom_minimum_size = Vector2(190, 0)
	name_button.text = String(def.get("name", id))
	name_button.add_theme_font_override("font", UiStil.schrift_titel())
	name_button.add_theme_font_size_override("font_size", 19)
	name_button.add_theme_color_override("font_color", color)
	name_button.add_theme_color_override("font_hover_color", color.lightened(0.3))
	name_button.add_theme_color_override("font_pressed_color", color.lightened(0.3))
	name_button.tooltip_text = String(def.get("per_point_text", ""))
	name_button.pressed.connect(func() -> void:
		selected = id
		_refresh.call_deferred())
	line.add_child(name_button)

	var value_label := _label(str(value), 21, UiStil.SILBER_HELL)
	value_label.custom_minimum_size = Vector2(46, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(value_label)
	var next := _next_threshold(def, value)
	var next_label := _label("nächste Schwelle %d" % next if next > 0 else "alle Schwellen", 12, UiStil.TEXT_SCHWACH)
	next_label.custom_minimum_size = Vector2(130, 0)
	next_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(next_label)

	for amount in [1, 5]:
		var plus := Button.new()
		plus.text = "+" if amount == 1 else "+5"
		plus.custom_minimum_size = Vector2(48, 0)
		plus.disabled = player.attribute_points_free() <= 0
		plus.pressed.connect(func() -> void:
			status_label.text = player.add_attribute_points(id, amount)
			selected = id
			_refresh.call_deferred()) # verzögert, weil _refresh diesen Button entfernt
		line.add_child(plus)
	return row


func _next_threshold(def: Dictionary, value: int) -> int:
	for t in def.get("thresholds", []):
		if int(t["at"]) > value:
			return int(t["at"])
	return 0


func _show_thresholds() -> void:
	var def := Game.attribute_def(selected)
	var value: int = player.attribute_value(selected)
	detail_title.text = "%s  %d" % [def.get("name", selected), value]
	detail_text.text = "Je Punkt: %s\nBeruf: %s" % [def.get("per_point_text", ""),
		Game.profession_name(String(def.get("profession", "")))]
	_leeren(threshold_box)
	var next := _next_threshold(def, value)
	for t in def.get("thresholds", []):
		var threshold: Dictionary = t
		var at := int(threshold["at"])
		var zeile := HBoxContainer.new()
		zeile.add_theme_constant_override("separation", 10)
		var erreicht := value >= at
		var farbe := UiStil.TEXT_SCHWACH.darkened(0.15)
		if erreicht:
			farbe = UiStil.GUT if not threshold.has("ab") else Color(0.6, 0.7, 0.6)
		elif at == next:
			farbe = UiStil.SILBER_HELL
		var marke := _label(("◆ " if erreicht else "◇ ") + str(at), 14, farbe)
		marke.custom_minimum_size = Vector2(62, 0)
		zeile.add_child(marke)
		var text := ""
		if threshold.has("name"):
			text += String(threshold["name"]) + ": "
		text += String(threshold["text"])
		if threshold.has("ab"):
			text += "   (wirkt ab: %s)" % threshold["ab"]
		elif threshold.has("ab_teilweise"):
			text += "   (%s)" % threshold["ab_teilweise"]
		var label := _label(text, 14 if threshold.has("name") else 13, farbe)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		zeile.add_child(label)
		threshold_box.add_child(zeile)


# ================= Waffenrang =================

func _waffen_seite() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_waffen_raster = GridContainer.new()
	_waffen_raster.columns = 3
	_waffen_raster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_waffen_raster.add_theme_constant_override("h_separation", 12)
	_waffen_raster.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_waffen_raster)
	return scroll


func _waffen_fuellen() -> void:
	_leeren(_waffen_raster)
	var typen: Array = Game.weapons.keys()
	# Nahkampf, Fernkampf, Magie; innerhalb nach Rang
	typen.sort_custom(func(a: String, b: String) -> bool:
		var ga := _waffen_gruppe(a)
		var gb := _waffen_gruppe(b)
		if ga != gb:
			return ga < gb
		return _meisterschaft(a) > _meisterschaft(b))
	for typ in typen:
		_waffen_raster.add_child(_waffen_karte(typ))


func _waffen_gruppe(typ: String) -> int:
	var def: Dictionary = Game.weapons[typ]
	if def.get("magic", false):
		return 2
	return 1 if def.get("class", "") == "ranged" else 0


func _meisterschaft(typ: String) -> int:
	return int(player.masteries[typ]["level"]) if player.masteries.has(typ) else 0


func _waffen_karte(typ: String) -> Control:
	var def: Dictionary = Game.weapons[typ]
	var karte := PanelContainer.new()
	karte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	karte.add_theme_stylebox_override("panel", UiStil.feld(10, typ == player.weapon_type))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	karte.add_child(box)
	var oben := HBoxContainer.new()
	box.add_child(oben)
	var name_l := _label(String(def.get("name", typ)), 17, UiStil.TITEL)
	name_l.add_theme_font_override("font", UiStil.schrift_titel())
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	oben.add_child(name_l)
	var stufe := _meisterschaft(typ)
	oben.add_child(_label("Rang %d / %d" % [stufe, Game.MAX_MASTERY_LEVEL] if stufe > 0 else "ungeübt", 14,
		UiStil.SILBER_HELL if stufe > 0 else UiStil.TEXT_SCHWACH))
	var rolle := _label(String(def.get("role", "")), 12, UiStil.TEXT_SCHWACH)
	rolle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rolle.custom_minimum_size = Vector2(300, 0)
	box.add_child(rolle)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.001
	bar.custom_minimum_size = Vector2(0, 7)
	if stufe > 0:
		var m: Dictionary = player.masteries[typ]
		bar.value = 1.0 if stufe >= Game.MAX_MASTERY_LEVEL else float(m["xp"]) / Game.mastery_xp_to_next(stufe)
	box.add_child(bar)
	var unten := HBoxContainer.new()
	box.add_child(unten)
	var frei: int = player.mastery_points_free(typ) if stufe > 0 else 0
	var info := _label("%d freie Punkte" % frei if frei > 0 else ("aktive Waffe" if typ == player.weapon_type else ""), 12,
		UiStil.GUT if frei > 0 else UiStil.AKZENT)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unten.add_child(info)
	var baum := Button.new()
	baum.text = "Skillbaum"
	baum.add_theme_font_size_override("font_size", 13)
	baum.pressed.connect(func() -> void: waffenrang_zeigen.emit(typ), CONNECT_DEFERRED)
	unten.add_child(baum)
	return karte


# ================= Tradeskills =================

func _berufe_seite() -> Control:
	_berufe_reihe = HBoxContainer.new()
	_berufe_reihe.add_theme_constant_override("separation", 24)
	return _berufe_reihe


func _berufe_fuellen() -> void:
	_leeren(_berufe_reihe)
	for gruppe in BERUF_GRUPPEN:
		var spalte := VBoxContainer.new()
		spalte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spalte.add_theme_constant_override("separation", 7)
		_berufe_reihe.add_child(spalte)
		var t := UiStil.titel(BERUF_GRUPPEN[gruppe], 21)
		t.theme_type_variation = "Untertitel"
		spalte.add_child(t)
		spalte.add_child(UiStil.trenner())
		for id in Game.professions:
			var info: Dictionary = Game.professions[id]
			if info.get("type", "") == gruppe:
				spalte.add_child(_beruf_zeile(id, info, gruppe))


func _beruf_zeile(id: String, info: Dictionary, gruppe: String) -> Control:
	var level: int = player.get_profession_level(id)
	var xp: int = player.professions[id]["xp"]
	var feld := PanelContainer.new()
	feld.add_theme_stylebox_override("panel", UiStil.feld(7))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	feld.add_child(box)
	var oben := HBoxContainer.new()
	box.add_child(oben)
	var name_l := _label(String(info.get("name", id)), 15, UiStil.TEXT)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	oben.add_child(name_l)
	oben.add_child(_label("Tier %s" % Game.tier_name(player.profession_tier(id)), 12, UiStil.TEXT_SCHWACH))
	oben.add_child(_label("  %d / %d" % [level, Game.MAX_PROFESSION_LEVEL], 15, UiStil.SILBER_HELL))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.001
	bar.custom_minimum_size = Vector2(0, 6)
	var maxed := level >= Game.MAX_PROFESSION_LEVEL
	bar.value = 1.0 if maxed else float(xp) / Game.xp_to_next(level)
	box.add_child(bar)
	feld.tooltip_text = "Skill %d (max.)" % level if maxed else "Skill %d  ·  %d / %d EP bis zum nächsten Punkt" % [
		level, xp, Game.xp_to_next(level)]
	if gruppe == "gathering":
		feld.tooltip_text += "\nAufspüren bis Tier %s" % Game.tier_name(player.track_tier(id)) \
			if player.track_tier(id) > 0 else "\nAufspüren ab Skill %d" % Game.TRACK_OFFSET
		feld.tooltip_text += "\nAbbaukraft: %d" % roundi(player.get_tool_power(id))
	elif gruppe == "refining":
		feld.tooltip_text += "\nBonus-Ausbeute: %d %%" % roundi(player.refining_bonus_chance(id) * 100.0)
	return feld


# ================= Ruf =================

func _ruf_seite() -> Control:
	_ruf_reihe = HBoxContainer.new()
	_ruf_reihe.add_theme_constant_override("separation", 28)
	return _ruf_reihe


func _ruf_fuellen() -> void:
	_leeren(_ruf_reihe)
	var links := _spalte(_ruf_reihe, "Fraktionen")
	for f in FRAKTIONEN:
		var punkte := int(player.ansehen_fraktion.get(f[0], 0))
		var feld := PanelContainer.new()
		feld.add_theme_stylebox_override("panel", UiStil.feld(8))
		var reihe := HBoxContainer.new()
		reihe.add_theme_constant_override("separation", 12)
		feld.add_child(reihe)
		var wappen := Wappen.new()
		wappen.farbe = f[2]
		wappen.custom_minimum_size = Vector2(26, 30)
		reihe.add_child(wappen)
		var namen := VBoxContainer.new()
		namen.add_theme_constant_override("separation", 0)
		namen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		namen.add_child(_label(f[0], 16, f[2].lerp(UiStil.TEXT, 0.35)))
		namen.add_child(_label("Fraktion von %s" % f[1], 12, UiStil.TEXT_SCHWACH))
		reihe.add_child(namen)
		var stand := _label("%d Ansehen" % punkte if punkte > 0 else "kein Mitglied", 14,
			UiStil.SILBER_HELL if punkte > 0 else UiStil.TEXT_SCHWACH)
		stand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		reihe.add_child(stand)
		links.add_child(feld)
	links.add_child(_label("Beitritt, fünf Ränge und Fraktionsshop kommen mit Meilenstein M9.", 12, UiStil.TEXT_SCHWACH))

	var rechts := _spalte(_ruf_reihe, "Regionen")
	var regionen: Array = player.ansehen_region.keys()
	if regionen.is_empty():
		var leer := _label("Noch kein Regionsansehen. Quests und besiegte Monster in einer Region bringen Ansehen.", 13, UiStil.TEXT_SCHWACH)
		leer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rechts.add_child(leer)
	for r in regionen:
		var feld := PanelContainer.new()
		feld.add_theme_stylebox_override("panel", UiStil.feld(8))
		var reihe := HBoxContainer.new()
		feld.add_child(reihe)
		var n := _label(String(r).capitalize(), 16, UiStil.TEXT)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reihe.add_child(n)
		reihe.add_child(_label("%d Ansehen" % int(player.ansehen_region[r]), 14, UiStil.SILBER_HELL))
		rechts.add_child(feld)
	var stufen := _label("Stufen bis 20: auf 3 Auto-Fill aus dem Lager, auf 5 Hausrecht, auf 10 regionsübergreifendes Lager, "
		+ "dazwischen je ein Bonus nach Wahl. Kommt mit Meilenstein M9.", 12, UiStil.TEXT_SCHWACH)
	stufen.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rechts.add_child(stufen)


# ================= Biografie =================

func _bio_seite() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_bio_reihe = HBoxContainer.new()
	_bio_reihe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bio_reihe.add_theme_constant_override("separation", 28)
	scroll.add_child(_bio_reihe)
	return scroll


func _bio_fuellen() -> void:
	_leeren(_bio_reihe)
	var gewicht: float = player.inventory.weight()
	var allgemein := [
		["Level", "%d" % player.char_level],
		["Erfahrung", "%d / %d" % [player.char_xp, Game.char_xp_to_next(player.char_level)] if player.char_level < Game.MAX_CHAR_LEVEL else "max."],
		["Gold", "%d" % player.gold],
		["Gespielte Zeit", SaveGame.spielzeit_text(Game.spielzeit)],
		["Tag", "%d   (%02d:%02d Uhr)" % [Game.day, int(Game.time_of_day), int(fmod(Game.time_of_day, 1.0) * 60.0)]],
		["Aktive Waffe", String(Game.weapon_def(player.weapon_type).get("name", player.weapon_type))],
		["Tragelast", "%.1f / %.0f kg" % [gewicht, player.inventory.capacity]],
		["Rüstungsklasse", RuestungsKlasse.text(player)],
	]
	var kampf := [
		["Leben", "%d / %d" % [roundi(player.health), roundi(player.max_health)]],
		["Ausdauer", "%d" % roundi(player.max_stamina)],
		["Rüstung", "%d" % roundi(player.armor)],
		["Schadensfaktor", "%d %%" % roundi(player.damage_mult * 100.0)],
		["Kritische Trefferchance", "%d %%" % roundi(player.crit_chance * 100.0)],
		["Blutungschance", "%d %%" % roundi(player.bleed_chance * 100.0)],
		["Blockstärke", "%d" % roundi(player.block_power)],
	]
	for stat in ["crit_damage", "attack_speed", "cooldown_pct", "stamina_regen_pct", "damage_reduction", "move_speed_pct",
			"lifesteal", "dodge_cost_pct", "block_pct", "reload_pct", "heavy"]:
		var v: float = player.bonus(stat)
		if absf(v) > 0.0001:
			kampf.append([String(Game.STAT_NAMES.get(stat, stat)), "%+d %%" % roundi(v * 100.0)])
	var attribute := []
	for id in Game.attribute_ids():
		var def := Game.attribute_def(id)
		attribute.append([String(def.get("name", id)), "%d" % player.attribute_value(id)])
	var berufe_summe := 0
	for id in Game.professions:
		berufe_summe += player.get_profession_level(id)
	var meister := 0
	for t in player.masteries:
		meister += int(player.masteries[t]["level"])
	var fortschritt := [
		["Berufsskill gesamt", "%d" % berufe_summe],
		["Waffenränge gesamt", "%d" % meister],
		["Abgeschlossene Quests", "%d" % (player.quests.erledigt.size() if player.quests else 0)],
		["Blaupausen", "%d" % player.blaupausen.size()],
	]
	_bio_abschnitte(_spalte(_bio_reihe, ""), [["Allgemein", allgemein], ["Fortschritt", fortschritt]])
	_bio_abschnitte(_spalte(_bio_reihe, ""), [["Kampf", kampf]])
	_bio_abschnitte(_spalte(_bio_reihe, ""), [["Attribute", attribute]])


func _bio_abschnitte(spalte: VBoxContainer, abschnitte: Array) -> void:
	for a in abschnitte:
		var t := UiStil.titel(a[0], 20)
		t.theme_type_variation = "Untertitel"
		spalte.add_child(t)
		spalte.add_child(UiStil.trenner())
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 14)
		g.add_theme_constant_override("v_separation", 4)
		for zeile in a[1]:
			var n := _label(String(zeile[0]), 14, UiStil.TEXT_SCHWACH)
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g.add_child(n)
			var w := _label(String(zeile[1]), 14, UiStil.SILBER_HELL)
			w.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			g.add_child(w)
		spalte.add_child(g)
		var abstand := Control.new()
		abstand.custom_minimum_size = Vector2(0, 8)
		spalte.add_child(abstand)


# ================= Hilfen =================

## Spalte mit Untertitel und Zierlinie (titel "" = ohne Kopf).
func _spalte(eltern: Control, titel: String) -> VBoxContainer:
	var spalte := VBoxContainer.new()
	spalte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spalte.add_theme_constant_override("separation", 7)
	eltern.add_child(spalte)
	if titel != "":
		var t := UiStil.titel(titel, 21)
		t.theme_type_variation = "Untertitel"
		spalte.add_child(t)
		spalte.add_child(UiStil.trenner())
	return spalte


func _leeren(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Kleines Wappenschild in der Fraktionsfarbe
class Wappen extends Control:
	var farbe := Color.WHITE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var p := PackedVector2Array([Vector2(1, 1), Vector2(w - 1, 1), Vector2(w - 1, h * 0.55), Vector2(w * 0.5, h - 1), Vector2(1, h * 0.55)])
		draw_colored_polygon(p, UiStil.SILBER)
		var q := PackedVector2Array([Vector2(4, 4), Vector2(w - 4, 4), Vector2(w - 4, h * 0.53), Vector2(w * 0.5, h - 5), Vector2(4, h * 0.53)])
		draw_colored_polygon(q, farbe.darkened(0.15))
		draw_line(Vector2(w * 0.5, 6), Vector2(w * 0.5, h - 8), Color(1, 1, 1, 0.25), 1.5)
