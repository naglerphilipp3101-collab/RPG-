extends Node3D
## Städte aus welt_daten/staedte.json (Weltgenerator „Städte planen“). Baut die Gebäude einer Stadt aus den
## Vorlagen des Gebäude-Baukastens (data/gebaeude/<vorlage>.json), sobald der Spieler näher als NAH kommt,
## und räumt sie ab WEG wieder weg. Pro Bild nur wenige Gebäude, damit das Spiel nicht hängt.
## Das Gelände unter Gebäuden, Gassen und Marktplatz hat der Export schon eingeebnet; y kommt aus der Datei.

const NAH := 420.0
const WEG := 620.0
const JE_BILD := 4
const GEBAEUDE_SKRIPT := "res://assets/props/gebaeude.gd"
const VORLAGEN := "res://data/gebaeude/"
## Ein 2-m-Stück der Stadtmauer aus Baukasten-Modulen: Wehrmauer (3 m hoch, 1 m dick, Wehrgang) mit Brüstung außen
const MAUER_STUECK := {"format": "rpg_gebaeude", "funktion": "mauer", "teile": [
	{"modell": "festung_holz_2m", "pos": [0, 0, 0], "dreh": [0, 0, 0]},
	{"modell": "bruestung_holz_15_2m", "pos": [0, 3, 0], "dreh": [0, 0, 0]}]}
## Torhaus der Holzmauer: 8 m entlang der Mauer, Durchfahrt 4 m in der Mitte
const TORHAUS := {"format": "rpg_gebaeude", "funktion": "tor", "teile": [
	{"modell": "torhaus_holz", "pos": [0, 0, 0], "dreh": [0, 0, 0]}]}

var player: Node3D = null
var staedte: Array = []
var gebaut := {}          # Stadtname -> Node3D
var _warteschlange: Array = []   # [Stadt-Knoten, Gebäude-Eintrag]
var _skript: Script = null
var _vorlagen := {}       # Vorlage -> gebacken (Mesh, Kollisionsformen, Lichter)
var _takt := 1.0


## ordner = Ordner mit staedte.json (res://welt_daten). Ohne Datei oder ohne Baukasten bleibt der Knoten leer.
func setup(spieler: Node3D, ordner: String) -> void:
	player = spieler
	var pfad := ordner.path_join("staedte.json")
	if not FileAccess.file_exists(pfad):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(pfad))
	if d is Array:
		staedte = d
	if ResourceLoader.exists(GEBAEUDE_SKRIPT):
		_skript = load(GEBAEUDE_SKRIPT)
	else:
		push_warning("Staedte: Gebäude-Baukasten fehlt (%s), Städte bleiben leer" % GEBAEUDE_SKRIPT)


## Platzhalter-Säulen der Stadt-Marker ausblenden, wenn die Stadt einen Plan hat
func marker_ausblenden() -> void:
	var namen := {}
	for st in staedte:
		namen[str(st.get("name", ""))] = true
	for m in get_tree().get_nodes_in_group("marker_stadt"):
		if namen.has(str(m.get_meta("name", ""))):
			for c in m.get_children():
				c.visible = false


func _process(delta: float) -> void:
	if player == null or _skript == null:
		return
	_takt += delta
	if _takt >= 0.5:
		_takt = 0.0
		_pruefen()
	for i in JE_BILD:
		if _warteschlange.is_empty():
			break
		var auftrag: Array = _warteschlange.pop_front()
		if is_instance_valid(auftrag[0]):
			_gebaeude_setzen(auftrag[0], auftrag[1])


func _pruefen() -> void:
	var p := Vector2(player.global_position.x, player.global_position.z)
	for st in staedte:
		var name := str(st.get("name", ""))
		var d := p.distance_to(Vector2(float(st["x"]), float(st["z"]))) - float(st.get("radius", 120))
		if d < NAH and not gebaut.has(name):
			stadt_bauen(st)
		elif d > WEG and gebaut.has(name):
			gebaut[name].queue_free()
			gebaut.erase(name)


## Legt den Knoten einer Stadt an und stellt ihre Gebäude in die Warteschlange (sofort = alle auf einmal, für Tests)
func stadt_bauen(st: Dictionary, sofort: bool = false) -> Node3D:
	var knoten := Node3D.new()
	knoten.name = str(st.get("name", "Stadt")).validate_node_name()
	add_child(knoten)
	gebaut[str(st.get("name", ""))] = knoten
	# Marktplatz und Pflichtgebäude zuerst, dann die Wohnhäuser von innen nach außen
	var liste: Array = st.get("gebaeude", []).duplicate()
	var mitte := Vector2(float(st["x"]), float(st["z"]))
	liste.sort_custom(func(a, b): return _rang(a, mitte) < _rang(b, mitte))
	# Holzmauer: Stücke aus dem Export (x, z, y, dreh), nach den Gebäuden
	var mauer: Dictionary = st.get("mauer", {})
	for m in mauer.get("stuecke", []):
		liste.append({"vorlage": "#mauer", "x": m[0], "z": m[1], "y": m[2], "dreh": m[3]})
	for m in mauer.get("torhaeuser", []):
		liste.append({"vorlage": "#tor", "x": m[0], "z": m[1], "y": m[2], "dreh": m[3]})
	for g in liste:
		if sofort:
			_gebaeude_setzen(knoten, g)
		else:
			_warteschlange.append([knoten, g])
	return knoten


func _rang(g: Dictionary, mitte: Vector2) -> float:
	var v := str(g.get("vorlage", ""))
	var d := mitte.distance_to(Vector2(float(g["x"]), float(g["z"])))
	return d + (0.0 if v.begins_with("stadt_") else 1000.0)


func _gebaeude_setzen(stadt: Node3D, g: Dictionary) -> void:
	var vorlage := str(g.get("vorlage", ""))
	var gb: Dictionary = _gebacken(vorlage)
	if gb.is_empty():
		return
	var n := Node3D.new()
	n.name = vorlage.trim_prefix("#").capitalize() if vorlage.begins_with("#") else vorlage
	stadt.add_child(n)
	n.global_position = Vector3(float(g["x"]), float(g.get("y", 0.0)), float(g["z"]))
	n.rotation_degrees.y = float(g.get("dreh", 0.0))
	n.set_meta("vorlage", vorlage)
	n.set_meta("funktion", gb["funktion"])
	if g.get("kaufbar", 0):
		n.set_meta("kaufbar", true)
		n.add_to_group("kaufbare_haeuser")
	n.add_to_group("stadt_mauer" if vorlage.begins_with("#") else "stadt_gebaeude")
	var mi := MeshInstance3D.new()
	mi.mesh = gb["mesh"]
	n.add_child(mi)
	var koerper := StaticBody3D.new()
	for f in gb["formen"]:
		var cs := CollisionShape3D.new()
		cs.shape = f[0]
		cs.transform = f[1]
		koerper.add_child(cs)
	n.add_child(koerper)
	for l in gb["lichter"]:
		n.add_child(l.duplicate())


## Jede Vorlage wird einmal aus den Baukasten-Teilen gebaut und „gebacken“: ein Mesh mit einer Fläche je Material
## und ein Körper mit allen Kollisionsformen. So hat eine Stadt ein paar hundert statt zehntausende Knoten
## (Jolt erlaubt nur 10 240 Körper). Vorläufer von „Blueprint backen“ im Karten-Editor.
func _gebacken(vorlage: String) -> Dictionary:
	if _vorlagen.has(vorlage):
		return _vorlagen[vorlage]
	_vorlagen[vorlage] = {}
	if _skript == null:
		return {}
	var daten: Dictionary = MAUER_STUECK if vorlage == "#mauer" else TORHAUS if vorlage == "#tor" else _skript.laden(VORLAGEN + vorlage + ".json")
	if daten.is_empty():
		return {}
	var geb: Node3D = _skript.new()
	add_child(geb)
	geb.aus_daten(daten)
	var inv := geb.global_transform.affine_inverse()
	var gruppen := {}
	for m in geb.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var t: Transform3D = inv * mi.global_transform
		for i in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(i)
			if not gruppen.has(mat):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				gruppen[mat] = st
			(gruppen[mat] as SurfaceTool).append_from(mi.mesh, i, t)
	var mesh := ArrayMesh.new()
	for mat in gruppen:
		(gruppen[mat] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	var formen: Array = []
	for c in geb.find_children("*", "CollisionShape3D", true, false):
		formen.append([(c as CollisionShape3D).shape, inv * (c as CollisionShape3D).global_transform])
	var lichter: Array = []
	for l in geb.find_children("*", "Light3D", true, false):
		var kopie: Light3D = l.duplicate()
		kopie.transform = inv * (l as Light3D).global_transform
		lichter.append(kopie)
	geb.free()
	_vorlagen[vorlage] = {"mesh": mesh, "formen": formen, "lichter": lichter, "funktion": str(daten.get("funktion", ""))}
	return _vorlagen[vorlage]


func _exit_tree() -> void:
	for v in _vorlagen.values():
		for l in v.get("lichter", []):
			if is_instance_valid(l):
				l.free()
