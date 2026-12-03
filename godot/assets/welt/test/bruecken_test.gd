extends Node3D
## Zeigt die drei Brückenarten (Landstraße Stein, Weg Holz, Pfad Steg) über einer Schlucht mit Bach.
## Aufruf: Godot --path godot res://assets/welt/test/bruecken_test.tscn -- --bild x.png [--nah]

const TIEFE := 6.0


func _boden(p: Vector3) -> float:
	# Schlucht quer zur x-Achse: Ufer auf 0 m, Grund bei -TIEFE
	var d := absf(p.x)
	return -TIEFE * (1.0 - smoothstep(6.0, 16.0, d))


func _ready() -> void:
	var umg := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.74, 0.86)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.62)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	umg.environment = env
	add_child(umg)
	var sonne := DirectionalLight3D.new()
	sonne.rotation_degrees = Vector3(-38, 35, 0)
	sonne.shadow_enabled = true
	add_child(sonne)
	# Gelände als Gitter
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 80
	var g := 1.0
	for j in n:
		for i in n:
			var ecken := []
			for e in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var x: float = (i + e[0] - n / 2) * g
				var z: float = (j + e[1] - n / 2) * g
				ecken.append(Vector3(x, _boden(Vector3(x, 0, z)), z))
			for k in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(ecken[k])
	st.generate_normals()
	var gel := MeshInstance3D.new()
	gel.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.36, 0.45, 0.24)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	gel.material_override = m
	add_child(gel)
	var wasser := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(12, 80)
	wasser.mesh = pl
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.2, 0.38, 0.5)
	wasser.material_override = wm
	wasser.position.y = -TIEFE + 1.0
	add_child(wasser)
	var arten := [["strasse", 5.0, -18.0], ["weg", 3.0, 0.0], ["pfad", 1.6, 16.0]]
	for a in arten:
		var z: float = a[2]
		var b := Bruecke.bauen(Vector3(-15, 0.05, z), Vector3(15, 0.35, z), a[0], a[1], _boden, 7)
		add_child(b)
	var kam := Camera3D.new()
	add_child(kam)
	var nah := "--nah" in OS.get_cmdline_user_args()
	if nah:
		kam.position = Vector3(-2, -3.8, -33)
		kam.look_at(Vector3(0, -2, -18))
	else:
		kam.position = Vector3(-26, 9, -32)
		kam.look_at(Vector3(0, -2, 0))
	kam.fov = 55
	var args := OS.get_cmdline_user_args()
	var i := args.find("--bild")
	if i >= 0:
		for k in 8:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(args[i + 1])
		get_tree().quit()
