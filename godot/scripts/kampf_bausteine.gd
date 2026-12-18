extends Node
## Kampfsystem mit Baustein-Slots (Philipp, 18.12.): statt fester Fähigkeiten hat man 3 Slots
## (Linksklick, Rechtsklick, Q). In jedem Slot steckt ein Basic (Grundangriff, Drehattacke, Block …),
## dazu bis zu 2 Effekte (was ein Treffer bewirkt) und 2 Reaktionen (wenn X passiert, dann Y).
## Der Waffenrang (Meisterschaft 0–20) schaltet die Bausteine frei. Alle Waffen sprechen dieselbe Sprache
## der Zustände (Blutung, Brennend, Schock …), darum wirken auch Kombinationen zwischen zwei Waffen.
## Daten: data/kampf_bausteine.json (Game.kampf_daten). Hängt als Kind am Spieler (player.kampf).
##
## Endlosschleifen werden gebremst:
## - Folgeangriffe (Wirbelwind, Beben …) kosten Ausdauer, jeder weitere in einer Serie mehr.
## - Jede Folge in einer Serie hebt die Zähler-Schwelle um 2 (Serie endet nach 4 s ohne Folge).
## - Treffer von Folgeangriffen geben nur halben Zähler, nach 3 Generationen löst nichts mehr aus.

const FX := preload("res://scripts/fx.gd")
const ProjectileScript := preload("res://scripts/projectile.gd")

const AKTIONEN := ["attack", "block", "skill_1"]
const SLOTS := 3
const HIT_ARTEN := ["treffer_auf", "krit", "toetung"]

var p = null # Spieler
var zaehler := 0.0
var zaehler_ruhe := 0.0
var cooldowns: Array = [0.0, 0.0, 0.0]
var cooldown_max: Array = [1.0, 1.0, 1.0]
var sperren: Dictionary = {} # Schlüssel -> Zeitpunkt, ab dem wieder ausgelöst werden darf
var serie := 0
var serie_zeit := 0.0
var letztes_ziel = null
var laufend: Array = [] # laufende Folgeangriffe (Kreise, Wellen)
var halten_slot := -1 # Slot, dessen Basic gerade gehalten wird (Spannen, Zielen)
var halten_zeit := 0.0
var ausgeloest: Array = [] # Reaktionen, die vor dem Schaden schon ausgelöst haben (treffer_auf)
var _im_element := false


func _init(spieler) -> void:
	p = spieler
	name = "Kampf"


func regeln() -> Dictionary:
	return Game.kampf_daten.get("regeln", {})


func _r(key: String, fallback: float) -> float:
	return float(regeln().get(key, fallback))


func _ready() -> void:
	if not Game.zustand_ereignis.is_connected(_zustand_ereignis):
		Game.zustand_ereignis.connect(_zustand_ereignis)


func _exit_tree() -> void:
	if Game.zustand_ereignis.is_connected(_zustand_ereignis):
		Game.zustand_ereignis.disconnect(_zustand_ereignis)


# --- Daten und Slots ----------------------------------------------------

func waffe(typ := "") -> Dictionary:
	return Game.kampf_waffe(p.weapon_type if typ == "" else typ)


func zaehler_name() -> String:
	return String(waffe().get("zaehler", {}).get("name", "Zähler"))


func zaehler_max() -> float:
	return float(waffe().get("zaehler", {}).get("max", _r("zaehler_max", 10.0)))


func rang(typ := "") -> int:
	if Game.sandbox:
		return Game.MAX_MASTERY_LEVEL
	return int(p._mastery(p.weapon_type if typ == "" else typ)["level"])


func frei(b: Dictionary, typ := "") -> bool:
	return int(b.get("rang", 0)) <= rang(typ)


## Slot-Belegung der Waffe: {"basic": id, "effekte": [ids], "reaktionen": [ids]}
func slot(i: int, typ := "") -> Dictionary:
	if typ == "":
		typ = p.weapon_type
	if not p.kampf_slots.has(typ):
		p.kampf_slots[typ] = standard_slots(typ, Game.sandbox)
	var liste: Array = p.kampf_slots[typ]
	while liste.size() < SLOTS:
		liste.append({"basic": "", "effekte": [], "reaktionen": []})
	return liste[i]


## Am Anfang sind alle drei Slots der Grundangriff. Mit `vorschlag` (Sandbox) ein fertiger Aufbau zum Ausprobieren.
func standard_slots(typ: String, vorschlag: bool) -> Array:
	var w := waffe(typ)
	var basics: Array = w.get("basics", [])
	var grund: String = basics[0]["id"] if not basics.is_empty() else ""
	if not vorschlag:
		return [{"basic": grund, "effekte": [], "reaktionen": []}, {"basic": grund, "effekte": [], "reaktionen": []},
			{"basic": grund, "effekte": [], "reaktionen": []}]
	if w.has("vorschlag"):
		return w["vorschlag"].duplicate(true)
	var e: Array = w.get("effekte", [])
	var r: Array = w.get("reaktionen", [])
	var ids := func(liste: Array, idx: Array) -> Array:
		var out: Array = []
		for k in idx:
			if k < liste.size():
				out.append(liste[k]["id"])
		return out
	return [
		{"basic": grund, "effekte": ids.call(e, [0, 1]), "reaktionen": ids.call(r, [0, 3])},
		{"basic": basics[1]["id"] if basics.size() > 1 else grund, "effekte": ids.call(e, [0, 2]), "reaktionen": ids.call(r, [1, 4])},
		{"basic": basics[2]["id"] if basics.size() > 2 else grund, "effekte": ids.call(e, [3, 4]), "reaktionen": ids.call(r, [2])},
	]


func basic(i: int) -> Dictionary:
	var b := Game.kampf_baustein(String(slot(i)["basic"]))
	if b.is_empty() or not frei(b):
		var basics: Array = waffe().get("basics", [])
		return basics[0] if not basics.is_empty() else {}
	return b


## Bausteine eines Slots, die freigeschaltet sind (`art` = "effekte" oder "reaktionen").
func bausteine(i: int, art: String) -> Array:
	var out: Array = []
	for id in slot(i).get(art, []):
		var b := Game.kampf_baustein(String(id))
		if not b.is_empty() and frei(b) and Game.kampf_baustein_waffe(String(id)) == p.weapon_type:
			out.append(b)
	return out


func setzen(i: int, art: String, platz: int, id: String) -> void:
	var s := slot(i)
	if art == "basic":
		s["basic"] = id
		cooldowns[i] = 0.0
		return
	var liste: Array = s.get(art, [])
	while liste.size() <= platz:
		liste.append("")
	liste[platz] = id
	while not liste.is_empty() and liste[-1] == "":
		liste.pop_back()
	s[art] = liste


## Info für die Leiste im HUD.
func slot_info(i: int) -> Dictionary:
	var b := basic(i)
	return {"name": String(b.get("name", "")), "key": ["LMT", "RMT", "Q"][i], "cooldown": maxf(float(cooldown_max[i]), 0.01),
		"remaining": float(cooldowns[i])}


# --- Eingabe ------------------------------------------------------------

func zielt() -> bool:
	if halten_slot < 0:
		return false
	return String(basic(halten_slot).get("art", "")) in ["zielschuss", "schuss"] and p.is_ranged()


func block_gedrueckt() -> bool:
	for i in SLOTS:
		if String(basic(i).get("art", "")) == "block" and Input.is_action_pressed(AKTIONEN[i]):
			return true
	return false


func parade_fenster() -> float:
	for i in SLOTS:
		var b := basic(i)
		if String(b.get("art", "")) == "block":
			return float(b.get("parade_fenster", 0.25))
	return 0.25


## Wird vom Spieler je Physik-Bild aufgerufen (statt der alten Angriffs-Eingabe).
func eingabe(delta: float) -> void:
	if p.swallow_click:
		if not Input.is_action_pressed("attack"):
			p.swallow_click = false
		return
	# laufendes Halten (Spannen, Zielen) zuerst
	if halten_slot >= 0:
		halten_zeit += delta
		if not Input.is_action_pressed(AKTIONEN[halten_slot]):
			var i := halten_slot
			halten_slot = -1
			_loslassen(i)
		return
	for i in SLOTS:
		var b := basic(i)
		var aktion: String = AKTIONEN[i]
		match String(b.get("art", "")):
			"block":
				pass # über block_gedrueckt() in player._state_normal
			"zauber":
				if Input.is_action_pressed(aktion) and p.state == p.State.NORMAL and p.cast_cooldown <= 0.0:
					if p.silence_time <= 0.0:
						p.kampf_ctx = _ctx(i)
						p._fire_ranged(1.0)
					elif Input.is_action_just_pressed(aktion):
						p._can_cast()
			"schuss":
				if Input.is_action_just_pressed(aktion) and p.state == p.State.NORMAL:
					_schuss_start(i)
			"zielschuss":
				if Input.is_action_just_pressed(aktion) and p.state == p.State.NORMAL and _bereit(i):
					halten_slot = i
					halten_zeit = 0.0
					p._begin_action({"kind": "draw", "duration": INF, "hits": [], "slot": i})
			"schlag":
				if Input.is_action_just_pressed(aktion):
					if p.state == p.State.NORMAL:
						_schlag(i, b)
					elif p.state == p.State.ACTION and p.action.get("kind") == "light" \
							and int(p.action.get("ctx", {}).get("slot", -1)) == i:
						p.buffered_light = true
			_:
				if Input.is_action_just_pressed(aktion) and p.state == p.State.NORMAL:
					ausloesen(i)


func _ctx(i: int, gen := 0) -> Dictionary:
	return {"slot": i, "gen": gen, "basic": gen == 0}


func _bereit(i: int) -> bool:
	if float(cooldowns[i]) > 0.0:
		p.message.emit("%s ist noch nicht bereit" % basic(i).get("name", ""))
		return false
	return true


func _abklingzeit_setzen(i: int, b: Dictionary) -> void:
	var cd := float(b.get("abklingzeit", 0.0)) * (1.0 - clampf(p.bonus("cooldown_pct"), 0.0, 0.6))
	cooldowns[i] = cd
	cooldown_max[i] = maxf(cd, 0.01)


func _schlag(i: int, b: Dictionary) -> void:
	p.kampf_ctx = _ctx(i)
	if p.weapon_def.get("light", []).is_empty(): # Leerenhandschuh: Klinge aus dem Handschuh
		p.set_magieklinge(true)
		var licht: Array = Game.weapon_def("sword_shield").get("light", [])
		if p.combo_timer <= 0.0:
			p.combo_index = 0
		p._begin_melee(licht[p.combo_index % licht.size()], "light")
		p.combo_index += 1
		return
	p._start_light()


func _schuss_start(i: int) -> void:
	var r: Dictionary = p.weapon_def.get("ranged", {})
	if r.is_empty():
		return
	p.kampf_ctx = _ctx(i)
	if r.get("kind", "") == "bow":
		halten_slot = i
		halten_zeit = 0.0
		p._begin_action({"kind": "draw", "duration": INF, "hits": [], "slot": i})
		if p.anim_figur:
			p.anim_figur.satz_einmal("spannen", "", float(r.get("draw_time", 0.9)) * 0.6)
	elif p.ranged_loaded:
		p._fire_ranged(1.0)


func _loslassen(i: int) -> void:
	var b := basic(i)
	if p.state != p.State.ACTION or p.action.get("kind") != "draw":
		return
	var r: Dictionary = p.weapon_def.get("ranged", {})
	p.kampf_ctx = _ctx(i)
	if String(b.get("art", "")) == "schuss":
		var draw_time: float = float(r.get("draw_time", 0.9)) / (1.0 + float(p.bonus("reload_pct")))
		p._fire_ranged(clampf(halten_zeit / draw_time, 0.25, 1.0))
		return
	# Zielschuss: bis 1,5 s Zielen gibt bis +100 % Schaden
	var faktor := 1.0 + clampf(halten_zeit / 1.5, 0.0, 1.0)
	p._end_action(false)
	_abklingzeit_setzen(i, b)
	p._cast_skill({"id": b["id"], "skill": {"template": "shot", "mult": float(b.get("mult", 1.5)) * faktor,
		"projectile": r.get("projectile", "bolt"), "speed": float(r.get("speed", 80)) * 1.3, "gravity": float(r.get("gravity", 0.0)),
		"kb": 4, "stag": 0.8}})
	if faktor >= 1.99:
		FX.popup(get_tree(), p.global_position + Vector3(0, 2.3, 0), "Voll gezielt", Color(1.0, 0.85, 0.4), 40)


## Löst das Basic eines Slots aus (alles außer Schlag, Schuss, Zauber, Block).
func ausloesen(i: int) -> void:
	var b := basic(i)
	var art := String(b.get("art", ""))
	if not _bereit(i):
		return
	if art == "schwer":
		var vorher: float = p.stamina
		p.kampf_ctx = _ctx(i)
		p._start_heavy()
		if p.state == p.State.ACTION and p.action.get("heavy", false):
			p.action["mult"] = float(p.action["mult"]) * float(b.get("mult_faktor", 1.0))
			_abklingzeit_setzen(i, b)
		elif p.stamina == vorher:
			return
		return
	if float(b.get("ausdauer", 0.0)) > 0.0:
		if p.stamina < float(b["ausdauer"]) * 0.5:
			p.message.emit("Zu wenig Ausdauer")
			return
		p._use_stamina(float(b["ausdauer"]), 0.4)
	var skill := _vorlage(b)
	if skill.is_empty():
		return
	_abklingzeit_setzen(i, b)
	p.kampf_ctx = _ctx(i)
	p._cast_skill({"id": b["id"], "skill": skill})
	if art == "rueckzug": # nach dem Rücksprung schießen
		var r: Dictionary = p.weapon_def.get("ranged", {})
		p._spawn_projectiles({"mult": float(b.get("mult", 1.0)), "projectile": r.get("projectile", "arrow"),
			"speed": float(r.get("speed", 60)), "gravity": float(r.get("gravity", 0.0)), "kb": 2, "stag": 0.4})


## Baut aus einem Basic die Vorlage für player._cast_skill (strike, dash, leap, shot, zone, beam, evade).
func _vorlage(b: Dictionary) -> Dictionary:
	var r: Dictionary = p.weapon_def.get("ranged", {})
	var m := float(b.get("mult", 1.0))
	match String(b.get("art", "")):
		"dreh":
			return {"template": "strike", "hits": int(b.get("treffer", 3)), "interval": float(b.get("intervall", 0.15)),
				"mult": m, "range": float(b.get("reichweite", 2.6)), "arc": 360, "spin": true, "windup": 0.12,
				"duration": 0.3 + 0.15 * int(b.get("treffer", 3)), "kb": float(b.get("kb", 3)), "stag": float(b.get("stag", 0.5))}
		"stoss":
			return {"template": "strike", "hits": int(b.get("treffer", 1)), "interval": float(b.get("intervall", 0.12)),
				"mult": m, "range": float(b.get("reichweite", 3.0)), "arc": float(b.get("bogen", 40)), "windup": 0.18,
				"duration": 0.45, "kb": float(b.get("kb", 2)), "stag": float(b.get("stag", 0.5)), "style": "h_right"}
		"nova":
			return {"template": "strike", "hits": 1, "mult": m, "range": float(b.get("radius", 3.5)), "arc": 360, "windup": 0.3,
				"duration": 0.6, "kb": float(b.get("kb", 4)), "stag": float(b.get("stag", 0.7)), "shockwave": true, "style": "big_overhead"}
		"welle":
			return {"template": "strike", "hits": 1, "mult": m, "range": float(b.get("reichweite", 6.0)), "arc": float(b.get("bogen", 70)),
				"windup": 0.25, "duration": 0.55, "kb": 2, "stag": 0.4, "shockwave": true, "style": "cast" if p.is_magic() else "h_right"}
		"ansturm":
			return {"template": "dash", "distance": float(b.get("distanz", 6)), "time": float(b.get("zeit", 0.35)), "mult": m,
				"kb": float(b.get("kb", 5)), "stag": float(b.get("stag", 0.8))}
		"sprung":
			return {"template": "leap", "distance": float(b.get("distanz", 6)), "time": float(b.get("zeit", 0.6)), "mult": m,
				"radius": float(b.get("radius", 3.0)), "kb": 5, "stag": 1.0}
		"wurf":
			return {"template": "shot", "mult": m, "projectile": b.get("geschoss", "bolt"), "speed": 45.0, "gravity": 3.0,
				"count": int(b.get("anzahl", 1)), "spread": float(b.get("streuung", 0.0)), "pierce": b.get("durch", false),
				"kb": 2, "stag": 0.5}
		"salve", "zauber_einzel":
			return {"template": "shot", "mult": m * float(r.get("mult", 1.0)), "projectile": r.get("projectile", "arrow"),
				"speed": float(r.get("speed", 60)), "gravity": float(r.get("gravity", 0.0)), "count": int(b.get("anzahl", 1)),
				"spread": float(b.get("streuung", 0.0)), "life": float(b.get("lebensdauer", 3.0)), "chain": int(b.get("kette", 0)),
				"kb": float(r.get("kb", 1)), "stag": float(r.get("stag", 0.3)), "effects": r.get("effects", {})}
		"regen":
			return {"template": "zone", "mult": m, "radius": float(b.get("radius", 4.0)), "ticks": int(b.get("ticks", 5)),
				"interval": float(b.get("intervall", 0.4)), "delay": float(b.get("verzoegerung", 0.0)), "once": int(b.get("ticks", 5)) == 1}
		"falle":
			return {"template": "zone", "mult": m, "radius": float(b.get("radius", 3.0)), "ticks": 1, "once": true}
		"heilkreis":
			return {"template": "zone", "mult": 0.0, "radius": float(b.get("radius", 4.0)), "ticks": int(b.get("ticks", 8)),
				"interval": float(b.get("intervall", 0.5)), "heal": float(b.get("heilung", 0.03)), "at_self": true}
		"strahl":
			return {"template": "beam", "mult": m, "duration": float(b.get("dauer", 1.5)), "interval": 0.15,
				"range": float(b.get("reichweite", 18.0))}
		"rueckzug":
			return {"template": "evade", "back": true, "distance": float(b.get("distanz", 5)), "time": 0.3, "iframes": 0.35}
	return {}


# --- Ablauf -------------------------------------------------------------

func _physics_process(delta: float) -> void:
	for i in SLOTS:
		cooldowns[i] = maxf(float(cooldowns[i]) - delta, 0.0)
	if serie > 0:
		serie_zeit -= delta
		if serie_zeit <= 0.0:
			serie = 0
	if zaehler > 0.0:
		zaehler_ruhe += delta
		if zaehler_ruhe > _r("zaehler_verfall", 8.0):
			zaehler = maxf(zaehler - delta * 2.0, 0.0)
	for k in range(laufend.size() - 1, -1, -1):
		var f: Dictionary = laufend[k]
		f["timer"] = float(f["timer"]) - delta
		if float(f["timer"]) > 0.0:
			continue
		f["timer"] = float(f.get("intervall", 0.3))
		f["rest"] = int(f["rest"]) - 1
		_folge_tick(f)
		if int(f["rest"]) <= 0:
			laufend.remove_at(k)
	if halten_slot >= 0 and p.state != p.State.ACTION:
		halten_slot = -1


## Waffenwechsel: Zähler und laufende Folgen enden.
func waffe_gewechselt() -> void:
	zaehler = 0.0
	laufend.clear()
	halten_slot = -1
	serie = 0


func _jetzt() -> float:
	return Time.get_ticks_msec() / 1000.0


func _gesperrt(key: String) -> bool:
	return float(sperren.get(key, 0.0)) > _jetzt()


func _sperren(key: String, dauer: float) -> void:
	sperren[key] = _jetzt() + dauer


func zaehler_plus(menge: float, gen := 0) -> void:
	if menge <= 0.0:
		return
	if gen > 0:
		menge *= pow(_r("folge_zaehler_faktor", 0.5), gen)
	zaehler = minf(zaehler + menge, zaehler_max())
	zaehler_ruhe = 0.0
	_zaehler_pruefen()


## Reaktionen „bei X Zähler“: Schwelle steigt je Folge in der Serie um 2.
func _zaehler_pruefen() -> void:
	for i in SLOTS:
		for r in bausteine(i, "reaktionen"):
			if String(r.get("bei", "")) != "zaehler":
				continue
			var schwelle := float(r.get("wert", 5)) + serie * _r("serie_schwelle_plus", 2.0)
			if zaehler < schwelle or _gesperrt(r["id"]):
				continue
			if schwelle > zaehler_max():
				continue
			zaehler -= schwelle
			_sperren(r["id"], 0.2)
			_aktionen(r.get("aktion", []), letztes_ziel, i, 1, 0.0, r)
			return


## Vor dem Schaden: Reaktionen „Treffer auf …“, die den Schaden erhöhen. Gibt den Faktor zurück.
func schadens_faktor(enemy, ctx: Dictionary, vorher: Array) -> float:
	ausgeloest.clear()
	var gen := int(ctx.get("gen", 0))
	if gen >= int(_r("max_generation", 3)):
		return 1.0
	var faktor := 1.0
	var i := int(ctx["slot"])
	for r in bausteine(i, "reaktionen"):
		if String(r.get("bei", "")) != "treffer_auf" or not _bedingung(r, vorher, enemy):
			continue
		if not _sperre_ok(r, enemy):
			continue
		ausgeloest.append(r)
		for a in r.get("aktion", []):
			if a.has("schaden"):
				faktor += float(a["schaden"])
	if faktor > 1.0:
		FX.popup(get_tree(), enemy.global_position + Vector3(0, 2.9, 0), String(ausgeloest[0].get("name", "")), Color(1.0, 0.8, 0.4), 34)
	return faktor


func _bedingung(r: Dictionary, vorher: Array, enemy) -> bool:
	var z := String(r.get("zustand", ""))
	if z == "":
		return true
	if z == "drei_zustaende":
		return vorher.size() >= 3
	return vorher.has(z)


func _sperre_ok(r: Dictionary, enemy) -> bool:
	if randf() > float(r.get("chance", 1.0)):
		return false
	var key := String(r["id"])
	var dauer := float(r.get("sperre", 0.0))
	if dauer <= 0.0 and enemy != null: # ohne eigene Sperre: je Ziel kurz gesperrt
		key += str(enemy.get_instance_id())
		dauer = _r("sperre_standard", 0.25)
	if _gesperrt(key):
		return false
	_sperren(key, dauer)
	return true


## Nach jedem Treffer eines Slots (auch von Folgeangriffen): Basic-Aktionen, Effekte, Reaktionen.
var _vorher: Array = []
var _vorher_ziel = null


func nach_treffer(enemy, ctx: Dictionary, betrag: float, krit: bool, vorher: Array, getoetet: bool, schwer: bool) -> void:
	var i := int(ctx["slot"])
	var gen := int(ctx.get("gen", 0))
	letztes_ziel = enemy
	_vorher = vorher
	_vorher_ziel = enemy
	# Zerschmettern (Elementreaktion): schwerer Treffer auf Eingefrorene
	if vorher.has("eingefroren") and schwer and not getoetet:
		_element_ausfuehren(_element("zerschmettern"), enemy)
	if gen >= int(_r("max_generation", 3)):
		ausgeloest.clear()
		return
	if ctx.get("basic", false):
		_aktionen(basic(i).get("aktion", []), enemy, i, gen + 1, betrag, {})
	for e in bausteine(i, "effekte"):
		if randf() <= float(e.get("chance", 1.0)):
			_aktionen(e.get("aktion", []), enemy, i, gen + 1, betrag, e)
	for r in ausgeloest: # „Treffer auf …“: übrige Aktionen nach dem Schaden
		var rest: Array = []
		for a in r.get("aktion", []):
			if not a.has("schaden"):
				rest.append(a)
		_aktionen(rest, enemy, i, gen + 1, betrag, r)
	ausgeloest.clear()
	for r in bausteine(i, "reaktionen"):
		var bei := String(r.get("bei", ""))
		if (bei == "krit" and krit) or (bei == "toetung" and getoetet):
			if _bedingung(r, vorher, enemy) and _sperre_ok(r, null if bei == "toetung" else enemy):
				_aktionen(r.get("aktion", []), enemy, i, gen + 1, betrag, r)


## Ein Schlag hat `anzahl` Gegner getroffen.
func mehrfach(ctx: Dictionary, anzahl: int) -> void:
	if not ctx.has("slot"):
		return
	var i := int(ctx["slot"])
	for r in bausteine(i, "reaktionen"):
		if String(r.get("bei", "")) == "mehrfach" and anzahl >= int(r.get("wert", 3)) and _sperre_ok(r, null):
			_aktionen(r.get("aktion", []), letztes_ziel, i, int(ctx.get("gen", 0)) + 1, 0.0, r)


## Ereignisse des Spielers: "block", "parade", "ausweichen", "getroffen".
func ereignis(art: String) -> void:
	var schon: Array = []
	for i in SLOTS:
		for r in bausteine(i, "reaktionen"):
			if String(r.get("bei", "")) != art or schon.has(r["id"]):
				continue
			schon.append(r["id"])
			if _sperre_ok(r, null):
				_aktionen(r.get("aktion", []), letztes_ziel, i, 1, 0.0, r)


## Zustände auf Gegnern (von enemy.gd über Game.zustand_ereignis): "gesetzt" und "tick".
func _zustand_ereignis(enemy, z: String, art: String) -> void:
	if not is_instance_valid(enemy) or not is_inside_tree():
		return
	if art == "gesetzt":
		_elemente_pruefen(enemy, z)
	var bei := "zustand_tick" if art == "tick" else "zustand_gesetzt"
	if art != "tick" and art != "gesetzt":
		return
	if enemy.global_position.distance_to(p.global_position) > 60.0:
		return
	var schon: Array = []
	for i in SLOTS:
		for r in bausteine(i, "reaktionen"):
			if String(r.get("bei", "")) != bei or String(r.get("zustand", "")) != z or schon.has(r["id"]):
				continue
			schon.append(r["id"])
			if _sperre_ok(r, null):
				_aktionen(r.get("aktion", []), enemy, i, 1, 0.0, r)


# --- Elementreaktionen (gelten für alle Waffen) ------------------------

func _element(id: String) -> Dictionary:
	for e in Game.kampf_daten.get("elementreaktionen", []):
		if e["id"] == id:
			return e
	return {}


func _elemente_pruefen(enemy, z: String) -> void:
	if _im_element or not enemy.is_alive():
		return
	for e in Game.kampf_daten.get("elementreaktionen", []):
		var a := String(e["a"])
		var b := String(e["b"])
		if b in ["schwerer_treffer", "reaktion"]:
			continue
		if (z == a and enemy.hat_zustand(b)) or (z == b and enemy.hat_zustand(a)):
			_element_ausfuehren(e, enemy)
			return


func _element_ausfuehren(e: Dictionary, enemy) -> void:
	if e.is_empty() or _im_element:
		return
	_im_element = true
	var farbe := Color(1.0, 0.95, 0.6)
	FX.popup(get_tree(), enemy.global_position + Vector3(0, 3.1, 0), String(e["name"]) + "!", farbe, 60)
	var bruch: bool = enemy.hat_zustand("geschwaecht")
	if bruch:
		FX.popup(get_tree(), enemy.global_position + Vector3(0, 3.6, 0), "Bruch", Color(0.8, 0.6, 1.0), 40)
	for z in e.get("verbraucht", []):
		if z == "frost" and enemy.is_frozen():
			enemy.break_ice()
		else:
			enemy.zustand_entfernen(String(z))
	_aktionen(e.get("aktion", []), enemy, -1, 9, 0.0, {"bruch": bruch})
	_im_element = false


# --- Aktionen -----------------------------------------------------------

## Führt die Aktionen eines Bausteins aus. `i` = Slot (-1 = Elementreaktion, zählt für keinen Slot),
## `gen` = Generation der Treffer, die daraus entstehen.
func _aktionen(liste: Array, ziel, i: int, gen: int, betrag: float, quelle: Dictionary) -> void:
	var mult_faktor := 1.5 if quelle.get("bruch", false) else 1.0
	for a in liste:
		if randf() > float(a.get("chance", 1.0)):
			continue
		if a.has("zaehler"):
			zaehler_plus(float(a["zaehler"]), maxi(gen - 1, 0) if quelle.get("bei", "") == "" else 0)
		if a.has("zustand") and not a.has("explosion"):
			_zustand(ziel, String(a["zustand"]), a)
		if a.has("verbrauche") and _lebt(ziel):
			var rest: float = ziel.zustand_entfernen(String(a["verbrauche"])) * float(a.get("faktor", 1.0))
			if rest > 0.0:
				FX.popup(get_tree(), ziel.global_position + Vector3(0, 2.9, 0), String(quelle.get("name", "")), Color(1.0, 0.7, 0.4), 36)
				var ziele: Array = [ziel]
				if float(a.get("explosion", 0.0)) > 0.0:
					FX.shockwave(get_tree(), ziel.global_position, float(a["explosion"]), Color(1.0, 0.5, 0.2, 0.6))
					ziele = _gegner_um(ziel.global_position, float(a["explosion"]))
				for e in ziele:
					var menge := rest if e == ziel else rest * 0.5
					e.take_damage(menge, p.global_position, 0.5, 0.2, false, p.weapon_type)
					p.damage_dealt_total += menge
		if a.has("schaden") and quelle.get("bei", "") != "treffer_auf" and _lebt(ziel):
			_treffer(ziel, float(a["schaden"]) * mult_faktor, i, gen)
		if a.has("explosion") and typeof(a["explosion"]) == TYPE_DICTIONARY:
			_explosion(a["explosion"], ziel, i, gen, mult_faktor)
		if a.has("kette") and _lebt(ziel):
			_kette(a["kette"], ziel, i, gen, mult_faktor)
		if a.has("splitter") and ziel != null and is_instance_valid(ziel):
			_splitter(a["splitter"], ziel, i, gen, mult_faktor)
		if a.has("ausbreiten") and ziel != null and is_instance_valid(ziel):
			_ausbreiten(ziel, float(a["ausbreiten"]), String(a.get("nur", "")), int(a.get("anzahl", 99)))
		if a.has("heilen"):
			var h: float = p.heal(p.max_health * float(a["heilen"]))
			if h >= 1.0 and float(a["heilen"]) >= 0.03:
				FX.popup(get_tree(), p.global_position + Vector3(0, 2.1, 0), "+%d" % roundi(h), Color(0.4, 1.0, 0.4), 50)
		if a.has("lebensraub") and betrag > 0.0:
			p.heal(betrag * float(a["lebensraub"]))
		if a.has("ausdauer"):
			p.stamina = minf(p.stamina + float(a["ausdauer"]), p.max_stamina)
		if a.has("abklingzeit"):
			for k in SLOTS:
				cooldowns[k] = maxf(float(cooldowns[k]) - float(a["abklingzeit"]), 0.0)
		if a.has("schild"):
			p._add_shield(p.max_health * float(a["schild"]))
		if a.has("buff"):
			p.buffs.append({"stats": a["buff"].duplicate(), "time": float(a.get("dauer", 3.0))})
		if a.get("krit_naechster", false) and not p.crit_ready:
			p.crit_ready = true
			FX.popup(get_tree(), p.global_position + Vector3(0, 2.4, 0), String(quelle.get("name", "Krit bereit")), Color(1.0, 0.85, 0.4), 40)
		if a.has("zurueckstossen") and _lebt(ziel):
			var weg: Vector3 = ziel.global_position - p.global_position
			weg.y = 0.0
			ziel.knockback_velocity = weg.normalized() * float(a["zurueckstossen"])
		if a.get("nachladen", false):
			p.ranged_loaded = true
		if a.has("blutung_verstaerken") and _lebt(ziel) and ziel.bleed_time > 0.0:
			ziel.bleed_dps *= float(a["blutung_verstaerken"])
		if a.has("folge"):
			_folge_starten(String(a["folge"]), ziel, i)


func _lebt(ziel) -> bool:
	return ziel != null and is_instance_valid(ziel) and ziel.is_alive()


## Zustand auf einen Gegner legen; Schaden je Sekunde rechnet der Spieler aus seiner Waffe.
func _zustand(ziel, z: String, a: Dictionary) -> void:
	if not _lebt(ziel):
		return
	var dps := 0.0
	match z:
		"blutung": dps = p._bleed_dps()
		"brennend": dps = p._burn_dps()
		"gift": dps = p._poison_dps(ziel, false)
	ziel.zustand_setzen(z, float(a.get("dauer", 0.0)), int(a.get("stapel", 1)), float(a.get("staerke", 0.0)), dps, p.weapon_type)


## Schaden durch eine Reaktion oder Folge: läuft über player._deal_damage (Krit, Boni), zählt für den Slot.
func _treffer(ziel, mult: float, i: int, gen: int, kb := 1.0, stag := 0.3, immer_krit := false) -> void:
	if not _lebt(ziel) or mult <= 0.0:
		return
	var ctx := {"gen": gen, "always_crit": immer_krit, "skill": true}
	if i >= 0:
		ctx["slot"] = i
	p._deal_damage(ziel, mult, kb, stag, {}, false, p.global_position, "", ctx)


func _gegner_um(mitte: Vector3, radius: float, ausser = null) -> Array:
	var out: Array = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var e = node
		if e == ausser or not e.is_alive():
			continue
		var d: Vector3 = e.global_position - mitte
		d.y = 0.0
		if d.length() <= radius + float(e.radius):
			out.append(e)
	return out


func _naechste(mitte: Vector3, radius: float, anzahl: int, ausser: Array, nur := "") -> Array:
	var liste: Array = []
	for e in _gegner_um(mitte, radius):
		if ausser.has(e) or (nur != "" and not e.hat_zustand(nur)):
			continue
		liste.append(e)
	liste.sort_custom(func(a, b) -> bool: return a.global_position.distance_to(mitte) < b.global_position.distance_to(mitte))
	return liste.slice(0, anzahl)


func _explosion(d: Dictionary, ziel, i: int, gen: int, mult_faktor := 1.0) -> void:
	var mitte: Vector3 = p.global_position
	if String(d.get("am", "ziel")) == "ziel" and ziel != null and is_instance_valid(ziel):
		mitte = ziel.global_position
	var radius := float(d.get("radius", 3.0))
	var farbe := Color(1.0, 0.6, 0.3, 0.6)
	var z := String(d.get("zustand", ""))
	if z != "" and Game.kampf_daten.get("zustaende", {}).has(z):
		var f: Array = Game.kampf_daten["zustaende"][z]["farbe"]
		farbe = Color(float(f[0]), float(f[1]), float(f[2]), 0.6)
	FX.shockwave(get_tree(), mitte, radius, farbe)
	if float(d.get("heilen", 0.0)) > 0.0:
		var h: float = p.heal(p.max_health * float(d["heilen"]))
		FX.popup(get_tree(), p.global_position + Vector3(0, 2.1, 0), "+%d" % roundi(h), Color(0.4, 1.0, 0.4), 56)
	for e in _gegner_um(mitte, radius):
		_treffer(e, float(d.get("mult", 0.5)) * mult_faktor, i, gen, 3.0, 0.5)
		if z != "":
			_zustand(e, z, d)


func _kette(d: Dictionary, ziel, i: int, gen: int, mult_faktor := 1.0) -> void:
	var getroffen: Array = [ziel]
	var von = ziel
	for k in int(d.get("spruenge", 1)):
		var naechste := _naechste(von.global_position, float(d.get("radius", 8.0)), 1, getroffen, String(d.get("nur", "")))
		if naechste.is_empty():
			return
		var e = naechste[0]
		p._spark_line(von.get_center(), e.get_center())
		_treffer(e, float(d.get("mult", 0.5)) * mult_faktor, i, gen)
		if String(d.get("zustand", "")) != "":
			_zustand(e, String(d["zustand"]), d)
		getroffen.append(e)
		von = e


func _splitter(d: Dictionary, ziel, i: int, gen: int, mult_faktor := 1.0) -> void:
	var mitte: Vector3 = ziel.get_center() if ziel.is_inside_tree() else p.global_position
	for e in _naechste(ziel.global_position, float(d.get("radius", 6.0)), int(d.get("anzahl", 3)), [ziel]):
		FX.beam(get_tree(), mitte, e.get_center(), Color(0.85, 0.9, 1.0), 0.12)
		_treffer(e, float(d.get("mult", 0.4)) * mult_faktor, i, gen)
		if String(d.get("zustand", "")) != "":
			_zustand(e, String(d["zustand"]), d)


## Zustände des Ziels auf Nachbarn übertragen (`nur` = nur diesen Zustand).
func _ausbreiten(ziel, radius: float, nur: String, anzahl: int) -> void:
	# Tote Ziele haben keine Zustände mehr: dann die vor dem Treffer nehmen
	var zustaende: Array = []
	if ziel.is_inside_tree():
		zustaende = ziel.zustaende()
		if zustaende.is_empty() and ziel == _vorher_ziel:
			zustaende = _vorher.filter(func(z): return z in ziel.ZUSTAENDE)
	if nur != "":
		zustaende = [nur] if zustaende.has(nur) else []
	if zustaende.is_empty():
		return
	FX.shockwave(get_tree(), ziel.global_position, radius, Color(0.6, 0.9, 0.4, 0.5))
	for e in _naechste(ziel.global_position, radius, anzahl, [ziel]):
		for z in zustaende:
			_zustand(e, String(z), {"stapel": 2 if z in ["gift", "frost"] else 1})
			p._spark_line(ziel.get_center(), e.get_center())


# --- Folgeangriffe ------------------------------------------------------

func _folge_starten(id: String, ziel, i: int) -> void:
	var f: Dictionary = waffe().get("folgen", {}).get(id, {})
	if f.is_empty():
		return
	# Bremse: Ausdauer, jede weitere Folge in der Serie kostet mehr
	var kosten := _r("folge_ausdauer", 12.0) + serie * _r("folge_ausdauer_plus", 6.0)
	if p.stamina < kosten:
		FX.popup(get_tree(), p.global_position + Vector3(0, 2.4, 0), "Erschöpft", Color(0.7, 0.7, 0.7), 40)
		return
	p._use_stamina(kosten, 0.5)
	serie += 1
	serie_zeit = _r("serie_zeit", 4.0)
	FX.popup(get_tree(), p.global_position + Vector3(0, 2.6, 0), String(f.get("name", id)) + ("" if serie <= 1 else " ×%d" % serie),
		Color(1.0, 0.75, 0.3), 58)
	p.shake = maxf(p.shake, 0.18)
	var gen := 1
	match String(f.get("art", "")):
		"kreis", "welle":
			var lauf := f.duplicate()
			lauf["slot"] = i
			lauf["gen"] = gen
			lauf["rest"] = int(f.get("treffer", f.get("wellen", 1)))
			lauf["timer"] = 0.0
			lauf["intervall"] = float(f.get("intervall", 0.3))
			laufend.append(lauf)
			if f.get("drehen", false) and p.state == p.State.NORMAL:
				p._play_spin(float(f.get("intervall", 0.3)) * int(f.get("treffer", 3)))
		"explosion":
			_explosion(f, ziel if _lebt(ziel) else letztes_ziel, i, gen)
		"einzel":
			var e = _einzelziel(float(f.get("reichweite", 3.5)), ziel)
			if e != null:
				FX.beam(get_tree(), p.global_position + Vector3(0, 1.3, 0), e.get_center(), Color(1.0, 0.9, 0.6), 0.1)
				_treffer(e, float(f.get("mult", 2.0)), i, gen, 3.0, float(f.get("stag", 0.8)), f.get("krit", false))
		"salve":
			var ziele := _naechste(p.global_position, float(f.get("radius", 15.0)), 99, [])
			if ziele.is_empty():
				return
			for k in int(f.get("anzahl", 3)):
				_geschoss(ziele[k % ziele.size()], f, i, gen)
		"blitze":
			var ziele := _naechste(p.global_position, float(f.get("radius", 12.0)), 99, [])
			ziele.shuffle()
			for k in mini(int(f.get("anzahl", 4)), ziele.size() * 2):
				var e = ziele[k % ziele.size()]
				p._spark_line(e.global_position + Vector3(0, 9, 0), e.get_center())
				_treffer(e, float(f.get("mult", 0.5)), i, gen)
				if String(f.get("zustand", "")) != "":
					_zustand(e, String(f["zustand"]), f)


func _folge_tick(f: Dictionary) -> void:
	var i := int(f["slot"])
	var gen := int(f["gen"])
	var z := String(f.get("zustand", ""))
	if String(f["art"]) == "kreis":
		FX.shockwave(get_tree(), p.global_position, float(f.get("radius", 3.0)), Color(1.0, 0.85, 0.6, 0.45))
		for e in _gegner_um(p.global_position, float(f.get("radius", 3.0))):
			_treffer(e, float(f.get("mult", 0.4)), i, gen, 1.5, 0.3)
			if z != "":
				_zustand(e, z, f)
		return
	# Welle: Kegel vor dem Spieler (Blickrichtung der Kamera)
	var fwd: Vector3 = p._cam_forward()
	var reichweite := float(f.get("reichweite", 7.0))
	FX.shockwave(get_tree(), p.global_position + fwd * reichweite * 0.5, reichweite * 0.5, Color(0.9, 0.9, 1.0, 0.5))
	for e in _gegner_um(p.global_position, reichweite):
		var to: Vector3 = e.global_position - p.global_position
		to.y = 0.0
		if to.length() > 0.3 and rad_to_deg(fwd.angle_to(to.normalized())) > float(f.get("bogen", 60)) * 0.5:
			continue
		_treffer(e, float(f.get("mult", 0.7)), i, gen, 3.0, 0.5)
		if z != "":
			_zustand(e, z, f)


func _einzelziel(reichweite: float, ziel):
	if _lebt(ziel) and ziel.global_position.distance_to(p.global_position) <= reichweite + 1.0:
		return ziel
	var liste := _naechste(p.global_position, reichweite, 1, [])
	return null if liste.is_empty() else liste[0]


func _geschoss(ziel, f: Dictionary, i: int, gen: int) -> void:
	var start: Vector3 = p.global_position + Vector3(0, 1.6, 0)
	var g = ProjectileScript.new()
	g.shooter = p
	var r: Dictionary = p.weapon_def.get("ranged", {})
	g.kind = String(f.get("geschoss", r.get("projectile", "bolt")))
	g.tier = 1
	g.color = Game.element_color(p.element())
	g.life = 2.0
	var ziel_punkt: Vector3 = ziel.get_center()
	g.velocity = (ziel_punkt - start).normalized() * 55.0
	g.gravity = 0.0
	g.hit_data = {"mult": float(f.get("mult", 0.5)), "kb": 1.0, "stag": 0.3, "effects": {}, "source": p.weapon_type,
		"skill": true, "kampf": {"slot": i, "gen": gen}}
	g.position = start
	get_tree().current_scene.add_child(g)
