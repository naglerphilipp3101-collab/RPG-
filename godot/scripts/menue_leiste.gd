extends Control
## Menüleiste oben, sichtbar solange eines der großen Menüs offen ist:
## Inventar (I), Charakter (P), Waffenrang (K), Questtagebuch (J), Karte (M), Einstellungen.
## Ein Klick wechselt das Menü; hud.gd öffnet es über menue_oeffnen().

const MENUES := [
	["inventar", "Inventar", "inventory"],
	["charakter", "Charakter", "character"],
	["waffenrang", "Waffenrang", "skill_tree"],
	["quests", "Questtagebuch", "questlog"],
	["karte", "Karte", "world_map"],
	["einstellungen", "Einstellungen", ""],
]

signal gewaehlt(menue: String)

var _knoepfe: Dictionary = {} # menue -> Button
var _gruppe := ButtonGroup.new()


func _ready() -> void:
	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_bottom = 64
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var band := Band.new()
	band.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	band.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(band)
	var reihe := HBoxContainer.new()
	reihe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reihe.offset_top = 10
	reihe.offset_bottom = -12
	reihe.alignment = BoxContainer.ALIGNMENT_CENTER
	reihe.add_theme_constant_override("separation", 8)
	add_child(reihe)
	_gruppe.allow_unpress = false
	for m in MENUES:
		var b := Button.new()
		b.theme_type_variation = "Reiter"
		b.toggle_mode = true
		b.button_group = _gruppe
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(150, 40)
		var name_: String = m[0]
		b.pressed.connect(func() -> void: gewaehlt.emit(name_))
		reihe.add_child(b)
		_knoepfe[name_] = b
	beschriften()


## Tastenbelegung kann sich in den Einstellungen ändern
func beschriften() -> void:
	for m in MENUES:
		var b: Button = _knoepfe[m[0]]
		var taste := ""
		if m[2] != "" and InputMap.has_action(m[2]):
			var evs := InputMap.action_get_events(m[2])
			if evs.size() > 0:
				taste = Einstellungen.event_name(evs[evs.size() - 1])
		b.text = m[1] if taste == "" else "%s  %s" % [m[1], taste]


## Zeigt die Leiste mit dem gewählten Menü hervorgehoben; "" versteckt sie.
func zeigen(menue: String) -> void:
	visible = menue != ""
	if not visible:
		return
	beschriften()
	for n in _knoepfe:
		if n == menue:
			_knoepfe[n].button_pressed = true


class Band extends Control:
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_texture_rect(UiStil.metall_textur(), r, true, Color(0.9, 0.9, 0.9))
		draw_rect(r, Color(0, 0, 0, 0.25))
		draw_line(Vector2(0, size.y - 3), Vector2(size.x, size.y - 3), Color(0, 0, 0, 0.9), 3.0)
		draw_line(Vector2(0, size.y - 1.5), Vector2(size.x, size.y - 1.5), UiStil.SILBER, 2.0)
		# Zierraute in der Mitte der Unterkante
		var m := Vector2(size.x * 0.5, size.y - 1.5)
		draw_colored_polygon(PackedVector2Array([m + Vector2(0, -8), m + Vector2(11, 0), m + Vector2(0, 8), m + Vector2(-11, 0)]), UiStil.SILBER)
		draw_colored_polygon(PackedVector2Array([m + Vector2(0, -4), m + Vector2(5, 0), m + Vector2(0, 4), m + Vector2(-5, 0)]), UiStil.EDELSTEIN)
