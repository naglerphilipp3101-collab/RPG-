extends Control
## Minimap (oben rechts) und große Karte (M) auf Basis der Übersichtskarte des Weltgenerators.
## Zeigt Spieler mit Blickrichtung, Städte, Dörfer, Dungeons, POIs, Minen und Werkstätten.
## Im Debug-Flug: Klick auf die große Karte springt dorthin.

const SIZE := 230.0
const ZOOMS := [2.0, 4.0, 8.0, 16.0] # Meter pro Bildschirmpixel
const MARKER_STYLE := {
	"stadt": [Color(0.95, 0.72, 0.28), 6.0], "dorf": [Color(0.92, 0.86, 0.58), 4.0],
	"dungeon": [Color(0.85, 0.3, 0.28), 5.0], "poi": [Color(0.45, 0.75, 0.95), 5.0], "mine": [Color(0.65, 0.68, 0.72), 3.5],
}
const WERKSTATT_FARBE := Color(1.0, 0.55, 0.2)

var player = null
var main = null # für Geländehöhe beim Teleport
var texture: Texture2D
var world_size := 8192.0
var markers: Array[Dictionary] = [] # {pos: Vector2(x, z), typ, name}
var werkstaetten: Array[Dictionary] = [] # {pos, name}: einzelne Werkstätten (Quadrate, Namen erst nah genug)
var werkstatt_mitte := Vector2.ZERO
var roads: Array[Dictionary] = [] # {pts: PackedVector2Array (x, z), strasse: bool}
const ROAD_COLOR := Color(0.93, 0.82, 0.6)
const PATH_COLOR := Color(0.85, 0.74, 0.55, 0.8)
var zoom_index := 1
var big := false
var font: Font
# Große Karte: 1 = ganze Insel, bis 32-fach; Mittelpunkt des Ausschnitts in Weltkoordinaten (x, z)
const BIG_ZOOM_MAX := 128.0
var big_zoom := 1.0
var big_center := Vector2.ZERO
var _drag_from := Vector2.ZERO
var _dragging := false
var _drag_moved := false
var _rahmen: StyleBox = UiStil.fenster()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = ThemeDB.fallback_font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Karte einrichten. `texture` = Übersichtsbild der ganzen Welt (Norden oben), `size` = Seitenlänge in Metern.
func setup(p, main_node, tex: Texture2D, size: float, marker_nodes: Array) -> void:
	player = p
	main = main_node
	texture = tex
	world_size = size
	markers.clear()
	for m in marker_nodes:
		var typ: String = m.get_meta("typ", "")
		if MARKER_STYLE.has(typ):
			markers.append({"pos": Vector2(m.global_position.x, m.global_position.z), "typ": typ, "name": m.get_meta("name", "")})
	# Werkstätten: einzeln als Quadrate, aus der Ferne als ein Marker „Werkstätten“ in ihrer Mitte
	werkstaetten.clear()
	werkstatt_mitte = Vector2.ZERO
	for w in get_tree().get_nodes_in_group("werkstatt"):
		werkstaetten.append({"pos": Vector2(w.global_position.x, w.global_position.z), "name": String(w.data.get("name", ""))})
		werkstatt_mitte += werkstaetten[-1]["pos"]
	if not werkstaetten.is_empty():
		werkstatt_mitte /= werkstaetten.size()
	# Straßen und Wege als Linienzüge (x/z), aus den Path3D-Knoten des Weltimports
	roads.clear()
	for pf in get_tree().get_nodes_in_group("welt_wege"):
		var pts := PackedVector2Array()
		var curve: Curve3D = pf.curve
		for i in curve.point_count:
			var q := curve.get_point_position(i)
			pts.append(Vector2(q.x, q.z))
		if pts.size() > 1:
			var box := Rect2(pts[0], Vector2.ZERO)
			for q in pts:
				box = box.expand(q)
			roads.append({"pts": pts, "box": box.grow(10.0), "strasse": pf.get_meta("typ", "") == "strasse"})
	visible = texture != null


func set_big(on: bool) -> void:
	big = on
	_dragging = false
	if on and player:
		# Zoom bleibt erhalten, der Ausschnitt springt zum Spieler
		big_center = Vector2(player.global_position.x, player.global_position.z)
		_clamp_center()
	mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func cycle_zoom() -> void:
	zoom_index = (zoom_index + 1) % ZOOMS.size()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


# Welt (x/z in Metern) -> Pixel im Übersichtsbild
func _tex_px(world: Vector2) -> Vector2:
	return (world + Vector2.ONE * world_size / 2.0) / world_size * Vector2(texture.get_size())


func _draw() -> void:
	if texture == null or player == null:
		return
	if big:
		_draw_big()
	else:
		_draw_mini()


func _draw_mini() -> void:
	var view := get_viewport_rect().size
	var rect := Rect2(view.x - SIZE - 16.0, 34.0, SIZE, SIZE)
	var center := rect.get_center()
	var mpp: float = ZOOMS[zoom_index]
	var p := Vector2(player.global_position.x, player.global_position.z)
	# Ausschnitt aus dem Übersichtsbild um den Spieler
	var tex_per_m := float(texture.get_width()) / world_size
	var src_size := Vector2.ONE * SIZE * mpp * tex_per_m
	var src := Rect2(_tex_px(p) - src_size / 2.0, src_size)
	draw_rect(rect.grow(4.0), Color(0, 0, 0, 0.9))
	draw_rect(rect.grow(3.0), UiStil.SILBER_DUNKEL)
	draw_rect(rect.grow(2.0), UiStil.SILBER, false, 1.5)
	draw_rect(rect, Color(0.1, 0.2, 0.32))
	draw_texture_rect_region(texture, rect, src)
	_draw_roads(rect, func(w: Vector2) -> Vector2: return center + (w - p) / mpp, 1.0, Rect2(p - Vector2.ONE * SIZE * mpp / 2.0, Vector2.ONE * SIZE * mpp))
	for m in markers:
		var d: Vector2 = (m["pos"] - p) / mpp
		if absf(d.x) > SIZE / 2.0 - 4.0 or absf(d.y) > SIZE / 2.0 - 4.0:
			continue
		var style: Array = MARKER_STYLE[m["typ"]]
		draw_circle(center + d, style[1], style[0])
		draw_arc(center + d, style[1], 0, TAU, 12, Color(0, 0, 0, 0.7), 1.0)
		if m["typ"] == "stadt" and mpp <= 4.0:
			_label(center + d + Vector2(8, 4), m["name"], 11, style[0])
	_draw_werkstaetten(func(w: Vector2) -> Vector2: return center + (w - p) / mpp, 1.0 / mpp, rect.grow(-4.0))
	for mk in player.karten_markierungen:
		var md: Vector2 = (Vector2(mk[0], mk[1]) - p) / mpp
		_markierung(center + md.clamp(-Vector2.ONE * (SIZE / 2.0 - 8.0), Vector2.ONE * (SIZE / 2.0 - 8.0)), 0.8, "")
	var qz = _quest_ziel()
	if qz != null:
		var qd: Vector2 = (qz - p) / mpp
		_quest_symbol(center + qd.clamp(-Vector2.ONE * (SIZE / 2.0 - 10.0), Vector2.ONE * (SIZE / 2.0 - 10.0)), 0.8)
	_draw_player(center, 9.0)
	# Himmelsrichtung, Zoom und Position
	_label(Vector2(center.x - 4, rect.position.y + 13), "N", 13, Color.WHITE)
	var h: float = player.global_position.y
	var info := "X %d   Z %d   Höhe %d m   ·   %d m/px (N)" % [roundi(p.x), roundi(p.y), roundi(h), roundi(mpp)]
	_label(Vector2(rect.position.x, rect.end.y + 16.0), info, 12, Color(0.92, 0.92, 0.92))
	if player.debug_fly:
		_label(Vector2(rect.position.x, rect.end.y + 33.0), "DEBUG-FLUG (F3)", 13, Color(1.0, 0.55, 0.3))


func _big_rect() -> Rect2:
	var view := get_viewport_rect().size
	var oben := 64.0 + 40.0 # Menüleiste + Rahmen
	var s := minf(view.x - 420.0, view.y - oben - 70.0)
	return Rect2(Vector2((view.x - s) / 2.0 - 120.0, oben + (view.y - oben - 70.0 - s) / 2.0), Vector2(s, s))


## Bildschirmpixel pro Weltmeter auf der großen Karte
func _big_scale() -> float:
	return _big_rect().size.x / world_size * big_zoom


func _big_to_screen(world: Vector2) -> Vector2:
	return _big_rect().get_center() + (world - big_center) * _big_scale()


func _big_to_world(screen: Vector2) -> Vector2:
	return big_center + (screen - _big_rect().get_center()) / _big_scale()


## Ausschnitt innerhalb der Insel halten
func _clamp_center() -> void:
	var limit := world_size / 2.0 - world_size / (2.0 * big_zoom)
	big_center = big_center.clamp(-Vector2.ONE * limit, Vector2.ONE * limit)


func _draw_big() -> void:
	var view := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, view), Color(0.0, 0.0, 0.01, 0.7))
	var rect := _big_rect()
	# Rahmen im Menüstil um Karte und Legende
	var aussen := Rect2(rect.position - Vector2(30, 30), rect.size + Vector2(60 + 260, 60 + 34))
	_rahmen.draw(get_canvas_item(), aussen)
	draw_rect(rect.grow(2.0), Color(0, 0, 0, 0.9))
	# sichtbarer Ausschnitt des Übersichtsbilds
	var half := Vector2.ONE * world_size / (2.0 * big_zoom)
	draw_texture_rect_region(texture, rect, Rect2(_tex_px(big_center - half), _tex_px(big_center + half) - _tex_px(big_center - half)))
	_draw_roads(rect, _big_to_screen, clampf(big_zoom / 4.0, 0.6, 1.6), Rect2(big_center - half, half * 2.0))
	for m in markers:
		var pos := _big_to_screen(m["pos"])
		if not rect.grow(-4.0).has_point(pos):
			continue
		var style: Array = MARKER_STYLE[m["typ"]]
		var r: float = style[1] * clampf(sqrt(big_zoom), 1.0, 2.0)
		draw_circle(pos, r, style[0])
		draw_arc(pos, r, 0, TAU, 12, Color(0, 0, 0, 0.7), 1.0)
		# Namen: Städte immer, Dörfer/Dungeons/POIs ab 2-fach, Minen ab 4-fach
		var zeigen: bool = m["typ"] == "stadt" or (m["typ"] != "mine" and big_zoom >= 2.0) or big_zoom >= 4.0
		if zeigen:
			_label(pos + Vector2(r + 4, 4), m["name"], 13 if m["typ"] == "stadt" else 11, style[0])
	_draw_werkstaetten(_big_to_screen, _big_scale(), rect.grow(-4.0))
	var p := _big_to_screen(Vector2(player.global_position.x, player.global_position.z))
	if rect.has_point(p):
		_draw_player(p, 11.0)
	for i in player.karten_markierungen.size():
		var mk: Array = player.karten_markierungen[i]
		var mp := _big_to_screen(Vector2(mk[0], mk[1]))
		if rect.grow(-4.0).has_point(mp):
			_markierung(mp, 1.3, str(i + 1))
	var ziel = _quest_ziel()
	if ziel != null:
		var qp := _big_to_screen(ziel)
		if rect.grow(-4.0).has_point(qp):
			_quest_symbol(qp, 1.3)
			_label(qp + Vector2(16, 5), _quest_titel(), 14, UiStil.AKZENT)
	_draw_scale_bar(rect)
	var hint := "Mausrad: zoomen  ·  Ziehen: verschieben  ·  Rechtsklick: Markierung setzen/entfernen"
	if player.debug_fly:
		hint += "  ·  Klick: dorthin springen"
	_label(Vector2(rect.position.x, rect.end.y + 24.0), hint, 14, UiStil.TEXT_SCHWACH)
	_label(Vector2(rect.end.x - 60.0, rect.end.y + 24.0), "%s×" % String.num(big_zoom, 1), 14, UiStil.SILBER)
	_legende(Vector2(rect.end.x + 30.0, rect.position.y))


## Werkstätten: liegen sie auf dem Bildschirm dicht beieinander, ein Amboss-Marker „Werkstätten“,
## sonst je ein Quadrat und (mit genug Platz) der Name. px_pro_m = Bildschirmpixel pro Weltmeter.
func _draw_werkstaetten(to_screen: Callable, px_pro_m: float, rect: Rect2) -> void:
	if werkstaetten.is_empty():
		return
	var abstand := TAU * 9.0 / werkstaetten.size() * px_pro_m # ungefährer Abstand zweier Werkstätten im Dorf
	if abstand < 7.0:
		var pos: Vector2 = to_screen.call(werkstatt_mitte)
		if rect.has_point(pos):
			_werkstatt_symbol(pos, 7.0)
			_label(pos + Vector2(11, 5), "Werkstätten" + ("  (heranzoomen)" if big else ""), 12, WERKSTATT_FARBE)
		return
	var maus := get_local_mouse_position()
	for w in werkstaetten:
		var pos: Vector2 = to_screen.call(w["pos"])
		if not rect.has_point(pos):
			continue
		var unter_maus := big and pos.distance_to(maus) < 9.0
		_werkstatt_symbol(pos, 6.0 if unter_maus else 4.5)
		if abstand >= 60.0 or unter_maus: # sonst Name nur, wenn die Maus darauf zeigt
			_label(pos + Vector2(8, 4), w["name"], 13 if unter_maus else 11, WERKSTATT_FARBE.lightened(0.3) if unter_maus else WERKSTATT_FARBE)


func _werkstatt_symbol(pos: Vector2, r: float) -> void:
	var box := Rect2(pos - Vector2(r, r), Vector2(r, r) * 2.0)
	draw_rect(box.grow(1.0), Color(0, 0, 0, 0.75))
	draw_rect(box, WERKSTATT_FARBE)


## Straßen (breiter) und Wege; Abschnitte außerhalb des Kartenrechtecks werden ausgelassen
func _draw_roads(rect: Rect2, to_screen: Callable, width: float, view: Rect2) -> void:
	for r in roads:
		if not view.intersects(r["box"]):
			continue
		var pts: PackedVector2Array = r["pts"]
		var color := ROAD_COLOR if r["strasse"] else PATH_COLOR
		var w := (2.0 if r["strasse"] else 1.2) * width
		var prev: Vector2 = to_screen.call(pts[0])
		for i in range(1, pts.size()):
			var cur: Vector2 = to_screen.call(pts[i])
			if rect.has_point(prev) and rect.has_point(cur):
				draw_line(prev, cur, color, w, true)
			prev = cur


## Maßstabsbalken unten links (runde Länge, etwa 120 px)
func _draw_scale_bar(rect: Rect2) -> void:
	var meters := 120.0 / _big_scale()
	var step := pow(10.0, floorf(log(meters) / log(10.0)))
	for f in [5.0, 2.0, 1.0]:
		if f * step <= meters:
			step *= f
			break
	var length := step * _big_scale()
	var start := Vector2(rect.position.x + 14.0, rect.end.y - 16.0)
	draw_rect(Rect2(start - Vector2(6, 22), Vector2(length + 12, 30)), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(start, Vector2(length, 3)), Color.WHITE)
	_label(start + Vector2(0, -6), "%d m" % int(step) if step < 1000.0 else "%s km" % String.num(step / 1000.0, 1), 12, Color.WHITE)


func _draw_player(pos: Vector2, size: float) -> void:
	# Spitze zeigt in Blickrichtung (Norden = oben, Welt −Z)
	var r: float = player.model.rotation.y
	var fwd := Vector2(-sin(r), -cos(r))
	var side := Vector2(-fwd.y, fwd.x)
	var pts := PackedVector2Array([pos + fwd * size, pos - fwd * size * 0.6 + side * size * 0.6, pos - fwd * size * 0.3, pos - fwd * size * 0.6 - side * size * 0.6])
	draw_colored_polygon(pts, Color(1, 1, 1))
	pts.append(pts[0])
	draw_polyline(pts, Color(0, 0, 0), 1.5)


## Rechte Spalte der großen Karte: Legende, verfolgte Quest, eigene Markierungen.
func _legende(pos: Vector2) -> void:
	draw_string(UiStil.schrift_titel(), pos + Vector2(0, 26), "Legende", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UiStil.TITEL)
	var y := pos.y + 58.0
	var eintraege := [["stadt", "Stadt"], ["dorf", "Dorf"], ["dungeon", "Dungeon"], ["poi", "Ort von Interesse"], ["mine", "Mine"]]
	for e in eintraege:
		var style: Array = MARKER_STYLE[e[0]]
		draw_circle(Vector2(pos.x + 10, y - 5), style[1], style[0])
		draw_arc(Vector2(pos.x + 10, y - 5), style[1], 0, TAU, 12, Color(0, 0, 0, 0.7), 1.0)
		_label(Vector2(pos.x + 28, y), e[1], 14, UiStil.TEXT)
		y += 26.0
	_werkstatt_symbol(Vector2(pos.x + 10, y - 5), 6.0)
	_label(Vector2(pos.x + 28, y), "Werkstätten", 14, UiStil.TEXT)
	y += 26.0
	_quest_symbol(Vector2(pos.x + 10, y - 5), 0.8)
	_label(Vector2(pos.x + 28, y), "Ziel der verfolgten Quest", 14, UiStil.TEXT)
	y += 26.0
	_markierung(Vector2(pos.x + 10, y - 5), 0.8, "")
	_label(Vector2(pos.x + 28, y), "Eigene Markierung", 14, UiStil.TEXT)
	y += 40.0
	draw_string(UiStil.schrift_titel(), Vector2(pos.x, y), "Verfolgte Quest", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiStil.SILBER)
	y += 24.0
	var titel := _quest_titel()
	_label(Vector2(pos.x, y), titel if titel != "" else "keine (im Questtagebuch J wählen)", 14, UiStil.AKZENT if titel != "" else UiStil.TEXT_SCHWACH)
	if _quest_ziel() != null:
		y += 20.0
		var p := Vector2(player.global_position.x, player.global_position.z)
		_label(Vector2(pos.x, y), "%d m entfernt" % roundi(p.distance_to(_quest_ziel())), 13, UiStil.TEXT_SCHWACH)
	y += 36.0
	draw_string(UiStil.schrift_titel(), Vector2(pos.x, y), "Markierungen", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiStil.SILBER)
	y += 24.0
	if player.karten_markierungen.is_empty():
		_label(Vector2(pos.x, y), "Rechtsklick auf die Karte", 13, UiStil.TEXT_SCHWACH)
	var sp := Vector2(player.global_position.x, player.global_position.z)
	for i in player.karten_markierungen.size():
		var mk: Array = player.karten_markierungen[i]
		_label(Vector2(pos.x, y), "%d.  %d m entfernt" % [i + 1, roundi(sp.distance_to(Vector2(mk[0], mk[1])))], 13, UiStil.TEXT)
		y += 19.0


## Ziel der verfolgten Quest als Weltpunkt (x, z) oder null.
func _quest_ziel():
	var welt = get_tree().get_first_node_in_group("quest_welt") if is_inside_tree() else null
	if welt == null or not welt.has_method("ziel_position"):
		return null
	var z = welt.ziel_position()
	if z == null:
		return null
	return Vector2(Vector3(z).x, Vector3(z).z)


func _quest_titel() -> String:
	if player == null or player.quests == null or player.quests.verfolgt == "":
		return ""
	return String(Game.quests.get(player.quests.verfolgt, {}).get("titel", ""))


func _quest_symbol(pos: Vector2, s: float) -> void:
	var p := PackedVector2Array([pos + Vector2(0, -11) * s, pos + Vector2(8, 0) * s, pos + Vector2(0, 11) * s, pos + Vector2(-8, 0) * s])
	draw_colored_polygon(p, Color(0, 0, 0, 0.8))
	var q := PackedVector2Array([pos + Vector2(0, -8.5) * s, pos + Vector2(6, 0) * s, pos + Vector2(0, 8.5) * s, pos + Vector2(-6, 0) * s])
	draw_colored_polygon(q, UiStil.AKZENT)
	draw_circle(pos, 2.2 * s, Color(1, 1, 1, 0.9))


## Eigene Markierung: Silbernadel mit Nummer
func _markierung(pos: Vector2, s: float, nr: String) -> void:
	draw_line(pos + Vector2(1, 1), pos + Vector2(1, -14 * s), Color(0, 0, 0, 0.8), 3.0)
	draw_line(pos, pos + Vector2(0, -14 * s), UiStil.SILBER, 2.0)
	draw_circle(pos + Vector2(0, -16 * s), 6.5 * s, Color(0, 0, 0, 0.85))
	draw_circle(pos + Vector2(0, -16 * s), 5.0 * s, UiStil.SILBER_HELL)
	if nr != "":
		draw_string(font, pos + Vector2(-3.5 * s, -12.5 * s), nr, HORIZONTAL_ALIGNMENT_LEFT, -1, int(10 * s), Color(0.05, 0.05, 0.08))


func _label(pos: Vector2, text: String, size: int, color: Color) -> void:
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.85))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _gui_input(event: InputEvent) -> void:
	if not big or player == null:
		return
	var motion := event as InputEventMouseMotion
	if motion and _dragging:
		if motion.position.distance_to(_drag_from) > 4.0:
			_drag_moved = true
		if _drag_moved:
			big_center -= motion.relative / _big_scale()
			_clamp_center()
		return
	var mb := event as InputEventMouseButton
	if mb == null:
		return
	if mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		# Zoom um den Mauszeiger: der Punkt unter dem Zeiger bleibt stehen
		var unter := _big_to_world(mb.position)
		var faktor := 1.25 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8
		big_zoom = clampf(big_zoom * faktor, 1.0, BIG_ZOOM_MAX)
		big_center = unter - (mb.position - _big_rect().get_center()) / _big_scale()
		_clamp_center()
		return
	if mb.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		return
	if mb.pressed:
		_dragging = true
		_drag_moved = false
		_drag_from = mb.position
		return
	_dragging = false
	if not _drag_moved and mb.button_index == MOUSE_BUTTON_RIGHT and _big_rect().has_point(mb.position):
		_markierung_umschalten(_big_to_world(mb.position))
		return
	# Loslassen ohne Ziehen = Klick: im Debug-Flug dorthin springen
	if _drag_moved or mb.button_index != MOUSE_BUTTON_LEFT or not player.debug_fly:
		return
	var rect := _big_rect()
	if not rect.has_point(mb.position):
		return
	var world := _big_to_world(mb.position)
	var ground := 0.0
	if main and main.terrain:
		var h: float = main.terrain.get("data").get_height(Vector3(world.x, 0, world.y))
		ground = 0.0 if is_nan(h) else maxf(h, 0.0)
	player.teleport(Vector3(world.x, ground + 40.0, world.y))
	player.message.emit("Gesprungen nach X %d  Z %d" % [roundi(world.x), roundi(world.y)])


## Rechtsklick: nahe Markierung entfernen, sonst eine neue setzen (höchstens 9).
func _markierung_umschalten(welt: Vector2) -> void:
	var fang := 14.0 / _big_scale() # 14 Bildschirmpixel
	for i in player.karten_markierungen.size():
		var mk: Array = player.karten_markierungen[i]
		if Vector2(mk[0], mk[1]).distance_to(welt) < fang:
			player.karten_markierungen.remove_at(i)
			return
	if player.karten_markierungen.size() >= 9:
		player.karten_markierungen.remove_at(0)
	player.karten_markierungen.append([welt.x, welt.y])
