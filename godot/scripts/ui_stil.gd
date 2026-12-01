class_name UiStil
extends RefCounted
## Gemeinsamer Stil aller Menüs: dunkles, gebürstetes Metall mit Silberrahmen,
## Verzierungen an den Ecken und in den Mitten der Rahmenseiten.
## UiStil.thema() gibt das Theme für alle Fenster, UiStil.fenster() den großen Rahmen,
## UiStil.fenster_aufbauen() baut Abdunklung + Rahmen + Titel für ein Fenster.

const SILBER := Color(0.80, 0.82, 0.86)
const SILBER_HELL := Color(0.93, 0.95, 0.98)
const SILBER_DUNKEL := Color(0.42, 0.44, 0.49)
const SCHATTEN := Color(0.01, 0.01, 0.02, 0.75)
const EDELSTEIN := Color(0.16, 0.22, 0.34) # dunkles Stahlblau in den Mittelstücken
const TITEL := Color(0.92, 0.94, 0.97) # Überschriften
const TEXT := Color(0.84, 0.85, 0.88)
const TEXT_SCHWACH := Color(0.56, 0.58, 0.62)
const AKZENT := Color(0.62, 0.78, 0.98) # Hervorhebung (gewählt, nächste Schwelle …)
const GUT := Color(0.55, 0.92, 0.6)
const SCHLECHT := Color(0.95, 0.45, 0.4)
const SCHRIFTEN_TITEL := ["Palatino Linotype", "Book Antiqua", "Georgia", "Cambria", "DejaVu Serif", "serif"]

static var _metall: ImageTexture
static var _thema: Theme


## Gebürstetes dunkles Metall, einmal berechnet und gekachelt gezeichnet.
static func metall_textur() -> ImageTexture:
	if _metall:
		return _metall
	var n := 256
	var grob := FastNoiseLite.new()
	grob.seed = 11
	grob.frequency = 0.012
	grob.fractal_octaves = 3
	var strich := FastNoiseLite.new()
	strich.seed = 5
	strich.noise_type = FastNoiseLite.TYPE_VALUE
	strich.frequency = 0.5
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			# Bürstenstriche: entlang x stark gestreckt
			var s := strich.get_noise_2d(x * 0.02, y * 1.0) * 0.5 + strich.get_noise_2d(x * 0.06, y * 2.3) * 0.25
			var g := grob.get_noise_2d(x, y)
			var v := 0.115 + s * 0.035 + g * 0.03
			img.set_pixel(x, y, Color(v * 0.96, v * 0.98, v * 1.06))
	_metall = ImageTexture.create_from_image(img)
	return _metall


static var _schrift_titel: SystemFont


static func schrift_titel() -> Font:
	if _schrift_titel == null:
		_schrift_titel = SystemFont.new()
		_schrift_titel.font_names = PackedStringArray(SCHRIFTEN_TITEL)
		_schrift_titel.font_weight = 600
	return _schrift_titel


## Großer Fensterrahmen mit Verzierungen.
static func fenster(rand := 26.0) -> StyleBox:
	var s := MetallBox.new()
	s.art = "fenster"
	s.set_content_margin_all(rand)
	return s


## Schlichtes vertieftes Feld für Listen und Abschnitte innerhalb eines Fensters.
static func feld(rand := 10.0, hervorgehoben := false) -> StyleBox:
	var s := MetallBox.new()
	s.art = "feld"
	s.zustand = "hover" if hervorgehoben else "normal"
	s.set_content_margin_all(rand)
	return s


static func knopf(zustand := "normal") -> StyleBox:
	var s := MetallBox.new()
	s.art = "knopf"
	s.zustand = zustand
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


static func reiter(zustand := "normal") -> StyleBox:
	var s := MetallBox.new()
	s.art = "reiter"
	s.zustand = zustand
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	return s


static func _flach(bg: Color, rand_farbe: Color, breite := 1, radius := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = rand_farbe
	s.set_border_width_all(breite)
	s.set_corner_radius_all(radius)
	return s


static func thema() -> Theme:
	if _thema:
		return _thema
	var t := Theme.new()
	t.default_font_size = 15
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.5))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)

	# Überschriften: Label mit theme_type_variation = "Titel"
	t.add_type("Titel")
	t.set_type_variation("Titel", "Label")
	t.set_font("font", "Titel", schrift_titel())
	t.set_font_size("font_size", "Titel", 28)
	t.set_color("font_color", "Titel", TITEL)
	t.set_color("font_outline_color", "Titel", Color(0, 0, 0, 0.8))
	t.set_constant("outline_size", "Titel", 4)
	t.add_type("Untertitel")
	t.set_type_variation("Untertitel", "Label")
	t.set_font("font", "Untertitel", schrift_titel())
	t.set_font_size("font_size", "Untertitel", 19)
	t.set_color("font_color", "Untertitel", SILBER)

	t.set_stylebox("panel", "PanelContainer", feld())
	t.set_stylebox("panel", "Panel", feld())

	for typ in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", typ, knopf("normal"))
		t.set_stylebox("hover", typ, knopf("hover"))
		t.set_stylebox("pressed", typ, knopf("pressed"))
		t.set_stylebox("hover_pressed", typ, knopf("pressed"))
		t.set_stylebox("disabled", typ, knopf("disabled"))
		t.set_stylebox("focus", typ, StyleBoxEmpty.new())
		t.set_color("font_color", typ, TEXT)
		t.set_color("font_hover_color", typ, SILBER_HELL)
		t.set_color("font_pressed_color", typ, AKZENT)
		t.set_color("font_hover_pressed_color", typ, AKZENT)
		t.set_color("font_focus_color", typ, TEXT)
		t.set_color("font_disabled_color", typ, Color(0.4, 0.41, 0.44))
	# Große Menüknöpfe (Hauptmenü, Pause): theme_type_variation = "MenueKnopf"
	t.add_type("MenueKnopf")
	t.set_type_variation("MenueKnopf", "Button")
	t.set_font("font", "MenueKnopf", schrift_titel())
	t.set_font_size("font_size", "MenueKnopf", 21)

	# Reiter (TabBar/TabContainer und eigene Reiterknöpfe "Reiter")
	for typ in ["TabContainer", "TabBar"]:
		t.set_stylebox("tab_selected", typ, reiter("pressed"))
		t.set_stylebox("tab_hovered", typ, reiter("hover"))
		t.set_stylebox("tab_unselected", typ, reiter("normal"))
		t.set_stylebox("tab_disabled", typ, reiter("disabled"))
		t.set_stylebox("tab_focus", typ, StyleBoxEmpty.new())
		t.set_color("font_selected_color", typ, SILBER_HELL)
		t.set_color("font_hovered_color", typ, SILBER_HELL)
		t.set_color("font_unselected_color", typ, TEXT_SCHWACH)
		t.set_font("font", typ, schrift_titel())
		t.set_font_size("font_size", typ, 17)
	t.set_stylebox("panel", "TabContainer", feld(14))
	t.add_type("Reiter")
	t.set_type_variation("Reiter", "Button")
	t.set_stylebox("normal", "Reiter", reiter("normal"))
	t.set_stylebox("hover", "Reiter", reiter("hover"))
	t.set_stylebox("pressed", "Reiter", reiter("pressed"))
	t.set_stylebox("hover_pressed", "Reiter", reiter("pressed"))
	t.set_stylebox("disabled", "Reiter", reiter("disabled"))
	t.set_font("font", "Reiter", schrift_titel())
	t.set_font_size("font_size", "Reiter", 17)
	t.set_color("font_color", "Reiter", TEXT_SCHWACH)
	t.set_color("font_pressed_color", "Reiter", SILBER_HELL)
	t.set_color("font_hover_pressed_color", "Reiter", SILBER_HELL)

	# Leisten
	var leiste_bg := _flach(Color(0.03, 0.03, 0.04, 0.9), SILBER_DUNKEL)
	leiste_bg.set_content_margin_all(0)
	t.set_stylebox("background", "ProgressBar", leiste_bg)
	var leiste := _flach(Color(0.7, 0.73, 0.79), Color(0, 0, 0, 0), 0)
	t.set_stylebox("fill", "ProgressBar", leiste)
	t.set_color("font_color", "ProgressBar", TEXT)

	# Eingabefelder
	var eingabe := _flach(Color(0.03, 0.03, 0.04, 0.85), SILBER_DUNKEL)
	eingabe.set_content_margin_all(6)
	t.set_stylebox("normal", "LineEdit", eingabe)
	t.set_stylebox("normal", "TextEdit", eingabe)
	var eingabe_fokus := _flach(Color(0.04, 0.04, 0.06, 0.9), SILBER)
	eingabe_fokus.set_content_margin_all(6)
	t.set_stylebox("focus", "LineEdit", eingabe_fokus)
	t.set_stylebox("focus", "TextEdit", eingabe_fokus)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_color", "TextEdit", TEXT)

	# Bildlaufleisten
	for typ in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", typ, _flach(Color(0, 0, 0, 0.35), Color(0, 0, 0, 0), 0, 3))
		t.set_stylebox("grabber", typ, _flach(SILBER_DUNKEL, Color(0, 0, 0, 0), 0, 3))
		t.set_stylebox("grabber_highlight", typ, _flach(SILBER, Color(0, 0, 0, 0), 0, 3))
		t.set_stylebox("grabber_pressed", typ, _flach(SILBER_HELL, Color(0, 0, 0, 0), 0, 3))

	# Schieberegler
	var bahn := _flach(Color(0.03, 0.03, 0.04), SILBER_DUNKEL, 1, 2)
	bahn.content_margin_top = 3
	bahn.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", bahn)
	var gefuellt := _flach(SILBER_DUNKEL, Color(0, 0, 0, 0), 0, 2)
	gefuellt.content_margin_top = 3
	gefuellt.content_margin_bottom = 3
	t.set_stylebox("grabber_area", "HSlider", gefuellt)
	t.set_stylebox("grabber_area_highlight", "HSlider", gefuellt)
	t.set_icon("grabber", "HSlider", _raute_icon(16, SILBER))
	t.set_icon("grabber_highlight", "HSlider", _raute_icon(16, SILBER_HELL))

	# Tooltips und Ausklapplisten
	var tipp := feld(10, true)
	t.set_stylebox("panel", "TooltipPanel", tipp)
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", 14)
	var popup := feld(6, true)
	t.set_stylebox("panel", "PopupMenu", popup)
	t.set_stylebox("hover", "PopupMenu", _flach(Color(0.3, 0.32, 0.38, 0.6), Color(0, 0, 0, 0), 0))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", SILBER_HELL)
	t.set_stylebox("panel", "PopupPanel", popup)

	# Häkchen
	t.set_icon("checked", "CheckBox", _haken_icon(true))
	t.set_icon("unchecked", "CheckBox", _haken_icon(false))
	t.set_icon("checked", "CheckButton", _haken_icon(true))
	t.set_icon("unchecked", "CheckButton", _haken_icon(false))
	for typ in ["CheckBox", "CheckButton"]:
		for z in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			t.set_stylebox(z, typ, StyleBoxEmpty.new())
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_color("font_hover_color", "CheckBox", SILBER_HELL)
	t.set_color("font_pressed_color", "CheckBox", TEXT)
	t.set_color("font_hover_pressed_color", "CheckBox", SILBER_HELL)
	_thema = t
	return t


static func _raute_icon(g: int, farbe: Color) -> ImageTexture:
	var img := Image.create(g, g, false, Image.FORMAT_RGBA8)
	var m := (g - 1) * 0.5
	for y in g:
		for x in g:
			var d: float = abs(x - m) + abs(y - m)
			if d <= m:
				var c := farbe if d < m - 1.5 else Color(0.05, 0.05, 0.06)
				img.set_pixel(x, y, c.lightened(0.25) if (y < m and d < m - 1.5) else c)
	return ImageTexture.create_from_image(img)


static func _haken_icon(an: bool) -> ImageTexture:
	var g := 18
	var img := Image.create(g, g, false, Image.FORMAT_RGBA8)
	for y in g:
		for x in g:
			var rand := x < 2 or y < 2 or x >= g - 2 or y >= g - 2
			if rand:
				img.set_pixel(x, y, SILBER_DUNKEL if (x + y) % 2 == 0 or true else SILBER)
			else:
				img.set_pixel(x, y, Color(0.03, 0.03, 0.04))
			var d: float = abs(x - 8.5) + abs(y - 8.5)
			if an and d <= 4.5:
				img.set_pixel(x, y, SILBER_HELL if y < 8.5 else SILBER)
	return ImageTexture.create_from_image(img)


## Baut den Grundaufbau eines Menüfensters in `wurzel` (ein Control über den ganzen Bildschirm):
## Abdunklung, Rahmen mit der halben Größe `halb` um die Bildschirmmitte (nach unten versetzt um `versatz`).
## Gibt den PanelContainer zurück, der Inhalt kommt als dessen einziges Kind hinein.
static func fenster_aufbauen(wurzel: Control, halb: Vector2, versatz := 30.0, abdunkeln := 0.55) -> PanelContainer:
	wurzel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wurzel.mouse_filter = Control.MOUSE_FILTER_STOP
	wurzel.theme = thema()
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.01, abdunkeln)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wurzel.add_child(dim)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -halb.x
	panel.offset_right = halb.x
	panel.offset_top = -halb.y + versatz
	panel.offset_bottom = halb.y + versatz
	panel.add_theme_stylebox_override("panel", fenster())
	wurzel.add_child(panel)
	return panel


static func titel(text: String, groesse := 28) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = "Titel"
	if groesse != 28:
		l.add_theme_font_size_override("font_size", groesse)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Waagerechte Zierlinie mit Raute in der Mitte (Trenner unter Überschriften).
static func trenner(breite := 0.0) -> Control:
	var c := Zierlinie.new()
	c.custom_minimum_size = Vector2(breite, 14)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL if breite <= 0.0 else Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


class Zierlinie extends Control:
	func _draw() -> void:
		var m := size * 0.5
		var w := size.x
		draw_line(Vector2(0, m.y), Vector2(w, m.y), Color(0, 0, 0, 0.6), 3.0)
		var punkte := PackedVector2Array([Vector2(0, m.y), Vector2(m.x - 10, m.y)])
		draw_polyline(punkte, SILBER_DUNKEL, 1.0, true)
		draw_polyline(PackedVector2Array([Vector2(m.x + 10, m.y), Vector2(w, m.y)]), SILBER_DUNKEL, 1.0, true)
		draw_line(Vector2(w * 0.15, m.y), Vector2(m.x - 10, m.y), SILBER, 1.0, true)
		draw_line(Vector2(m.x + 10, m.y), Vector2(w * 0.85, m.y), SILBER, 1.0, true)
		var r := PackedVector2Array([m + Vector2(0, -6), m + Vector2(7, 0), m + Vector2(0, 6), m + Vector2(-7, 0)])
		draw_colored_polygon(r, SILBER)
		draw_colored_polygon(PackedVector2Array([m + Vector2(0, -2.5), m + Vector2(3, 0), m + Vector2(0, 2.5), m + Vector2(-3, 0)]), EDELSTEIN)


## Eigene StyleBox: zeichnet Metallfläche, Silberrahmen und Verzierungen.
## art: fenster (großer Rahmen mit Zier an Ecken und Seitenmitten), feld, knopf, reiter.
## zustand: normal, hover, pressed, disabled.
class MetallBox extends StyleBox:
	var art := "fenster"
	var zustand := "normal"

	func _draw(ci: RID, r: Rect2) -> void:
		match art:
			"fenster":
				_fenster(ci, r)
			"feld":
				_feld(ci, r)
			_:
				_knopf(ci, r)

	# ---------- Grundlagen ----------

	func _flaeche(ci: RID, r: Rect2, hell: float, alpha := 1.0) -> void:
		var mod := Color(hell, hell, hell, alpha)
		RenderingServer.canvas_item_add_texture_rect(ci, r, UiStil.metall_textur().get_rid(), true, mod)
		# Licht von oben: oben etwas heller, unten dunkler
		var oben := Color(1, 1, 1, 0.045 * alpha)
		var unten := Color(0, 0, 0, 0.30 * alpha)
		RenderingServer.canvas_item_add_polygon(ci, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
			PackedColorArray([oben, oben, unten, unten]))

	func _vignette(ci: RID, r: Rect2, b: float, staerke: float) -> void:
		var d := Color(0, 0, 0, staerke)
		var k := Color(0, 0, 0, 0)
		var a := r.position
		var e := r.end
		var quads := [
			[Vector2(a.x, a.y), Vector2(e.x, a.y), Vector2(e.x - b, a.y + b), Vector2(a.x + b, a.y + b)],
			[Vector2(a.x, e.y), Vector2(a.x + b, e.y - b), Vector2(e.x - b, e.y - b), Vector2(e.x, e.y)],
			[Vector2(a.x, a.y), Vector2(a.x + b, a.y + b), Vector2(a.x + b, e.y - b), Vector2(a.x, e.y)],
			[Vector2(e.x, a.y), Vector2(e.x, e.y), Vector2(e.x - b, e.y - b), Vector2(e.x - b, a.y + b)],
		]
		var farben := [[d, d, k, k], [d, k, k, d], [d, k, k, d], [d, d, k, k]]
		for i in 4:
			RenderingServer.canvas_item_add_polygon(ci, PackedVector2Array(quads[i]), PackedColorArray(farben[i]))

	## Rechteckrahmen mit Lichtkante: oben/links hell, unten/rechts dunkel.
	func _kante(ci: RID, r: Rect2, breite: float, hell: Color, dunkel: Color) -> void:
		var a := r.position
		var e := r.end
		RenderingServer.canvas_item_add_line(ci, Vector2(a.x, a.y), Vector2(e.x, a.y), hell, breite, true)
		RenderingServer.canvas_item_add_line(ci, Vector2(a.x, a.y), Vector2(a.x, e.y), hell.lerp(dunkel, 0.35), breite, true)
		RenderingServer.canvas_item_add_line(ci, Vector2(a.x, e.y), Vector2(e.x, e.y), dunkel, breite, true)
		RenderingServer.canvas_item_add_line(ci, Vector2(e.x, a.y), Vector2(e.x, e.y), dunkel.lerp(hell, 0.2), breite, true)

	func _raute(ci: RID, m: Vector2, rx: float, ry: float, farbe: Color, rand := true) -> void:
		var p := PackedVector2Array([m + Vector2(0, -ry), m + Vector2(rx, 0), m + Vector2(0, ry), m + Vector2(-rx, 0)])
		if rand:
			var s := PackedVector2Array([m + Vector2(0, -ry - 1.5), m + Vector2(rx + 1.5, 0), m + Vector2(0, ry + 1.5), m + Vector2(-rx - 1.5, 0)])
			RenderingServer.canvas_item_add_polygon(ci, s, PackedColorArray([SCHATTEN]))
		RenderingServer.canvas_item_add_polygon(ci, p, PackedColorArray([farbe.lightened(0.3), farbe, farbe.darkened(0.45), farbe.darkened(0.1)]))

	# ---------- Fenster ----------

	func _fenster(ci: RID, r: Rect2) -> void:
		_flaeche(ci, r.grow(-2), 1.0, 1.0)
		_vignette(ci, r.grow(-4), 40.0, 0.45)
		# Rahmen: dunkle Außenkante, Silberband, dunkle Fuge, feine innere Silberlinie
		_kante(ci, r.grow(-1.5), 3.0, Color(0.02, 0.02, 0.03), Color(0.02, 0.02, 0.03))
		_kante(ci, r.grow(-4.0), 3.0, SILBER_HELL, SILBER_DUNKEL)
		_kante(ci, r.grow(-6.5), 1.5, Color(0.03, 0.03, 0.04), Color(0.03, 0.03, 0.04))
		_kante(ci, r.grow(-9.5), 1.0, SILBER.darkened(0.15), SILBER_DUNKEL.darkened(0.3))
		# Verzierungen
		var a := r.position + Vector2(4, 4)
		var e := r.end - Vector2(4, 4)
		var ecken := [
			Transform2D(Vector2(1, 0), Vector2(0, 1), a),
			Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2(e.x, a.y)),
			Transform2D(Vector2(1, 0), Vector2(0, -1), Vector2(a.x, e.y)),
			Transform2D(Vector2(-1, 0), Vector2(0, -1), e),
		]
		for tf in ecken:
			RenderingServer.canvas_item_add_set_transform(ci, tf)
			_ecke(ci)
		var m := r.get_center()
		if r.size.x > 260:
			RenderingServer.canvas_item_add_set_transform(ci, Transform2D(0.0, Vector2(m.x, a.y)))
			_mitte(ci)
			RenderingServer.canvas_item_add_set_transform(ci, Transform2D(PI, Vector2(m.x, e.y)))
			_mitte(ci)
		if r.size.y > 260:
			RenderingServer.canvas_item_add_set_transform(ci, Transform2D(-PI / 2.0, Vector2(a.x, m.y)))
			_mitte(ci)
			RenderingServer.canvas_item_add_set_transform(ci, Transform2D(PI / 2.0, Vector2(e.x, m.y)))
			_mitte(ci)
		RenderingServer.canvas_item_add_set_transform(ci, Transform2D.IDENTITY)

	## Ranke: gerade Linie, die am Ende nach innen einrollt.
	func _ranke(start: Vector2, ende: Vector2, mitte: Vector2, r0: float, r1: float, w0: float, w1: float) -> PackedVector2Array:
		var p := PackedVector2Array([start, ende])
		var n := 18
		for i in range(1, n + 1):
			var t := float(i) / n
			var w: float = lerp(w0, w1, t)
			var rr: float = lerp(r0, r1, t)
			p.append(mitte + Vector2(cos(w), sin(w)) * rr)
		return p

	func _zier_linie(ci: RID, p: PackedVector2Array, breite: float) -> void:
		var schatten := PackedVector2Array()
		for q in p:
			schatten.append(q + Vector2(1.2, 1.6))
		RenderingServer.canvas_item_add_polyline(ci, schatten, PackedColorArray([SCHATTEN]), breite + 1.5, true)
		RenderingServer.canvas_item_add_polyline(ci, p, PackedColorArray([SILBER]), breite, true)

	func _punkt(ci: RID, m: Vector2, r: float) -> void:
		RenderingServer.canvas_item_add_circle(ci, m + Vector2(1, 1.4), r + 1.0, SCHATTEN, true)
		RenderingServer.canvas_item_add_circle(ci, m, r, SILBER, true)
		RenderingServer.canvas_item_add_circle(ci, m - Vector2(r * 0.3, r * 0.3), r * 0.4, SILBER_HELL, true)

	## Eckverzierung, Ecke im Ursprung, Innenseite in +x/+y.
	func _ecke(ci: RID) -> void:
		# Ranken entlang beider Kanten, eingerollt nach innen
		_zier_linie(ci, _ranke(Vector2(18, 3), Vector2(48, 3), Vector2(48, 10), 7.0, 2.5, -PI / 2.0, PI * 1.1), 2.4)
		_zier_linie(ci, _ranke(Vector2(3, 18), Vector2(3, 48), Vector2(10, 48), 7.0, 2.5, PI, -PI * 0.6), 2.4)
		# kleine Blätter auf den Ranken
		_raute(ci, Vector2(30, 3), 5.0, 3.0, SILBER)
		_raute(ci, Vector2(3, 30), 3.0, 5.0, SILBER)
		# Ranke in die Diagonale
		_zier_linie(ci, _ranke(Vector2(14, 14), Vector2(20, 20), Vector2(24, 18), 5.0, 1.5, PI * 0.75, PI * 2.6), 1.8)
		# Eckstück mit Stein
		_raute(ci, Vector2(6, 6), 15.0, 15.0, SILBER)
		_raute(ci, Vector2(6, 6), 9.0, 9.0, SILBER_DUNKEL, false)
		_raute(ci, Vector2(6, 6), 6.0, 6.0, EDELSTEIN, false)
		RenderingServer.canvas_item_add_circle(ci, Vector2(4.5, 4.0), 1.6, Color(0.8, 0.88, 1.0, 0.8), true)
		_punkt(ci, Vector2(60, 7), 2.2)
		_punkt(ci, Vector2(7, 60), 2.2)

	## Mittelverzierung, Rahmenmitte im Ursprung, Innenseite in +y.
	func _mitte(ci: RID) -> void:
		for s in [-1.0, 1.0]:
			_zier_linie(ci, _ranke(Vector2(14 * s, 0), Vector2(40 * s, 0), Vector2(40 * s, 7), 7.0, 2.5,
				-PI / 2.0, (-PI / 2.0) + s * PI * 1.6), 2.4)
			_zier_linie(ci, _ranke(Vector2(10 * s, 10), Vector2(16 * s, 16), Vector2(20 * s, 13), 4.0, 1.5,
				PI / 2.0 + s * 0.6, PI / 2.0 + s * (0.6 - PI * 1.7)), 1.6)
			_punkt(ci, Vector2(54 * s, 2), 2.0)
			_raute(ci, Vector2(26 * s, 0), 4.5, 2.6, SILBER)
		# Spitze nach innen und Stein
		var spitze := PackedVector2Array([Vector2(0, -12), Vector2(13, 2), Vector2(0, 22), Vector2(-13, 2)])
		var sch := PackedVector2Array()
		for q in spitze:
			sch.append(q * 1.12 + Vector2(1, 1.5))
		RenderingServer.canvas_item_add_polygon(ci, sch, PackedColorArray([SCHATTEN]))
		RenderingServer.canvas_item_add_polygon(ci, spitze, PackedColorArray([SILBER_HELL, SILBER, SILBER_DUNKEL, SILBER.darkened(0.1)]))
		_raute(ci, Vector2(0, 3), 7.5, 11.0, SILBER_DUNKEL, false)
		_raute(ci, Vector2(0, 3), 5.0, 8.0, EDELSTEIN, false)
		RenderingServer.canvas_item_add_circle(ci, Vector2(-1.5, -0.5), 1.6, Color(0.8, 0.88, 1.0, 0.8), true)

	# ---------- Felder und Knöpfe ----------

	func _feld(ci: RID, r: Rect2) -> void:
		RenderingServer.canvas_item_add_rect(ci, r, Color(0.0, 0.0, 0.01, 0.42))
		_vignette(ci, r, minf(14.0, r.size.y * 0.3), 0.35)
		var hell := SILBER_DUNKEL if zustand == "normal" else SILBER
		_kante(ci, r.grow(-0.5), 1.0, Color(0, 0, 0, 0.8), hell.darkened(0.2))
		_kante(ci, r.grow(-1.5), 1.0, Color(hell, 0.35), Color(0, 0, 0, 0.0))
		if r.size.x > 40 and r.size.y > 24:
			for p in [r.position + Vector2(3, 3), Vector2(r.end.x - 3, r.position.y + 3), Vector2(r.position.x + 3, r.end.y - 3), r.end - Vector2(3, 3)]:
				_raute(ci, p, 3.0, 3.0, hell, false)

	func _knopf(ci: RID, r: Rect2) -> void:
		var hell := 1.0
		var rand_hell := SILBER_DUNKEL.lerp(SILBER, 0.35)
		var rand_dunkel := Color(0.16, 0.17, 0.19)
		match zustand:
			"hover":
				hell = 1.45
				rand_hell = SILBER_HELL
				rand_dunkel = SILBER_DUNKEL
			"pressed":
				hell = 0.8
				rand_hell = SILBER
				rand_dunkel = SILBER_DUNKEL
			"disabled":
				hell = 0.6
				rand_hell = Color(0.28, 0.29, 0.31)
				rand_dunkel = Color(0.12, 0.12, 0.13)
		_flaeche(ci, r.grow(-1), hell)
		if zustand == "pressed":
			# leicht bläulicher Schimmer für den gewählten Reiter / gedrückten Knopf
			RenderingServer.canvas_item_add_rect(ci, r.grow(-2), Color(0.45, 0.6, 0.9, 0.08))
		_kante(ci, r.grow(-0.5), 1.0, Color(0, 0, 0, 0.9), Color(0, 0, 0, 0.9))
		_kante(ci, r.grow(-2.0), 1.5, rand_hell, rand_dunkel)
		if art == "reiter" and zustand == "pressed":
			# Leuchtende Unterkante beim gewählten Reiter
			RenderingServer.canvas_item_add_line(ci, Vector2(r.position.x + 6, r.end.y - 3), Vector2(r.end.x - 6, r.end.y - 3), AKZENT, 2.0, true)
		if r.size.y >= 26 and r.size.x >= 60:
			var y := r.get_center().y
			_raute(ci, Vector2(r.position.x + 2, y), 4.0, 6.0, rand_hell)
			_raute(ci, Vector2(r.end.x - 2, y), 4.0, 6.0, rand_hell)


## Rückfrage im Menüstil über `eltern` (z. B. „Wirklich beenden?“). `ja` wird beim Bestätigen aufgerufen.
static func rueckfrage(eltern: Control, text: String, ja_text: String, ja: Callable, nein_text := "Abbrechen") -> Control:
	var wurzel := Control.new()
	wurzel.process_mode = Node.PROCESS_MODE_ALWAYS
	var panel := fenster_aufbauen(wurzel, Vector2(260, 110), 0.0, 0.45)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(box)
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 17)
	box.add_child(l)
	box.add_child(trenner())
	var reihe := HBoxContainer.new()
	reihe.alignment = BoxContainer.ALIGNMENT_CENTER
	reihe.add_theme_constant_override("separation", 18)
	box.add_child(reihe)
	var ok := Button.new()
	ok.text = ja_text
	ok.custom_minimum_size = Vector2(150, 40)
	ok.pressed.connect(func() -> void:
		wurzel.queue_free()
		ja.call(), CONNECT_DEFERRED)
	reihe.add_child(ok)
	var ab := Button.new()
	ab.text = nein_text
	ab.custom_minimum_size = Vector2(150, 40)
	ab.pressed.connect(wurzel.queue_free, CONNECT_DEFERRED)
	reihe.add_child(ab)
	eltern.add_child(wurzel)
	return wurzel


## Waagerechte Reiterleiste aus Knöpfen (eine Auswahl). `bei_wahl(index)` wird aufgerufen.
static func reiterleiste(namen: Array, bei_wahl: Callable, start := 0) -> HBoxContainer:
	var leiste := HBoxContainer.new()
	leiste.add_theme_constant_override("separation", 6)
	var gruppe := ButtonGroup.new()
	for i in namen.size():
		var b := Button.new()
		b.text = String(namen[i])
		b.theme_type_variation = "Reiter"
		b.toggle_mode = true
		b.button_group = gruppe
		b.button_pressed = i == start
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(bei_wahl.bind(i))
		leiste.add_child(b)
	return leiste
