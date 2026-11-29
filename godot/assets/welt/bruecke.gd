class_name Bruecke
## Brücken für die Wege aus dem Weltgenerator (wege.json), aus Quadern zusammengesetzt und je Material zu einem Mesh
## zusammengefasst. Landstraßen bekommen Steinbrücken (Steinplatte, Brüstung, Pfeiler mit Wellenbrechern),
## Wege Holzbrücken (Bohlen auf Längsbalken, Geländer, Jochpfeiler mit Streben), Pfade schmale Stege.
## Ursprung = Mitte der Brücke auf Fahrbahnhöhe; boden_hoehe(Vector3) liefert die Geländehöhe für die Pfeiler.

const HOLZ := preload("res://assets/props/materialien/holz.tres")
const HOLZ_ALT := preload("res://assets/props/materialien/holz_alt.tres")
const DIELEN := preload("res://assets/props/materialien/dielen.tres")
const STEIN := preload("res://assets/props/materialien/stein.tres")

## Überstand der Brücke auf festem Boden an jedem Ende (m)
const AUFLAGE := 3.0


## a, b: Fahrbahnpunkte an den Enden (Weltkoordinaten). typ: "strasse" | "weg" | "pfad".
static func bauen(a: Vector3, b: Vector3, typ: String, breite: float, boden_hoehe: Callable, saat: int = 0) -> StaticBody3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = saat
	var mitte := (a + b) / 2.0
	var r := b - a
	var flach := Vector2(r.x, r.z).length()
	var laenge := flach + AUFLAGE * 2.0
	var knoten := StaticBody3D.new()
	knoten.position = mitte
	knoten.rotation.y = atan2(-r.z, r.x)
	knoten.set_meta("typ", typ)
	knoten.set_meta("laenge", flach)
	var neigung := atan2(r.y, maxf(flach, 0.01))
	# Teile im Brückensystem: x = längs (lokal), y = hoch, z = quer. Höhe über dem Boden an Stelle x:
	var boden := func(x: float) -> float:
		var t := clampf((x + flach / 2.0) / maxf(flach, 0.01), 0.0, 1.0)
		var welt := a.lerp(b, t)
		return boden_hoehe.call(welt) - (welt.y - (mitte.y + x * tan(neigung)))
	var teile := {}
	match typ:
		"strasse":
			_stein(teile, laenge, breite, neigung, boden, rng)
		"pfad":
			_holz(teile, laenge, breite, neigung, boden, rng, true)
		_:
			_holz(teile, laenge, breite, neigung, boden, rng, false)
	for mat in teile:
		var mi := MeshInstance3D.new()
		mi.mesh = (teile[mat] as SurfaceTool).commit()
		mi.material_override = mat
		knoten.add_child(mi)
	# Kollision: Fahrbahn und Brüstung/Geländer als geneigte Quader
	var deck_b := _deckbreite(typ, breite)
	var hoch := 1.0 if typ != "strasse" else 0.9
	for teil in [[Vector3(laenge, 0.5, deck_b), Vector3(0, -0.25, 0)],
			[Vector3(laenge, hoch + 0.2, 0.3), Vector3(0, hoch / 2.0, deck_b / 2.0 + 0.1)],
			[Vector3(laenge, hoch + 0.2, 0.3), Vector3(0, hoch / 2.0, -deck_b / 2.0 - 0.1)]]:
		var form := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = teil[0]
		form.shape = box
		form.position = _gekippt(teil[1], neigung)
		form.rotation.z = neigung
		knoten.add_child(form)
	return knoten


static func _deckbreite(typ: String, breite: float) -> float:
	return breite + (1.4 if typ == "strasse" else 0.8 if typ == "weg" else 0.5)


## Punkt im geneigten Deck-System (x längs, y über der Fahrbahn) -> Brückensystem
static func _gekippt(p: Vector3, neigung: float) -> Vector3:
	return Vector3(p.x * cos(neigung) - p.y * sin(neigung), p.x * sin(neigung) + p.y * cos(neigung), p.z)


# ---------- Holz ----------
static func _holz(teile: Dictionary, laenge: float, breite: float, neigung: float, boden: Callable, rng: RandomNumberGenerator, steg: bool) -> void:
	var db := _deckbreite("pfad" if steg else "weg", breite)
	# Bohlen quer, leicht unregelmäßig, mit Fugen
	var x := -laenge / 2.0
	while x < laenge / 2.0 - 0.1:
		var w := rng.randf_range(0.24, 0.32)
		var bl := db + rng.randf_range(-0.12, 0.12)
		_quader(teile, DIELEN, Vector3(w - 0.025, 0.07, bl), Vector3(x + w / 2.0, -0.035 + rng.randf_range(-0.012, 0.012), rng.randf_range(-0.05, 0.05)),
			neigung, rng.randf_range(-0.02, 0.02), 2)
		x += w
	# Längsbalken unter den Bohlen
	var zahl := 2 if steg else 3
	for i in zahl:
		var z := lerpf(-db / 2.0 + 0.25, db / 2.0 - 0.25, float(i) / float(zahl - 1))
		_quader(teile, HOLZ, Vector3(laenge - 0.2, 0.3, 0.22), Vector3(0, -0.22, z), neigung, 0.0, 0)
	# Geländer: Pfosten alle 2 m, Handlauf, beim Weg zusätzlich ein Knieholm
	var hoch := 1.0
	for seite in [-1.0, 1.0]:
		var z: float = seite * (db / 2.0 + 0.06)
		var px := -laenge / 2.0 + 0.3
		while px <= laenge / 2.0 - 0.2:
			_quader(teile, HOLZ_ALT, Vector3(0.12, hoch + 0.35, 0.12), Vector3(px, hoch / 2.0 - 0.2, z), neigung, 0.0, 1, true)
			px += 2.0
		_quader(teile, HOLZ, Vector3(laenge - 0.4, 0.09, 0.11), Vector3(0, hoch, z), neigung, 0.0, 0)
		if not steg:
			_quader(teile, HOLZ, Vector3(laenge - 0.4, 0.07, 0.07), Vector3(0, hoch * 0.5, z), neigung, 0.0, 0)
	# Joche: Pfostenpaare bis zum Boden mit Querriegel und Kreuzstreben, alle ~5–6 m
	var feld := 5.0 if steg else 6.0
	var anzahl := int((laenge - 2.0 * AUFLAGE) / feld)
	for i in range(1, anzahl + 1):
		var jx := lerpf(-laenge / 2.0 + AUFLAGE, laenge / 2.0 - AUFLAGE, float(i) / float(anzahl + 1))
		var oben := _gekippt(Vector3(jx, -0.37, 0), neigung).y
		var unten: float = boden.call(jx) - 0.6
		var h := oben - unten
		if h < 0.8:
			continue
		var zp := db / 2.0 - 0.2
		for seite in [-1.0, 1.0]:
			_senkrecht(teile, HOLZ, Vector3(0.24, h, 0.24), Vector3(jx, unten + h / 2.0, seite * zp))
		_senkrecht(teile, HOLZ, Vector3(0.26, 0.26, db + 0.3), Vector3(jx, oben - 0.13, 0))
		if h > 2.2:
			# Kreuzstreben zwischen den Pfosten
			var sh := minf(h - 0.8, 3.5)
			var lang := Vector2(zp * 2.0, sh).length()
			var winkel := atan2(sh, zp * 2.0)
			for s in [-1.0, 1.0]:
				var mi := Vector3(jx, oben - 0.4 - sh / 2.0, 0)
				_quader_frei(teile, HOLZ_ALT, Vector3(0.12, 0.16, lang), mi, Basis(Vector3.RIGHT, s * winkel))


# ---------- Stein ----------
static func _stein(teile: Dictionary, laenge: float, breite: float, neigung: float, boden: Callable, rng: RandomNumberGenerator) -> void:
	var db := _deckbreite("strasse", breite)
	# Fahrbahnplatte und Gesims
	_quader(teile, STEIN, Vector3(laenge, 0.7, db), Vector3(0, -0.35, 0), neigung, 0.0, 0)
	for seite in [-1.0, 1.0]:
		_quader(teile, STEIN, Vector3(laenge + 0.1, 0.18, 0.3), Vector3(0, -0.62, seite * (db / 2.0 + 0.08)), neigung, 0.0, 0)
		# Brüstung in Blöcken, mit Deckstein
		var z: float = seite * (db / 2.0 - 0.2)
		var x := -laenge / 2.0
		while x < laenge / 2.0 - 0.05:
			var w := minf(rng.randf_range(0.9, 1.4), laenge / 2.0 - x)
			_quader(teile, STEIN, Vector3(w - 0.02, 0.75, 0.4), Vector3(x + w / 2.0, 0.375, z), neigung, 0.0, 0)
			x += w
		_quader(teile, STEIN, Vector3(laenge, 0.14, 0.5), Vector3(0, 0.82, z), neigung, 0.0, 0)
	# Pfeiler alle ~9 m, unten breiter, mit spitzem Wellenbrecher quer zur Fahrtrichtung
	var anzahl := int((laenge - 2.0 * AUFLAGE) / 9.0)
	var stuetzen: Array[float] = [-laenge / 2.0 + AUFLAGE]
	for i in range(1, anzahl + 1):
		var px := lerpf(-laenge / 2.0 + AUFLAGE, laenge / 2.0 - AUFLAGE, float(i) / float(anzahl + 1))
		stuetzen.append(px)
		var oben := _gekippt(Vector3(px, -0.7, 0), neigung).y
		var unten: float = boden.call(px) - 0.8
		var h := oben - unten
		if h < 0.8:
			continue
		_senkrecht(teile, STEIN, Vector3(1.6, h, db - 0.4), Vector3(px, unten + h / 2.0, 0))
		var sockel := minf(h, 1.6)
		_senkrecht(teile, STEIN, Vector3(2.0, sockel, db), Vector3(px, unten + sockel / 2.0, 0))
		for seite in [-1.0, 1.0]:
			var spitze := Basis(Vector3.UP, PI / 4.0)
			var hw := minf(h, 2.6)
			_quader_frei(teile, STEIN, Vector3(1.3, hw, 1.3), Vector3(px, unten + hw / 2.0, seite * db / 2.0), spitze)
	stuetzen.append(laenge / 2.0 - AUFLAGE)
	# Bögen zwischen den Stützen: Bogensteine und Zwickelmauer bis unter die Fahrbahn
	for i in range(stuetzen.size() - 1):
		var x0: float = stuetzen[i] + (0.8 if i > 0 else 0.0)
		var x1: float = stuetzen[i + 1] - (0.8 if i + 1 < stuetzen.size() - 1 else 0.0)
		var spann := x1 - x0
		if spann < 1.5:
			continue
		var xm := (x0 + x1) / 2.0
		var deck_u := _gekippt(Vector3(xm, -0.7, 0), neigung).y
		var frei: float = deck_u - max(boden.call(xm), boden.call(x0), boden.call(x1))
		if frei < 1.2:
			continue
		# Stich: Halbkreis, wenn genug Platz, sonst flacher Segmentbogen
		var stich := minf(spann / 2.0, frei - 0.6)
		var radius := (spann * spann / 4.0 + stich * stich) / (2.0 * stich)
		var kreis_y := deck_u - 0.95 - radius # Kreismitte: Bogenscheitel (Ring 0,6 m) liegt 0,35 m unter der Platte
		var halb_w := asin(clampf(spann / 2.0 / radius, -1.0, 1.0))
		var steine := maxi(5, int(radius * halb_w * 2.0 / 0.55))
		for k in steine:
			var w := lerpf(-halb_w, halb_w, (float(k) + 0.5) / float(steine))
			var bogen_l := radius * halb_w * 2.0 / float(steine)
			var pos := Vector3(xm + radius * sin(w), kreis_y + radius * cos(w) + 0.3, 0)
			_quader_frei(teile, STEIN, Vector3(bogen_l - 0.03, 0.6, db + 0.06), pos, Basis(Vector3.BACK, -w), 0)
		# Zwickel: senkrechte Streifen von der Bogenoberkante bis unter die Platte
		var x := x0
		while x < x1:
			var sx := minf(0.6, x1 - x)
			var cx := x + sx / 2.0
			var dx := clampf(cx - xm, -radius, radius)
			var bogen_oben := kreis_y + sqrt(maxf(0.0, radius * radius - dx * dx)) + 0.55
			var deck := _gekippt(Vector3(cx, -0.65, 0), neigung).y
			if deck - bogen_oben > 0.05:
				_senkrecht(teile, STEIN, Vector3(sx, deck - bogen_oben, db - 0.2), Vector3(cx, (deck + bogen_oben) / 2.0, 0))
			x += sx
	# Widerlager an den Enden
	for seite in [-1.0, 1.0]:
		var ex: float = seite * (laenge / 2.0 - AUFLAGE + 0.6)
		var oben := _gekippt(Vector3(ex, -0.7, 0), neigung).y
		var unten: float = boden.call(ex) - 1.0
		if oben - unten > 0.6:
			_senkrecht(teile, STEIN, Vector3(1.6, oben - unten, db + 0.4), Vector3(ex, (oben + unten) / 2.0, 0))


# ---------- Quader in einen SurfaceTool je Material ----------
## Quader im geneigten Deck-System; drehung = zusätzliche Drehung um die Hochachse (Unregelmäßigkeit),
## lang = Achse, entlang der die Maserung läuft (0 = x, 1 = y, 2 = z), senkrecht = Pfosten bleiben lotrecht
static func _quader(teile: Dictionary, mat: Material, groesse: Vector3, pos: Vector3, neigung: float, drehung: float, lang: int, senkrecht := false) -> void:
	var basis := Basis(Vector3.UP, drehung)
	if not senkrecht:
		basis = Basis(Vector3.BACK, neigung) * basis
	_quader_frei(teile, mat, groesse, _gekippt(pos, neigung), basis, lang)


static func _senkrecht(teile: Dictionary, mat: Material, groesse: Vector3, pos: Vector3) -> void:
	_quader_frei(teile, mat, groesse, pos, Basis.IDENTITY, 1)


static func _quader_frei(teile: Dictionary, mat: Material, groesse: Vector3, pos: Vector3, basis: Basis, lang := -1) -> void:
	if not teile.has(mat):
		var neu := SurfaceTool.new()
		neu.begin(Mesh.PRIMITIVE_TRIANGLES)
		teile[mat] = neu
	var st: SurfaceTool = teile[mat]
	if lang < 0:
		lang = 0 if groesse.x >= maxf(groesse.y, groesse.z) else (1 if groesse.y >= groesse.z else 2)
	var h := groesse / 2.0
	# je Fläche: Normale n, Achsen u/v in der Fläche (u läuft entlang der Maserung, wenn möglich)
	for n in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var achsen := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
		var ni := 0 if n.x != 0 else (1 if n.y != 0 else 2)
		var rest := [0, 1, 2]
		rest.erase(ni)
		var ui: int = lang if lang != ni else rest[0]
		var vi: int = rest[0] if rest[0] != ui else rest[1]
		var u: Vector3 = achsen[ui]
		var v: Vector3 = achsen[vi]
		if n.dot(u.cross(v)) < 0:
			v = -v
		var ecken := []
		for e in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			ecken.append((n + u * e[0] + v * e[1]) * h)
		var welt_n: Vector3 = (basis * n).normalized()
		for k in [0, 2, 1, 0, 3, 2]: # Godot: Vorderseite im Uhrzeigersinn
			var p: Vector3 = ecken[k]
			st.set_normal(welt_n)
			st.set_uv(Vector2(p.dot(u) / 1.5, p.dot(v) / 1.5) + Vector2(pos.x + pos.z, pos.y) * 0.37)
			st.add_vertex(pos + basis * p)
