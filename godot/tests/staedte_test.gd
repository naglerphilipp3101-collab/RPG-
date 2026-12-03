extends Node3D
## Testbild einer geplanten Stadt ohne Terrain3D: Gelände aus dem Export (Höhen + Steuerkarte), Gebäude aus staedte.json.
## Godot --path godot --rendering-method gl_compatibility res://tests/staedte_test.tscn -- --ordner <welt_daten> [--stadt 0] [--bild x.png] [--nah | --tor]
## --tor: Blick von außen auf das erste Stadttor mit der Holzmauer

const StaedteScript := preload("res://scripts/staedte.gd")

var ordner := "res://welt_daten"
var nr := 0
var bild := ""
var nah := false
var tor := false


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		match a[i]:
			"--ordner": ordner = a[i + 1]
			"--stadt": nr = int(a[i + 1])
			"--bild": bild = a[i + 1]
			"--nah": nah = true
			"--tor": tor = true
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ordner.path_join("welt.json")))
	var st_liste: Array = JSON.parse_string(FileAccess.get_file_as_string(ordner.path_join("staedte.json")))
	var st: Dictionary = st_liste[nr]
	var mitte := Vector3(float(st["x"]), 0, float(st["z"]))
	_gelaende(meta, mitte, float(st.get("radius", 120)) + 60.0)

	var staedte = StaedteScript.new()
	add_child(staedte)
	staedte.setup(null, ordner)
	var knoten: Node3D = staedte.stadt_bauen(st, true)
	print("Stadt %s: %d Gebäude, %d Knoten" % [st["name"], knoten.get_child_count(), _teile(knoten)])

	var licht := DirectionalLight3D.new()
	licht.rotation_degrees = Vector3(-50, -35, 0)
	licht.shadow_enabled = true
	licht.directional_shadow_max_distance = 400
	add_child(licht)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.72, 0.82)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.78, 0.82)
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var kam := Camera3D.new()
	add_child(kam)
	var h := _hoehe_mitte
	var tore: Array = st.get("mauer", {}).get("tore", [])
	if tor and not tore.is_empty():
		var t := Vector3(float(tore[0][0]), 0, float(tore[0][1]))
		var raus := Vector3(t.x - mitte.x, 0, t.z - mitte.z).normalized()
		var th := _hoehe_bei(t.x, t.z)
		kam.position = t + raus * 38 + raus.cross(Vector3.UP) * 14 + Vector3(0, th + 9, 0)
		kam.look_at(t + Vector3(0, th + 2, 0))
		kam.fov = 60
	elif nah:
		kam.position = mitte + Vector3(-28, h + 9, 34)
		kam.look_at(mitte + Vector3(0, h + 1, 0))
		kam.fov = 60
	else:
		kam.position = mitte + Vector3(-120, h + 150, 170)
		kam.look_at(mitte + Vector3(0, h, 0))
		kam.fov = 50
	kam.far = 2000
	for i in 8:
		await get_tree().process_frame
	if bild != "":
		get_viewport().get_texture().get_image().save_png(bild)
		get_tree().quit()


var _hoehe_mitte := 0.0
var _hs := PackedFloat32Array()
var _k := 0
var _ursprung := Vector2.ZERO
var _mpp := 2.0


func _hoehe_bei(x: float, z: float) -> float:
	var i := clampi(int((x - _ursprung.x) / _mpp), 0, _k - 1)
	var j := clampi(int((z - _ursprung.y) / _mpp), 0, _k - 1)
	return _hs[j * _k + i]


func _teile(n: Node) -> int:
	var z := 0
	for c in n.get_children():
		z += c.get_child_count()
	return z


## Gelände-Ausschnitt als Mesh: Höhen aus hoehe_*.r32, Farbe aus der Steuerkarte (Weg/Kopfstein grau, sonst Wiese)
func _gelaende(meta: Dictionary, mitte: Vector3, halb: float) -> void:
	var n: int = int(meta["aufloesung"])
	var mpp: float = float(meta["meter_pro_pixel"])
	var welt: float = float(meta["welt_m"])
	var fh := FileAccess.open(ordner.path_join(meta["hoehe"]["datei"]), FileAccess.READ)
	var fs := FileAccess.open(ordner.path_join(meta["steuerung"]["datei"]), FileAccess.READ)
	var i0 := int((mitte.x - halb + welt / 2) / mpp)
	var j0 := int((mitte.z - halb + welt / 2) / mpp)
	var k := int(2 * halb / mpp)
	var hs := PackedFloat32Array()
	var weg := PackedFloat32Array()
	hs.resize(k * k)
	weg.resize(k * k)
	for j in k:
		fh.seek(((j0 + j) * n + i0) * 4)
		fs.seek(((j0 + j) * n + i0) * 4)
		var zh := fh.get_buffer(k * 4).to_float32_array()
		var zs := fs.get_buffer(k * 4).to_int32_array()
		for i in k:
			hs[j * k + i] = zh[i]
			var v: int = zs[i]
			weg[j * k + i] = 1.0 if ((v >> 27) & 31) == 8 else (float((v >> 14) & 255) / 255.0 if ((v >> 22) & 31) == 8 else 0.0)
	_hoehe_mitte = hs[(k / 2) * k + k / 2]
	_hs = hs
	_k = k
	_mpp = mpp
	_ursprung = Vector2(-welt / 2 + i0 * mpp, -welt / 2 + j0 * mpp)
	var stt := SurfaceTool.new()
	stt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pos := func(i: int, j: int) -> Vector3:
		return Vector3(-welt / 2 + (i0 + i + 0.5) * mpp, hs[j * k + i], -welt / 2 + (j0 + j + 0.5) * mpp)
	for j in k - 1:
		for i in k - 1:
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				var w: float = weg[q[1] * k + q[0]]
				stt.set_color(Color(0.42, 0.55, 0.3).lerp(Color(0.62, 0.6, 0.55), w))
				stt.add_vertex(pos.call(q[0], q[1]))
	stt.generate_normals()
	var mesh := stt.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	add_child(mi)
