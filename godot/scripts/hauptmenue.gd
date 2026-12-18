extends Control
## Hauptmenü beim Start: Neues Spiel, Spiel fortsetzen, Spiel laden, Einstellungen, Beenden.
## Liegt über der (angehaltenen) Welt. Meldet die Wahl über `fertig(aktion)`:
## "neu" (Game.SAVE_PATH ist der gewählte, geleerte Platz), "laden" (Game.SAVE_PATH wird geladen)
## oder "sandbox" (Testgelände: Kampf-Bausteine, alles auf Max, kein Speichern).

const SaveGame := preload("res://scripts/save_game.gd")
const SpielstandUI := preload("res://scripts/spielstand_ui.gd")
const EinstellungenUI := preload("res://scripts/einstellungen_ui.gd")

signal fertig(aktion: String)

var _knoepfe: VBoxContainer
var _fortsetzen: Button
var _fortsetzen_info: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiStil.thema()
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dunkel := ColorRect.new()
	dunkel.color = Color(0.01, 0.012, 0.02, 0.72)
	dunkel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dunkel)
	var vignette := Vignette.new()
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vignette)

	var spalte := VBoxContainer.new()
	spalte.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	spalte.anchor_top = 0.12
	spalte.anchor_bottom = 0.12
	spalte.offset_left = -260
	spalte.offset_right = 260
	spalte.grow_vertical = Control.GROW_DIRECTION_END
	spalte.add_theme_constant_override("separation", 6)
	add_child(spalte)
	var name_l := UiStil.titel("MORVANE", 84)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.add_theme_constant_override("outline_size", 10)
	spalte.add_child(name_l)
	spalte.add_child(UiStil.trenner(460))
	var platz := Control.new()
	platz.custom_minimum_size = Vector2(0, 40)
	spalte.add_child(platz)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStil.fenster(40))
	panel.custom_minimum_size = Vector2(420, 0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	spalte.add_child(panel)
	_knoepfe = VBoxContainer.new()
	_knoepfe.add_theme_constant_override("separation", 14)
	panel.add_child(_knoepfe)
	_knoepfe.add_child(_knopf("Neues Spiel", _neues_spiel))
	_fortsetzen = _knopf("Spiel fortsetzen", _weiterspielen)
	_knoepfe.add_child(_fortsetzen)
	_knoepfe.add_child(_knopf("Spiel laden", _laden))
	_knoepfe.add_child(_knopf("Sandbox", func() -> void: fertig.emit("sandbox")))
	_knoepfe.add_child(_knopf("Einstellungen", _einstellungen))
	_knoepfe.add_child(_knopf("Beenden", func() -> void:
		UiStil.rueckfrage(self, "Spiel beenden?", "Beenden", func() -> void: get_tree().quit())))
	_fortsetzen_info = Label.new()
	_fortsetzen_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fortsetzen_info.add_theme_font_size_override("font_size", 13)
	_fortsetzen_info.add_theme_color_override("font_color", UiStil.TEXT_SCHWACH)
	_knoepfe.add_child(_fortsetzen_info)

	var fuss := Label.new()
	fuss.text = "F1 im Spiel: Steuerung"
	fuss.add_theme_color_override("font_color", UiStil.TEXT_SCHWACH)
	fuss.add_theme_font_size_override("font_size", 13)
	fuss.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	fuss.offset_left = -260
	fuss.offset_top = -40
	fuss.offset_right = -24
	fuss.offset_bottom = -16
	fuss.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(fuss)
	_aktualisieren()
	# Für Bilder/Tests: -- --menue laden|neu|einstellungen öffnet gleich die Unterseite
	var args := OS.get_cmdline_user_args()
	var i := args.find("--menue")
	if i >= 0 and i + 1 < args.size():
		match args[i + 1]:
			"laden": _laden()
			"neu": _neues_spiel()
			"einstellungen": _einstellungen()


func _knopf(text: String, aktion: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = "MenueKnopf"
	b.custom_minimum_size = Vector2(0, 52)
	b.pressed.connect(aktion)
	return b


func _aktualisieren() -> void:
	var p := SaveGame.neuester_platz()
	_fortsetzen.disabled = p == 0
	if p == 0:
		_fortsetzen_info.text = "Noch kein Spielstand"
	else:
		var info := SaveGame.info(Game.spielstand_pfad(p))
		_fortsetzen_info.text = "Platz %d · Level %d · %s" % [p, info["level"], info["saved_at"]]


func _weiterspielen() -> void:
	var p := SaveGame.neuester_platz()
	if p > 0:
		Game.SAVE_PATH = Game.spielstand_pfad(p)
		fertig.emit("laden")


func _neues_spiel() -> void:
	# Ohne Spielstände direkt auf Platz 1, sonst Platz wählen lassen
	if SaveGame.neuester_platz() == 0:
		_beginnen(1)
		return
	var liste = SpielstandUI.new()
	liste.modus = "neu"
	liste.gewaehlt.connect(_beginnen, CONNECT_DEFERRED)
	add_child(liste)


func _beginnen(platz: int) -> void:
	Game.SAVE_PATH = Game.spielstand_pfad(platz)
	SaveGame.delete(Game.SAVE_PATH)
	Game.spielzeit = 0.0
	fertig.emit("neu")


func _laden() -> void:
	var liste = SpielstandUI.new()
	liste.modus = "laden"
	liste.gewaehlt.connect(func(platz: int) -> void:
		Game.SAVE_PATH = Game.spielstand_pfad(platz)
		fertig.emit("laden"), CONNECT_DEFERRED)
	liste.geschlossen.connect(_aktualisieren)
	add_child(liste)


func _einstellungen() -> void:
	add_child(EinstellungenUI.new())


class Vignette extends Control:
	func _draw() -> void:
		# Ränder abdunkeln, damit Titel und Menü hervortreten
		var b := size.y * 0.35
		var d := Color(0, 0, 0, 0.75)
		var k := Color(0, 0, 0, 0)
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(b, 0), Vector2(b, size.y), Vector2(0, size.y)]), PackedColorArray([d, k, k, d]))
		draw_polygon(PackedVector2Array([Vector2(size.x - b, 0), Vector2(size.x, 0), size, Vector2(size.x - b, size.y)]), PackedColorArray([k, d, d, k]))
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, b * 0.6), Vector2(0, b * 0.6)]), PackedColorArray([d, d, k, k]))
		draw_polygon(PackedVector2Array([Vector2(0, size.y - b * 0.6), Vector2(size.x, size.y - b * 0.6), size, Vector2(0, size.y)]), PackedColorArray([k, k, d, d]))
