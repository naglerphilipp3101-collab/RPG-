extends Node
## Test des Kampfsystems mit Baustein-Slots:
## Godot --headless --path godot -- --autotest --sandbox --bausteine [--bild <ordner>]
## Prüft die Daten (alle 15 Waffen), jedes Basic jeder Waffe im Kampf, Effekte, Reaktionen, Elementreaktionen,
## die Bremse gegen Endlosschleifen (Philipps Axt-Beispiel), den Slot-Editor und das Speichern der Slots.

const ARTEN := ["schlag", "schwer", "dreh", "stoss", "nova", "welle", "ansturm", "sprung", "block", "wurf", "schuss",
	"salve", "zauber_einzel", "zielschuss", "regen", "falle", "rueckzug", "zauber", "strahl", "heilkreis"]
const PSEUDO := ["eingefroren", "drei_zustaende"]

var player
var hud
var kampf
var fehler := 0
var dummies: Array = []


func _ready() -> void:
	player = get_tree().get_first_node_in_group("player")
	hud = get_tree().current_scene.get_node("HUD")
	hud.help_panel.visible = false
	kampf = player.kampf
	_lauf()


func _check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		fehler += 1
	print("AUTOTEST %s %s%s" % ["OK    " if ok else "FEHLER", name, ("   (" + detail + ")") if detail != "" else ""])


func _warte(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _foto(name: String) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--bild") or DisplayServer.get_name() == "headless":
		return
	await _warte(0.5)
	var ordner: String = args[args.find("--bild") + 1]
	get_viewport().get_texture().get_image().save_png(ordner.path_join(name + ".png"))


func _lauf() -> void:
	# Mit Fenster und --bild nur die Bilder (der ganze Test ist mit Grafik zu langsam)
	if OS.get_cmdline_user_args().has("--bild") and DisplayServer.get_name() != "headless":
		await _warte(1.0)
		await _bilder()
		get_tree().quit()
		return
	_daten_pruefen()
	_check("Sandbox: Bausteine an, Waffenrang 20, Level 100, kein Speichern", Game.sandbox and kampf != null
		and kampf.rang() == Game.MAX_MASTERY_LEVEL and player.char_level == 100 and not Game.saving_enabled)
	await _warte(0.5)
	_gegner_aufstellen(4)
	await _zustaende_testen()
	await _elemente_testen()
	await _axt_schleife()
	await _alle_waffen()
	await _ui_testen()
	_speichern_testen()
	print("AUTOTEST Bausteine: %d Fehler" % fehler)
	get_tree().quit()


# --- Daten --------------------------------------------------------------

func _daten_pruefen() -> void:
	var waffen: Dictionary = Game.kampf_daten.get("waffen", {})
	var zustaende: Dictionary = Game.kampf_daten.get("zustaende", {})
	var ids: Dictionary = {}
	var probleme: Array = []
	for typ in Game.weapons:
		if not waffen.has(typ):
			probleme.append("fehlt: " + typ)
			continue
		var w: Dictionary = waffen[typ]
		if w["basics"].size() < 3 or w["effekte"].size() < 5 or w["reaktionen"].size() < 5:
			probleme.append("%s: zu wenige Bausteine" % typ)
		if int(w["basics"][0].get("rang", 0)) != 0:
			probleme.append("%s: Grundangriff nicht ab Rang 0" % typ)
		for art in ["basics", "effekte", "reaktionen"]:
			for b in w[art]:
				if ids.has(b["id"]):
					probleme.append("doppelt: " + String(b["id"]))
				ids[b["id"]] = true
				if art == "basics" and not ARTEN.has(String(b["art"])):
					probleme.append("Art unbekannt: %s" % b["art"])
				var liste: Array = b.get("aktion", []).duplicate()
				for a in liste:
					if a.has("folge") and not w.get("folgen", {}).has(a["folge"]):
						probleme.append("Folge fehlt: %s" % a["folge"])
					for key in ["zustand", "verbrauche", "nur"]:
						if a.has(key) and not zustaende.has(a[key]):
							probleme.append("Zustand unbekannt: %s" % a[key])
				var z := String(b.get("zustand", ""))
				if z != "" and not zustaende.has(z) and not PSEUDO.has(z):
					probleme.append("Bedingung unbekannt: %s" % z)
	_check("Daten: 15 Waffen mit mind. 3 Basics, 5 Effekten, 5 Reaktionen, alles verknüpft", probleme.is_empty() and waffen.size() == 15,
		", ".join(probleme.slice(0, 6)))
	_check("12 gemeinsame Zustände, 7 Elementreaktionen", zustaende.size() == 12
		and Game.kampf_daten.get("elementreaktionen", []).size() == 7)


func _gegner_aufstellen(anzahl: int) -> void:
	for d in dummies:
		if is_instance_valid(d):
			d.queue_free()
	dummies.clear()
	# alle übrigen Gegner weit weg, damit sie nicht stören
	for e in get_tree().get_nodes_in_group("enemies"):
		e.global_position += Vector3(500, 0, 500)
		e.set_physics_process(false)
	var vorn: Vector3 = player._cam_forward()
	for i in anzahl:
		var e = load("res://scripts/enemy.gd").new()
		e.setup("bandit", player.global_position)
		e.einmalig = true
		get_tree().current_scene.add_child(e)
		var quer := vorn.cross(Vector3.UP)
		e.global_position = player.global_position + vorn * 2.2 + quer * (i - (anzahl - 1) * 0.5) * 1.1
		e.max_health = 1.0e7
		e.health = e.max_health
		e.speed = 0.0
		e.data = e.data.duplicate()
		e.data["damage"] = 1.0
		dummies.append(e)


func _alle_zustaende_weg() -> void:
	for e in dummies:
		for z in e.ZUSTAENDE:
			e.zustand_entfernen(z)
		e.stun_time = 0.0
		e.frozen = false
		e.health = e.max_health


# --- Zustände und Elementreaktionen ------------------------------------

func _zustaende_testen() -> void:
	var e = dummies[0]
	var gesetzt: Array = []
	for z in Game.kampf_daten["zustaende"]:
		e.zustand_setzen(z, 5.0, 1, 0.3, 5.0, "axe")
		if e.hat_zustand(z):
			gesetzt.append(z)
		if z != "verspottet":
			e.zustand_entfernen(z)
	_check("Alle 12 Zustände lassen sich setzen", gesetzt.size() == 12, "%s" % [gesetzt])
	_alle_zustaende_weg()
	# Schock: nächster Treffer +25 %, verbraucht
	var hp: float = e.health
	e.take_damage(100.0, player.global_position, 0, 0)
	var ohne: float = hp - e.health
	e.zustand_setzen("schock", 4.0)
	hp = e.health
	e.take_damage(100.0, player.global_position, 0, 0)
	var mit: float = hp - e.health
	_check("Schock: +25 % auf den nächsten Treffer, danach weg", is_equal_approx(mit / ohne, 1.25) and not e.hat_zustand("schock"),
		"%.2f" % (mit / ohne))
	e.zustand_setzen("festgesetzt", 2.0)
	_check("Festgesetzt: Gegner bewegt sich nicht", e._speed() == 0.0)
	e.zustand_entfernen("festgesetzt")
	await _warte(0.1)


func _elemente_testen() -> void:
	_alle_zustaende_weg()
	var a = dummies[0]
	var b = dummies[1]
	var hp_b: float = b.health
	a.zustand_setzen("brennend", 5.0, 1, 0, 5.0)
	a.zustand_setzen("schock", 4.0)
	_check("Überladung: Brennend + Schock explodiert (Nachbar getroffen, beide verbraucht)",
		not a.hat_zustand("brennend") and not a.hat_zustand("schock") and b.health < hp_b)
	_alle_zustaende_weg()
	a.zustand_setzen("brennend", 5.0, 1, 0, 5.0)
	a.zustand_setzen("frost", 0.0, 1)
	_check("Dampf: Brennend + Frost schwächt", a.hat_zustand("geschwaecht") and not a.hat_zustand("brennend"))
	_alle_zustaende_weg()
	a.zustand_setzen("blutung", 6.0, 1, 0, 4.0)
	a.zustand_setzen("ruestung_reduziert", 0.0, 2)
	_check("Aufreißen: Blutung + Rüstung reduziert = doppelte Blutung", is_equal_approx(a.bleed_dps, 8.0)
		and not a.hat_zustand("ruestung_reduziert"), "%.1f" % a.bleed_dps)
	_alle_zustaende_weg()
	a.zustand_setzen("gift", 0.0, 3, 0, 2.0)
	a.zustand_setzen("brennend", 5.0, 1, 0, 5.0)
	_check("Seuche: Gift + Brennend verbreitet das Gift", b.hat_zustand("gift"))
	_alle_zustaende_weg()
	await _warte(0.1)


# --- Philipps Axt-Beispiel und die Bremse ------------------------------

func _axt_schleife() -> void:
	player.ausruestung_anlegen("axe")
	player.kampf_slots.erase("axe")
	_gegner_aufstellen(5)
	kampf.zaehler = 0.0
	kampf.serie = 0
	player.stamina = player.max_stamina
	var slot2: Dictionary = kampf.slot(1)
	_check("Axt-Vorschlag: Drehhieb + Rasender Hieb + Tiefe Wunden, Wirbelwind + Blutdurst",
		slot2["basic"] == "axe_dreh" and slot2["effekte"].has("axe_rasend") and slot2["reaktionen"].has("axe_wirbelwind"))
	var wirbel := 0
	var max_serie := 0
	var start_ausdauer: float = player.stamina
	for runde in 6:
		player.state = player.State.NORMAL
		kampf.cooldowns[1] = 0.0
		var vor: int = kampf.serie
		kampf.ausloesen(1)
		for t in 12:
			await _warte(0.1)
			max_serie = maxi(max_serie, kampf.serie)
			if kampf.serie > vor:
				wirbel += kampf.serie - vor
				vor = kampf.serie
	var blutet := 0
	for e in dummies:
		if e.hat_zustand("blutung"):
			blutet += 1
	print("AUTOTEST Axt: %d Wirbelwinde, längste Serie %d, Ausdauer %.0f → %.0f, %d bluten" % [wirbel, max_serie, start_ausdauer, player.stamina, blutet])
	_check("Drehhieb lädt Raserei, Wirbelwind löst aus, Blutung kommt dazu", wirbel >= 1 and blutet >= 1)
	_check("Bremse: höchstens 3 Wirbelwinde in einer Serie (Schwelle 5, 7, 9; Max 10)", max_serie <= 3)
	_check("Bremse: Folgen kosten Ausdauer", player.stamina < start_ausdauer or kampf.serie == 0)
	# Blutdurst: Blutungsschaden lädt Raserei, auch ohne Schlag
	kampf.zaehler = 0.0
	kampf.serie = 3 # Schwelle so hoch, dass kein Wirbelwind auslöst
	var e = dummies[0]
	e.zustand_setzen("blutung", 3.0, 1, 0, 3.0)
	await _warte(2.2)
	_check("Blutdurst: Blutungs-Ticks laden Raserei", kampf.zaehler >= 1.0, "%.1f" % kampf.zaehler)
	kampf.serie = 0
	# Generationen: Folgeangriffe geben nur halben Zähler
	kampf.zaehler = 0.0
	kampf.zaehler_plus(1.0, 1)
	_check("Treffer von Folgeangriffen geben halben Zähler", is_equal_approx(kampf.zaehler, 0.5))
	kampf.zaehler = 0.0


# --- Jedes Basic jeder Waffe ------------------------------------------

func _alle_waffen() -> void:
	var ohne_schaden: Array = []
	var zaehler_leer: Array = []
	var folgen := 0
	for typ in Game.weapons:
		player.ausruestung_anlegen(typ)
		player.kampf_slots.erase(typ)
		var start: Vector3 = player.global_position
		_gegner_aufstellen(3)
		kampf.zaehler = 0.0
		var w: Dictionary = kampf.waffe()
		for b in w["basics"]:
			player.global_position = start # Sprung und Ansturm tragen den Spieler sonst an den Gegnern vorbei
			player.velocity = Vector3.ZERO
			player.health = player.max_health
			player.stamina = player.max_stamina
			player.silence_time = 0.0
			player.heat = 0.0
			player.ranged_loaded = true
			kampf.setzen(0, "basic", 0, b["id"])
			kampf.setzen(0, "effekte", 0, w["effekte"][0]["id"])
			kampf.setzen(0, "reaktionen", 0, w["reaktionen"][0]["id"])
			if player.state == player.State.ACTION:
				player._end_action(false)
			player.state = player.State.NORMAL
			kampf.cooldowns[0] = 0.0
			var vorher: float = player.damage_dealt_total
			_basic_ausfuehren(0, b)
			await _warte(1.6)
			if player.state == player.State.ACTION and player.action.get("kind") == "draw":
				kampf.halten_zeit = 1.0
				kampf.halten_slot = -1
				kampf._loslassen(0)
				await _warte(1.0)
			var art := String(b["art"])
			if player.damage_dealt_total <= vorher and not art in ["block", "heilkreis", "falle"]:
				print("AUTOTEST   ohne Schaden: %s, Spieler %s, Gegner %s" % [b["id"], player.global_position, dummies[0].global_position])
				ohne_schaden.append("%s/%s" % [typ, b["id"]])
		if kampf.zaehler <= 0.0 and kampf.serie == 0:
			zaehler_leer.append(typ)
		# Zähler-Reaktion direkt prüfen: Zähler voll -> Folge
		kampf.serie = 0
		kampf.zaehler = 0.0
		var vor_serie: int = kampf.serie
		player.stamina = player.max_stamina
		kampf.letztes_ziel = dummies[0]
		kampf.zaehler_plus(kampf.zaehler_max())
		# Folge gestartet oder Zähler verbraucht (z. B. Bollwerk gibt einen Schild statt einer Folge)
		if kampf.serie > vor_serie or kampf.zaehler < kampf.zaehler_max():
			folgen += 1
		await _warte(0.8)
		kampf.serie = 0
	_check("Jedes Basic aller 15 Waffen macht Schaden (außer Block, Heilkreis, Falle)", ohne_schaden.is_empty(), ", ".join(ohne_schaden))
	_check("Zähler-Effekt lädt bei allen Waffen", zaehler_leer.is_empty(), ", ".join(zaehler_leer))
	_check("Zähler-Reaktion löst bei allen 15 Waffen ihre Folge aus", folgen == 15, "%d" % folgen)
	await _reaktionen_testen()


func _basic_ausfuehren(i: int, b: Dictionary) -> void:
	match String(b["art"]):
		"schlag":
			kampf._schlag(i, b)
		"zauber":
			player.kampf_ctx = kampf._ctx(i)
			player.cast_cooldown = 0.0
			player._fire_ranged(1.0)
		"schuss":
			kampf._schuss_start(i)
			if kampf.halten_slot == i: # Bogen: gespannt halten, dann loslassen
				await _warte(0.9)
				kampf.halten_zeit = 0.9
				kampf.halten_slot = -1
				kampf._loslassen(i)
		"zielschuss":
			kampf.halten_slot = i
			kampf.halten_zeit = 0.0
			player._begin_action({"kind": "draw", "duration": INF, "hits": [], "slot": i})
			await _warte(0.5)
			kampf.halten_zeit = 1.5
			kampf.halten_slot = -1
			kampf._loslassen(i)
		"block":
			pass
		_:
			kampf.ausloesen(i)


func _reaktionen_testen() -> void:
	# Treffer auf … (Ordnungsruf: +60 % auf betäubte Gegner)
	player.ausruestung_anlegen("sword_shield")
	player.kampf_slots.erase("sword_shield")
	_gegner_aufstellen(1)
	var e = dummies[0]
	kampf.setzen(0, "basic", 0, "sws_hieb")
	kampf.setzen(0, "effekte", 0, "")
	kampf.setzen(0, "effekte", 1, "")
	kampf.setzen(0, "reaktionen", 0, "sws_ordnung")
	kampf.setzen(0, "reaktionen", 1, "")
	var normal := _schlag_schaden(e, false)
	var betaeubt := _schlag_schaden(e, true)
	_check("Ordnungsruf: +60 % auf betäubte Gegner", absf(betaeubt / normal - 1.6) < 0.25, "%.2f" % (betaeubt / normal))
	# Tötung (Schlachtrausch: Raserei +3, Heilung)
	player.ausruestung_anlegen("axe")
	player.kampf_slots.erase("axe")
	_gegner_aufstellen(1)
	e = dummies[0]
	kampf.setzen(0, "reaktionen", 0, "axe_schlachtrausch")
	kampf.setzen(0, "effekte", 0, "")
	kampf.setzen(0, "effekte", 1, "")
	kampf.zaehler = 0.0
	kampf.serie = 3
	e.health = 1.0
	player._deal_damage(e, 1.0, 0, 0, {}, false, player.global_position, "", kampf._ctx(0))
	_check("Schlachtrausch: Tötung gibt Raserei +3", is_equal_approx(kampf.zaehler, 3.0), "%.1f" % kampf.zaehler)
	kampf.serie = 0
	# Ereignisse: Ausweichen (Tanz der Klinge macht den nächsten Treffer kritisch)
	player.ausruestung_anlegen("rapier")
	player.kampf_slots.erase("rapier")
	kampf.setzen(0, "reaktionen", 0, "rap_tanz")
	player.crit_ready = false
	kampf.ereignis("ausweichen")
	_check("Tanz der Klinge: nach dem Ausweichen ist der nächste Treffer kritisch", player.crit_ready)
	player.crit_ready = false
	# Parade über den Block-Basic: Gegner betäubt, Riposte
	_gegner_aufstellen(1)
	e = dummies[0]
	kampf.setzen(1, "basic", 0, "rap_parade")
	kampf.setzen(1, "reaktionen", 0, "rap_riposte")
	player.state = player.State.NORMAL
	player.blocking = true
	player.block_start = player._now()
	var vorher: float = player.damage_dealt_total
	player.take_damage(10.0, e.global_position, false, e)
	player.blocking = false
	_check("Parade: Gegner betäubt, Riposte trifft", e.is_stunned() and player.damage_dealt_total > vorher)
	await _warte(0.2)


func _schlag_schaden(e, betaeubt: bool) -> float:
	e.stun_time = 2.0 if betaeubt else 0.0
	var summe := 0.0
	for k in 20:
		kampf.sperren.clear()
		var hp: float = e.health
		player._deal_damage(e, 1.0, 0, 0, {}, false, player.global_position, "", kampf._ctx(0))
		summe += hp - e.health
	e.stun_time = 0.0
	return summe


# --- Oberfläche und Speichern -----------------------------------------

func _ui_testen() -> void:
	player.ausruestung_anlegen("axe")
	hud.menue_oeffnen("waffenrang")
	_check("K öffnet im Bausteine-Modus den Kampfstil statt des Skillbaums", hud.kampfstil_ui.visible and not hud.skill_tree_ui.visible)
	var o: OptionButton = hud.kampfstil_ui.spalten[2]["basic"]
	var idx := -1
	for k in o.item_count:
		if String(o.get_item_metadata(k)) == "axe_wucht":
			idx = k
	o.select(idx)
	o.item_selected.emit(idx)
	_check("Slot-Editor ändert das Basic (Slot 3 = Wuchtschlag)", kampf.slot(2)["basic"] == "axe_wucht" and kampf.slot_info(2)["name"] == "Wuchtschlag")
	var info: Dictionary = player.get_skill_info(3)
	_check("Leiste zeigt den Zähler der Waffe", info.has("zaehler") and info["name"] == "Raserei")
	hud.close_all_windows()
	# Waffenrang sperrt Bausteine (ohne Sandbox)
	Game.sandbox = false
	player._mastery("axe")["level"] = 3
	var gesperrt: bool = not kampf.frei(Game.kampf_baustein("axe_wirbelwind")) and kampf.frei(Game.kampf_baustein("axe_dreh"))
	var effekte: Array = kampf.bausteine(1, "reaktionen")
	Game.sandbox = true
	player._mastery("axe")["level"] = Game.MAX_MASTERY_LEVEL
	_check("Waffenrang 3: Drehhieb frei, Wirbelwind (Rang 4) gesperrt und wirkungslos", gesperrt and effekte.is_empty())
	await _warte(0.1)


func _speichern_testen() -> void:
	var daten: Dictionary = player.to_save()
	_check("Slots werden gespeichert", daten.get("kampf_slots", {}).get("axe", []).size() == 3)
	player.kampf_einschalten(false)
	var info: Dictionary = player.get_skill_info(0)
	_check("Ohne Bausteine gilt wieder der Skillbaum (Q/E/R)", info["key"] == "Q")
	player.kampf_einschalten(true)
	kampf = player.kampf


func _bilder() -> void:
	player.ausruestung_anlegen("axe")
	player.kampf_slots.erase("axe")
	_gegner_aufstellen(5)
	for e in dummies:
		e.health = 400.0
		e.max_health = 400.0
	hud.menue_oeffnen("waffenrang")
	await _foto("kampfstil_slots")
	hud.close_all_windows()
	kampf.zaehler = 4.0
	for k in 3:
		player.state = player.State.NORMAL
		kampf.cooldowns[1] = 0.0
		kampf.ausloesen(1)
		await _warte(0.5)
	await _foto("kampf_wirbelwind")
