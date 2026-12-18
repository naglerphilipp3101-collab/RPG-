extends CharacterBody3D
## Gegner mit Zustandsmaschine: Umherstreifen, Verfolgen, angekündigter Angriff, Taumeln, Rückkehr.
## Werte kommen aus data/enemies.json.

const FX := preload("res://scripts/fx.gd")
const MeshUtil := preload("res://scripts/mesh_util.gd")
const LootBagScript := preload("res://scripts/loot_bag.gd")

const GRAVITY := 18.0
const LEASH_DISTANCE := 35.0
const ALERT_RADIUS := 12.0
const WANDER_RADIUS := 6.0
const BAR_VISIBLE_DISTANCE := 35.0
const WEAPON_REST := Vector3(30, 0, 0)

enum State { IDLE, CHASE, WINDUP, STRIKE, RECOVER, STAGGER, RETURN, DEAD }

var type_id := ""
var data: Dictionary = {}
var home := Vector3.ZERO
var radius := 0.5
var max_health := 100.0
var health := 100.0
var speed := 4.0
var base_scale := 1.0

var state: State = State.IDLE
var state_timer := 0.0
var wander_target := Vector3.ZERO
var wander_timer := 0.0
var attack_cooldown := 0.0
var strike_done := false
var move_velocity := Vector3.ZERO
var knockback_velocity := Vector3.ZERO
var player = null
var dt := 0.0
var shown_ratio := -1.0
var life_id := 0 # zählt Tode, damit alte Timer nach dem Wiedererscheinen ignoriert werden
var corpse_present := false
var einmalig := false # von einer Quest erschaffen: erscheint nach dem Tod nicht wieder (scripts/quest_welt.gd)
var interact_radius := 2.0
var bleed_dps := 0.0
var bleed_time := 0.0
var bleed_tick := 0.0
var bleed_source := "" # Waffenart, die die Blutung verursacht hat
var damage_by_source: Dictionary = {} # Waffenart -> Schaden in diesem Leben (für Waffen-EP nach Schadensanteil)
# Schwächungen durch Waffen (M6)
const MAX_STACKS := 10
const SUNDER_PER_STACK := 0.03 # Rüstungsbruch: +3 % erlittener Schaden je Stapel
const SUNDER_TIME := 8.0
const POISON_TIME := 6.0
var sunder_stacks := 0
var sunder_time := 0.0
var poison_stacks := 0
var poison_dps := 0.0 # Schaden je Stapel und Sekunde
var poison_time := 0.0
var poison_tick := 0.0
var poison_source := ""
var stun_time := 0.0
var stun_meter := 0.0 # Erschütterung (Hammer): bei 1 betäubt
var taunt_time := 0.0
# Magie (M7): Brennen, Frost (5 Stapel = eingefroren, danach kurz immun)
const FROST_MAX := 5
const FROST_SLOW := 0.1 # je Stapel
const FROST_TIME := 4.0
const FREEZE_TIME := 1.5
const FREEZE_IMMUNE := 3.0
var burn_dps := 0.0
var burn_time := 0.0
var burn_tick := 0.0
var burn_source := ""
var frost_stacks := 0
var frost_time := 0.0
var frozen := false
var freeze_immune := 0.0
var slow_pct := 0.0 # Verlangsamung durch Fähigkeiten
var slow_time := 0.0
var expose_pct := 0.0 # erhöhter erlittener Schaden
var expose_time := 0.0
# Kampf-Bausteine (18.12.): weitere Zustände der gemeinsamen Sprache
const SCHOCK_BONUS := 0.25 # nächster Treffer +25 %, verbraucht den Schock
const GESCHWAECHT_FAKTOR := 0.7 # geschwächte Gegner machen 30 % weniger Schaden
var schock_time := 0.0
var geschwaecht_time := 0.0
var fest_time := 0.0 # festgesetzt: keine Bewegung, Angriffe gehen weiter

var model: Node3D
var weapon_pivot: Node3D
var figur: SpielerAnimation = null # Animationen menschlicher Gegner (sonst Platzhalter-Tweens)
var waffe_ruhe := WEAPON_REST
var body_material: StandardMaterial3D
var collision: CollisionShape3D
var bar_root: Node3D
var bar_fill: QuadMesh
var anim_tween: Tween


func setup(id: String, home_position: Vector3) -> void:
	type_id = id
	data = Game.enemies.get(id, {})
	home = home_position


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("interactable")
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	base_scale = float(data.get("scale", 1.0))
	radius = float(data.get("radius", 0.5)) * base_scale
	max_health = float(data.get("health", 100.0))
	health = max_health
	speed = float(data.get("speed", 4.0))
	interact_radius = radius + 1.8

	collision = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = maxf(float(data.get("height", 1.8)) * base_scale, radius * 2.0)
	collision.shape = capsule
	collision.position.y = capsule.height / 2.0
	add_child(collision)

	_build_model()
	_build_health_bar()
	wander_target = home
	wander_timer = randf_range(1.0, 4.0)
	model.rotation.y = randf() * TAU


func is_alive() -> bool:
	return state != State.DEAD


# --- Häuten (Schnittstelle wie bei Rohstoffquellen) -----------------------

func is_interactable() -> bool:
	return state == State.DEAD and corpse_present and bool(data.get("skinnable", false))


func is_fishing() -> bool:
	return false


func get_prompt() -> String:
	return "%s häuten" % data.get("name", type_id)


func get_profession() -> String:
	return "skinning"


func get_required_level() -> int:
	return int(data.get("skin_level", 0))


func get_gather_hp() -> float:
	return float(data.get("skin_hp", 20.0))


func harvest(p) -> void:
	p.receive_items(p.gather_drops("skinning", data.get("skin_drops", [])))
	p.add_profession_xp("skinning", int(data.get("skin_xp", 15)))
	_remove_corpse(life_id)


func alert() -> void:
	if state == State.IDLE:
		_set_state(State.CHASE)


# --- Aufbau -------------------------------------------------------------

func _build_model() -> void:
	model = Node3D.new()
	model.scale = Vector3.ONE * base_scale
	add_child(model)
	var c: Array = data.get("color", [0.5, 0.5, 0.5])
	var base := Color(float(c[0]), float(c[1]), float(c[2]))
	body_material = MeshUtil.mat(base)
	body_material.emission_enabled = true
	body_material.emission = Color(1.0, 0.35, 0.05)
	body_material.emission_energy_multiplier = 0.0
	var dark := MeshUtil.mat(base.darkened(0.45))
	var eyes := MeshUtil.mat(Color(1.0, 0.85, 0.2))
	eyes.emission_enabled = true
	eyes.emission = Color(1.0, 0.7, 0.1)

	if data.get("shape", "humanoid") == "beast":
		MeshUtil.part(model, MeshUtil.box(Vector3(0.5, 0.48, 1.1)), body_material, Vector3(0, 0.62, 0))
		MeshUtil.part(model, MeshUtil.box(Vector3(0.36, 0.34, 0.42)), body_material, Vector3(0, 0.85, -0.68))
		MeshUtil.part(model, MeshUtil.box(Vector3(0.2, 0.16, 0.26)), dark, Vector3(0, 0.78, -0.98))
		for x: float in [-0.11, 0.11]:
			MeshUtil.part(model, MeshUtil.box(Vector3(0.08, 0.14, 0.06)), dark, Vector3(x, 1.08, -0.6))
			MeshUtil.part(model, MeshUtil.box(Vector3(0.06, 0.05, 0.02)), eyes, Vector3(x, 0.9, -0.9))
		for x: float in [-0.17, 0.17]:
			for z: float in [-0.38, 0.38]:
				MeshUtil.part(model, MeshUtil.box(Vector3(0.13, 0.42, 0.13)), dark, Vector3(x, 0.21, z))
		var tail := MeshUtil.part(model, MeshUtil.box(Vector3(0.1, 0.1, 0.5)), dark, Vector3(0, 0.78, 0.75))
		tail.rotation_degrees.x = 25.0
		return

	if data.has("mensch"):
		# Menschlicher Gegner: gemeinsames Grundmodell aus data/charakter.json (gegner_aussehen)
		var a := CharakterAussehen.standard()
		a.merge(CharakterAussehen.daten()["gegner_aussehen"].get(data["mensch"], {}), true)
		var m := Mensch.new()
		m.name = "Mensch"
		m.aussehen = a
		m.rotation.y = PI
		model.add_child(m)
		figur = SpielerAnimation.new(m)
		figur.waffe_setzen("axe") # Einhandwaffen (Axt, Keule): Mixamo-Axt-Satz, sonst Quaternius
		add_child(figur)
		waffe_ruhe = Vector3.ZERO
	else:
		var torso := CapsuleMesh.new()
		torso.radius = 0.3
		torso.height = 1.25
		MeshUtil.part(model, torso, body_material, Vector3(0, 0.85, 0))
		var head := SphereMesh.new()
		head.radius = 0.2
		head.height = 0.4
		MeshUtil.part(model, head, body_material, Vector3(0, 1.66, 0))
		for x: float in [-0.07, 0.07]:
			MeshUtil.part(model, MeshUtil.box(Vector3(0.05, 0.04, 0.02)), eyes, Vector3(x, 1.7, -0.19))

	weapon_pivot = Node3D.new()
	weapon_pivot.position = Vector3(0.38, 1.0, -0.1)
	weapon_pivot.rotation_degrees = waffe_ruhe
	model.add_child(weapon_pivot)
	var wood := MeshUtil.mat(Color(0.4, 0.27, 0.14))
	var metal := MeshUtil.mat(Color(0.6, 0.62, 0.65), 0.7, 0.4)
	if data.get("weapon", "axe") == "club":
		var club := CylinderMesh.new()
		club.top_radius = 0.16
		club.bottom_radius = 0.07
		club.height = 1.0
		var mi := MeshUtil.part(weapon_pivot, club, wood, Vector3(0, 0, -0.5))
		mi.rotation_degrees.x = -90.0
	else:
		MeshUtil.part(weapon_pivot, MeshUtil.box(Vector3(0.05, 0.05, 0.85)), wood, Vector3(0, 0, -0.38))
		MeshUtil.part(weapon_pivot, MeshUtil.box(Vector3(0.04, 0.28, 0.2)), metal, Vector3(0, 0.08, -0.72))
	if figur:
		figur.an_hand(weapon_pivot, false)


func _bar_height() -> float:
	return float(data.get("height", 1.8)) * base_scale + 0.45


func _build_health_bar() -> void:
	bar_root = Node3D.new()
	bar_root.position.y = _bar_height()
	add_child(bar_root)
	var bg_mesh := QuadMesh.new()
	bg_mesh.size = Vector2(1.0, 0.11)
	MeshUtil.part(bar_root, bg_mesh, _bar_material(Color(0, 0, 0, 0.65), 0))
	bar_fill = QuadMesh.new()
	bar_fill.size = Vector2(0.96, 0.07)
	MeshUtil.part(bar_root, bar_fill, _bar_material(Color(0.85, 0.18, 0.12), 1))
	var label := Label3D.new()
	label.text = "%s  Stufe %d" % [data.get("name", type_id), int(data.get("level", 1))]
	label.position.y = 0.2
	label.font_size = 36
	label.outline_size = 10
	label.pixel_size = 0.004
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	bar_root.add_child(label)
	bar_root.visible = false


func _bar_material(color: Color, priority: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.no_depth_test = true
	m.render_priority = priority
	return m


func _update_bar() -> void:
	var ratio := clampf(health / max_health, 0.0, 1.0)
	if not is_equal_approx(ratio, shown_ratio):
		shown_ratio = ratio
		bar_fill.size = Vector2(0.96 * ratio, 0.07)
		bar_fill.center_offset = Vector3(-0.48 * (1.0 - ratio), 0.0, 0.0)
	var near := _player_valid() and global_position.distance_to(player.global_position) < BAR_VISIBLE_DISTANCE
	bar_root.visible = near and (state != State.IDLE or health < max_health)


# --- Hauptschleife ------------------------------------------------------

func _physics_process(delta: float) -> void:
	dt = delta
	if state == State.DEAD:
		return
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	_update_bleed(delta)
	if state == State.DEAD:
		return
	# Sicherung: ist der Gegner durch das Gelände gefallen (z. B. außerhalb der Kollision), zurück nach Hause
	if global_position.y < home.y - 15.0:
		global_position = home + Vector3(0, 1.0, 0)
		velocity = Vector3.ZERO
	attack_cooldown -= delta
	state_timer -= delta

	var desired := Vector3.ZERO
	match state:
		State.IDLE:
			desired = _do_idle()
		State.CHASE:
			desired = _do_chase()
		State.WINDUP:
			_do_windup()
		State.STRIKE:
			desired = _do_strike()
		State.RECOVER, State.STAGGER:
			if state_timer <= 0.0 and stun_time <= 0.0:
				_set_state(State.CHASE)
		State.RETURN:
			desired = _do_return()

	if state != State.STRIKE:
		desired += _separation()
	move_velocity = move_velocity.lerp(desired, clampf(10.0 * delta, 0.0, 1.0))
	knockback_velocity = knockback_velocity.move_toward(Vector3.ZERO, 25.0 * delta)
	velocity.x = move_velocity.x + knockback_velocity.x
	velocity.z = move_velocity.z + knockback_velocity.z
	if is_on_floor():
		velocity.y = -0.1
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if figur:
		figur.bewegen(delta, Vector2(velocity.x, velocity.z).length(), is_on_floor(), state != State.IDLE and state != State.RETURN,
			false, false, false, "")
	_update_bar()


func _player_valid() -> bool:
	return player != null and is_instance_valid(player) and player.is_alive() and not player.debug_fly


func _flat_to_player() -> Vector3:
	var to: Vector3 = player.global_position - global_position
	to.y = 0.0
	return to


func _face(dir: Vector3, rate: float) -> void:
	if dir.length() < 0.01:
		return
	model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z), clampf(rate * dt, 0.0, 1.0))


func _forward() -> Vector3:
	var f := -model.global_transform.basis.z
	f.y = 0.0
	return f.normalized()


func _set_state(new_state: State, timer := 0.0) -> void:
	var was_attacking := state == State.WINDUP or state == State.STRIKE
	var continues := new_state == State.STRIKE or new_state == State.RECOVER
	state = new_state
	state_timer = timer
	if was_attacking and not continues and new_state != State.DEAD:
		_return_to_rest(0.15)


func _do_idle() -> Vector3:
	var aggro_range := float(data.get("aggro_range", 12.0))
	# Geschicklichkeit 450: Wildtiere bemerken den Spieler erst auf halbe Entfernung
	if _player_valid() and data.get("shape", "") == "beast" and player.has_mechanic("wildtiere_scheu"):
		aggro_range *= float(player.attr_mechanics["wildtiere_scheu"])
	if _player_valid() and not player.is_stealthed() and _flat_to_player().length() < aggro_range:
		_aggro()
		return Vector3.ZERO
	wander_timer -= dt
	if wander_timer <= 0.0:
		var angle := randf() * TAU
		wander_target = home + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(1.0, WANDER_RADIUS)
		wander_timer = randf_range(3.0, 7.0)
	var to := wander_target - global_position
	to.y = 0.0
	if to.length() < 0.6:
		return Vector3.ZERO
	_face(to, 4.0)
	return to.normalized() * speed * 0.3


func _aggro() -> void:
	if stun_time > 0.0:
		return
	_set_state(State.CHASE)
	# Andere Gegner in der Nähe werden mit alarmiert
	for node in get_tree().get_nodes_in_group("enemies"):
		var other = node
		if other != self and other.global_position.distance_to(global_position) < ALERT_RADIUS:
			other.alert()


func _do_chase() -> Vector3:
	# Getarnte Spieler verliert der Gegner aus den Augen, verspottete Gegner bleiben dran
	var lost: bool = not _player_valid() or (player.is_stealthed() and not is_taunted())
	if lost or (global_position.distance_to(home) > LEASH_DISTANCE and not is_taunted()):
		_set_state(State.RETURN)
		return Vector3.ZERO
	var to := _flat_to_player()
	var dist := to.length()
	_face(to, float(data.get("turn_rate", 6.0)))
	var reach: float = data.get("attack_range", 1.8)
	if dist <= reach and attack_cooldown <= 0.0:
		_start_windup()
		return Vector3.ZERO
	if dist <= reach * 0.75:
		# Zu nah und Angriff noch nicht bereit: seitlich umkreisen
		return to.normalized().cross(Vector3.UP) * _speed() * 0.35
	return to.normalized() * _speed()


func _start_windup() -> void:
	var t: float = data.get("windup", 0.5)
	_set_state(State.WINDUP, t)
	strike_done = false
	_kill_anim()
	# Rotes Leuchten = nicht blockbar (nur ausweichen hilft), orange = blockbar
	if data.get("unblockable", false):
		body_material.emission = Color(1.0, 0.05, 0.05)
	else:
		body_material.emission = Color(1.0, 0.35, 0.05)
	anim_tween = create_tween().set_parallel(true)
	anim_tween.tween_property(body_material, "emission_energy_multiplier", 3.0, t)
	if figur: # Ausholen und Schlag als eine Animation, Treffer am Ende des Ausholens
		figur.schlag("big_overhead" if data.get("unblockable", false) else "overhead", t + float(data.get("strike_time", 0.25)) * 0.5)
		return
	if weapon_pivot:
		anim_tween.tween_property(weapon_pivot, "rotation_degrees", Vector3(120, 0, 0), t).set_trans(Tween.TRANS_BACK)
	anim_tween.tween_property(model, "rotation_degrees:x", 15.0, t)


func _do_windup() -> void:
	if _player_valid():
		_face(_flat_to_player(), float(data.get("turn_rate", 6.0)) * 0.5)
	if state_timer <= 0.0:
		_start_strike()


func _start_strike() -> void:
	var t: float = data.get("strike_time", 0.25)
	_set_state(State.STRIKE, t)
	move_velocity = _forward() * float(data.get("lunge_speed", 0.0))
	_kill_anim()
	anim_tween = create_tween().set_parallel(true)
	anim_tween.tween_property(body_material, "emission_energy_multiplier", 0.0, t)
	if figur:
		return
	if weapon_pivot:
		anim_tween.tween_property(weapon_pivot, "rotation_degrees", Vector3(-50, 0, 0), t * 0.5)
	anim_tween.tween_property(model, "rotation_degrees:x", -12.0, t * 0.5)


func _do_strike() -> Vector3:
	var total: float = data.get("strike_time", 0.25)
	if not strike_done and state_timer <= total * 0.5:
		strike_done = true
		_resolve_strike()
	if state_timer <= 0.0:
		_set_state(State.RECOVER, float(data.get("recover", 0.6)))
		attack_cooldown = float(data.get("cooldown", 1.5))
		_return_to_rest(0.3)
		return Vector3.ZERO
	return _forward() * float(data.get("lunge_speed", 0.0)) * (state_timer / total)


func _resolve_strike() -> void:
	var reach: float = float(data.get("attack_range", 1.8)) + 0.6
	if data.get("slam", false):
		FX.shockwave(get_tree(), global_position + _forward() * reach * 0.5, reach, Color(0.6, 0.45, 0.3, 0.6))
	if not _player_valid():
		return
	var to := _flat_to_player()
	if to.length() > reach + radius:
		return
	var arc: float = data.get("attack_arc", 100.0)
	if to.length() > 0.3 and rad_to_deg(_forward().angle_to(to.normalized())) > arc * 0.5:
		return
	var schaden := float(data.get("damage", 10.0)) * (GESCHWAECHT_FAKTOR if geschwaecht_time > 0.0 else 1.0)
	player.take_damage(schaden, global_position, bool(data.get("unblockable", false)), self)


func _do_return() -> Vector3:
	var to := home - global_position
	to.y = 0.0
	health = minf(health + max_health * 0.25 * dt, max_health)
	if to.length() < 1.5:
		_set_state(State.IDLE)
		wander_timer = randf_range(1.0, 3.0)
		return Vector3.ZERO
	_face(to, 6.0)
	return to.normalized() * speed


func _separation() -> Vector3:
	var push := Vector3.ZERO
	for node in get_tree().get_nodes_in_group("enemies"):
		var other = node
		if other == self or not other.is_alive():
			continue
		var away: Vector3 = global_position - other.global_position
		away.y = 0.0
		var d := away.length()
		var min_d: float = radius + float(other.radius) + 0.3
		if d > 0.01 and d < min_d:
			push += away / d * (min_d - d) * 4.0
	return push


# --- Schaden & Tod ------------------------------------------------------

## Blutung: Schaden über Zeit, einmal pro Sekunde.
func _speed() -> float:
	if fest_time > 0.0:
		return 0.0
	return speed * (1.0 - slow_pct if slow_time > 0.0 else 1.0) * (1.0 - frost_stacks * FROST_SLOW)


## Mittelpunkt des Körpers (für Geschosstreffer).
func get_center() -> Vector3:
	return global_position + Vector3(0, (_bar_height() - 0.45) * 0.5, 0)


## Schwächungen durch Fähigkeiten: "slow" (langsamer) oder "expose" (nimmt mehr Schaden).
func apply_debuff(kind: String, pct: float, duration: float) -> void:
	if state == State.DEAD:
		return
	_ereignis("verlangsamt" if kind == "slow" else "verwundbar")
	var head := global_position + Vector3(0, _bar_height() + 0.4, 0)
	if kind == "slow":
		slow_pct = maxf(slow_pct if slow_time > 0.0 else 0.0, pct)
		slow_time = maxf(slow_time, duration)
		FX.popup(get_tree(), head, "Verlangsamt", Color(0.5, 0.75, 1.0), 40)
	elif kind == "expose":
		expose_pct = maxf(expose_pct if expose_time > 0.0 else 0.0, pct)
		expose_time = maxf(expose_time, duration)
		FX.popup(get_tree(), head, "Verwundbar", Color(1.0, 0.6, 0.2), 40)


func apply_bleed(dps: float, duration: float, source := "") -> void:
	bleed_source = source
	if bleed_time <= 0.0:
		FX.popup(get_tree(), global_position + Vector3(0, _bar_height() + 0.4, 0), "Blutung", Color(0.85, 0.1, 0.15), 44)
	bleed_dps = maxf(bleed_dps if bleed_time > 0.0 else 0.0, dps)
	bleed_time = maxf(bleed_time, duration)
	_ereignis("blutung")


func _update_bleed(delta: float) -> void:
	slow_time = maxf(slow_time - delta, 0.0)
	expose_time = maxf(expose_time - delta, 0.0)
	stun_time = maxf(stun_time - delta, 0.0)
	taunt_time = maxf(taunt_time - delta, 0.0)
	schock_time = maxf(schock_time - delta, 0.0)
	geschwaecht_time = maxf(geschwaecht_time - delta, 0.0)
	fest_time = maxf(fest_time - delta, 0.0)
	sunder_time -= delta
	if sunder_time <= 0.0:
		sunder_stacks = 0
	_update_poison(delta)
	_update_magic(delta)
	if state == State.DEAD:
		return
	if bleed_time <= 0.0:
		return
	bleed_time -= delta
	bleed_tick -= delta
	if bleed_tick > 0.0:
		return
	bleed_tick = 1.0
	health -= bleed_dps
	_track_damage(bleed_source, bleed_dps)
	FX.popup(get_tree(), global_position + Vector3(0, _bar_height(), 0), str(roundi(bleed_dps)), Color(0.85, 0.15, 0.2), 48)
	if health <= 0.0:
		_die()
		return
	_ereignis("blutung", "tick")


# --- Schwächungen durch Waffen -------------------------------------------

## Betäubung: der Gegner kann sich nicht bewegen und nicht angreifen.
func apply_stun(duration: float) -> void:
	if state == State.DEAD or duration <= 0.0:
		return
	if stun_time <= 0.0:
		FX.popup(get_tree(), global_position + Vector3(0, _bar_height() + 0.4, 0), "Betäubt", Color(1.0, 0.9, 0.3), 44)
	stun_time = maxf(stun_time, duration)
	stun_meter = 0.0
	_ereignis("betaeubt")
	move_velocity = Vector3.ZERO
	_set_state(State.STAGGER, stun_time)
	_kill_anim()
	body_material.emission_energy_multiplier = 0.0
	if weapon_pivot:
		weapon_pivot.rotation_degrees = waffe_ruhe
	if figur:
		figur.einmal("Hit_Knockback", stun_time)
		return
	anim_tween = create_tween()
	anim_tween.tween_property(model, "rotation_degrees:x", 18.0, 0.15)
	anim_tween.tween_interval(maxf(stun_time - 0.3, 0.0))
	anim_tween.tween_property(model, "rotation_degrees:x", 0.0, 0.15)


func is_stunned() -> bool:
	return stun_time > 0.0


## Erschütterung (Hammer): füllt die Betäubungsleiste, bei 100 % folgt eine Betäubung.
func add_stun_meter(amount: float, stun_duration: float) -> void:
	if is_stunned():
		return
	stun_meter += amount
	if stun_meter >= 1.0:
		apply_stun(stun_duration)


## Spott: der Gegner greift nur noch den Spieler an und lässt sich nicht abschütteln.
func apply_taunt(duration: float) -> void:
	if state == State.DEAD:
		return
	if taunt_time <= 0.0:
		FX.popup(get_tree(), global_position + Vector3(0, _bar_height() + 0.4, 0), "Verspottet", Color(1.0, 0.5, 0.3), 40)
	taunt_time = maxf(taunt_time, duration)
	_ereignis("verspottet")
	if state == State.IDLE or state == State.RETURN:
		_aggro()


func is_taunted() -> bool:
	return taunt_time > 0.0 and state != State.DEAD


func add_sunder(stacks: int) -> void:
	if state == State.DEAD:
		return
	sunder_stacks = mini(sunder_stacks + stacks, MAX_STACKS)
	sunder_time = SUNDER_TIME
	_ereignis("ruestung_reduziert")


## Gift: stapelt bis 10, jeder Stapel macht `dps` Schaden pro Sekunde, 6 s ab dem letzten Treffer.
func add_poison(stacks: int, dps: float, source := "") -> void:
	if poison_stacks == 0:
		FX.popup(get_tree(), global_position + Vector3(0, _bar_height() + 0.4, 0), "Vergiftet", Color(0.45, 0.9, 0.3), 40)
	poison_stacks = mini(poison_stacks + stacks, MAX_STACKS)
	poison_dps = maxf(poison_dps, dps)
	poison_time = POISON_TIME
	poison_source = source
	_ereignis("gift")


func _update_poison(delta: float) -> void:
	if poison_stacks <= 0:
		return
	poison_time -= delta
	if poison_time <= 0.0:
		poison_stacks = 0
		return
	poison_tick -= delta
	if poison_tick > 0.0:
		return
	poison_tick = 1.0
	var amount := poison_dps * poison_stacks
	health -= amount
	_track_damage(poison_source, amount)
	FX.popup(get_tree(), global_position + Vector3(0, _bar_height(), 0), str(roundi(amount)), Color(0.45, 0.9, 0.3), 46)
	if health <= 0.0:
		_die()
		return
	_ereignis("gift", "tick")


## Blutrausch (Axt): beendet die Blutung und gibt ihren restlichen Schaden zurück, der sofort trifft.
func consume_bleed() -> float:
	if bleed_time <= 0.0:
		return 0.0
	var rest := bleed_dps * ceilf(bleed_time)
	bleed_time = 0.0
	return rest


# --- Magie: Brennen und Frost --------------------------------------------

func _update_magic(delta: float) -> void:
	freeze_immune = maxf(freeze_immune - delta, 0.0)
	if frozen and stun_time <= 0.0:
		_thaw()
	if frost_stacks > 0 and not frozen:
		frost_time -= delta
		if frost_time <= 0.0:
			frost_stacks = 0
			_frost_tint()
	if burn_time <= 0.0 or state == State.DEAD:
		return
	burn_time -= delta
	burn_tick -= delta
	if burn_tick > 0.0:
		return
	burn_tick = 1.0
	health -= burn_dps
	_track_damage(burn_source, burn_dps)
	FX.popup(get_tree(), global_position + Vector3(0, _bar_height(), 0), str(roundi(burn_dps)), Color(1.0, 0.5, 0.15), 46)
	if health <= 0.0:
		_die()
		return
	_ereignis("brennend", "tick")


## Brennen: Schaden je Sekunde; ein neuer Brand ersetzt einen schwächeren.
func apply_burn(dps: float, duration: float, source := "") -> void:
	if state == State.DEAD:
		return
	if burn_time <= 0.0:
		FX.popup(get_tree(), global_position + Vector3(0, _bar_height() + 0.4, 0), "Brennt", Color(1.0, 0.5, 0.15), 40)
		burn_tick = 1.0
	burn_dps = maxf(burn_dps if burn_time > 0.0 else 0.0, dps)
	burn_time = maxf(burn_time, duration)
	burn_source = source
	_ereignis("brennend")


func is_burning() -> bool:
	return burn_time > 0.0 and state != State.DEAD


## Zündung: beendet den Brand und gibt seinen restlichen Schaden zurück.
func consume_burn() -> float:
	if burn_time <= 0.0:
		return 0.0
	var rest := burn_dps * ceilf(burn_time)
	burn_time = 0.0
	return rest


## Frost: jeder Stapel verlangsamt um 10 %; bei 5 Stapeln friert der Gegner ein. Gibt true zurück, wenn er einfriert.
func add_frost(stacks: int, duration := FROST_TIME) -> bool:
	if state == State.DEAD or frozen:
		return false
	frost_stacks = mini(frost_stacks + stacks, FROST_MAX)
	frost_time = duration
	_ereignis("frost")
	if frost_stacks >= FROST_MAX and freeze_immune <= 0.0:
		frozen = true
		apply_stun(FREEZE_TIME * duration / FROST_TIME)
		FX.popup(get_tree(), global_position + Vector3(0, _bar_height() + 0.7, 0), "Eingefroren", Color(0.6, 0.85, 1.0), 48)
		_frost_tint()
		return true
	if frost_stacks >= FROST_MAX:
		frost_stacks = FROST_MAX - 1 # noch immun: bleibt knapp unter dem Einfrieren
	_frost_tint()
	return false


func is_frozen() -> bool:
	return frozen and stun_time > 0.0


## Zerschmettern: löst das Eis sofort.
func break_ice() -> void:
	if not frozen:
		return
	stun_time = 0.0
	state_timer = 0.0
	_thaw()


func _thaw() -> void:
	frozen = false
	frost_stacks = 0
	freeze_immune = FREEZE_IMMUNE
	_frost_tint()


func _frost_tint() -> void:
	if body_material == null:
		return
	var base: Array = data.get("color", [0.5, 0.5, 0.5])
	var c := Color(float(base[0]), float(base[1]), float(base[2]))
	var t := 0.75 if frozen else frost_stacks * 0.08
	body_material.albedo_color = c.lerp(Color(0.6, 0.85, 1.0), t)


## Kopf für Kopftreffer: Mittelpunkt und Radius in Weltkoordinaten.
# --- Zustände der Kampf-Bausteine (gemeinsame Sprache aller Waffen) -----

const ZUSTAENDE := ["schock", "frost", "brennend", "geschwaecht", "blutung", "ruestung_reduziert", "verlangsamt",
	"betaeubt", "gift", "verwundbar", "verspottet", "festgesetzt"]


func _ereignis(zustand: String, art := "gesetzt") -> void:
	if state != State.DEAD:
		Game.zustand_ereignis.emit(self, zustand, art)


func hat_zustand(z: String) -> bool:
	if state == State.DEAD:
		return false
	match z:
		"schock": return schock_time > 0.0
		"frost": return frost_stacks > 0 or frozen
		"eingefroren": return is_frozen()
		"brennend": return burn_time > 0.0
		"geschwaecht": return geschwaecht_time > 0.0
		"blutung": return bleed_time > 0.0
		"ruestung_reduziert": return sunder_stacks > 0
		"verlangsamt": return slow_time > 0.0
		"betaeubt": return stun_time > 0.0
		"gift": return poison_stacks > 0
		"verwundbar": return expose_time > 0.0
		"verspottet": return taunt_time > 0.0
		"festgesetzt": return fest_time > 0.0
		"drei_zustaende": return zustaende().size() >= 3
	return false


## Aktive Zustände; "eingefroren" kommt zusätzlich zu "frost" dazu.
func zustaende() -> Array:
	var out: Array = []
	for z in ZUSTAENDE:
		if hat_zustand(z):
			out.append(z)
	if is_frozen():
		out.append("eingefroren")
	return out


## Legt einen Zustand nach seinem Namen (data/kampf_bausteine.json) auf.
## `dps` = Schaden je Sekunde für Blutung, Brennend und Gift (je Stapel).
func zustand_setzen(z: String, dauer := 0.0, stapel := 1, staerke := 0.0, dps := 0.0, quelle := "") -> void:
	if state == State.DEAD:
		return
	var head := global_position + Vector3(0, _bar_height() + 0.4, 0)
	match z:
		"schock":
			if schock_time <= 0.0:
				FX.popup(get_tree(), head, "Schock", Color(0.6, 0.8, 1.0), 40)
			schock_time = maxf(schock_time, dauer if dauer > 0.0 else 4.0)
			_ereignis("schock")
		"frost":
			add_frost(maxi(stapel, 1))
		"brennend":
			apply_burn(dps, dauer if dauer > 0.0 else 3.0, quelle)
		"geschwaecht":
			if geschwaecht_time <= 0.0:
				FX.popup(get_tree(), head, "Geschwächt", Color(0.7, 0.5, 0.9), 40)
			geschwaecht_time = maxf(geschwaecht_time, dauer if dauer > 0.0 else 5.0)
			_ereignis("geschwaecht")
		"blutung":
			apply_bleed(dps, dauer if dauer > 0.0 else 4.0, quelle)
		"ruestung_reduziert":
			add_sunder(maxi(stapel, 1))
		"verlangsamt":
			apply_debuff("slow", staerke if staerke > 0.0 else 0.3, dauer if dauer > 0.0 else 3.0)
		"betaeubt":
			apply_stun(dauer if dauer > 0.0 else 1.0)
		"gift":
			add_poison(maxi(stapel, 1), dps, quelle)
		"verwundbar":
			apply_debuff("expose", staerke if staerke > 0.0 else 0.1, dauer if dauer > 0.0 else 4.0)
		"verspottet":
			apply_taunt(dauer if dauer > 0.0 else 4.0)
		"festgesetzt":
			if fest_time <= 0.0:
				FX.popup(get_tree(), head, "Festgesetzt", Color(0.45, 0.75, 0.35), 40)
			fest_time = maxf(fest_time, dauer if dauer > 0.0 else 2.0)
			move_velocity = Vector3.ZERO
			_ereignis("festgesetzt")


## Entfernt einen Zustand. Für Blutung, Brennen und Gift kommt der restliche Schaden zurück (trifft dann sofort).
func zustand_entfernen(z: String) -> float:
	match z:
		"blutung": return consume_bleed()
		"brennend": return consume_burn()
		"gift":
			var rest := poison_dps * poison_stacks * ceilf(maxf(poison_time, 0.0))
			poison_stacks = 0
			return rest
		"schock": schock_time = 0.0
		"frost":
			if is_frozen():
				break_ice()
			frost_stacks = 0
			_frost_tint()
		"geschwaecht": geschwaecht_time = 0.0
		"ruestung_reduziert": sunder_stacks = 0
		"verlangsamt": slow_time = 0.0
		"verwundbar": expose_time = 0.0
		"festgesetzt": fest_time = 0.0
	return 0.0


func get_head() -> Array:
	if data.get("shape", "humanoid") == "beast":
		return [model.global_transform * Vector3(0, 0.85, -0.75), 0.3 * base_scale]
	return [global_position + Vector3(0, 1.66 * base_scale, 0), 0.24 * base_scale]


func take_damage(amount: float, from_pos: Vector3, knockback: float, stagger: float, crit := false, source := "") -> void:
	if state == State.DEAD:
		return
	if expose_time > 0.0:
		amount *= 1.0 + expose_pct
	if schock_time > 0.0 and amount > 0.0: # Schock: dieser Treffer macht mehr Schaden und verbraucht ihn
		amount *= 1.0 + SCHOCK_BONUS
		schock_time = 0.0
	amount *= 1.0 + sunder_stacks * SUNDER_PER_STACK
	health -= amount
	_track_damage(source, amount)
	var heavy := stagger >= 0.6
	var text := str(roundi(amount)) + ("!" if crit else "")
	var color := Color(1.0, 0.55, 0.15) if crit else (Color(1.0, 0.85, 0.25) if heavy else Color.WHITE)
	FX.popup(get_tree(), global_position + Vector3(0, _bar_height(), 0), text, color, 90 if crit else (80 if heavy else 60))
	if health <= 0.0:
		_die()
		return
	if state == State.IDLE or state == State.RETURN:
		_aggro()
	if stun_time > 0.0:
		return # betäubt: keine weitere Reaktion nötig

	var away := global_position - from_pos
	away.y = 0.0
	away = away.normalized()
	var poise: float = data.get("poise", 0.0)
	var attacking := state == State.WINDUP or state == State.STRIKE
	# Leichte Treffer unterbrechen keinen laufenden Angriff, schwere schon
	if stagger > poise and (not attacking or heavy):
		knockback_velocity = away * knockback
		move_velocity = Vector3.ZERO
		_set_state(State.STAGGER, stagger)
		_kill_anim()
		body_material.emission_energy_multiplier = 0.0
		if weapon_pivot:
			weapon_pivot.rotation_degrees = waffe_ruhe
		if figur:
			figur.satz_einmal("treffer", "Hit_Chest", stagger)
			return
		anim_tween = create_tween()
		anim_tween.tween_property(model, "rotation_degrees:x", -20.0, 0.08)
		anim_tween.tween_property(model, "rotation_degrees:x", 0.0, stagger)
	else:
		knockback_velocity = away * knockback * 0.2
		var punch := create_tween()
		punch.tween_property(model, "scale", Vector3.ONE * base_scale * 1.08, 0.05)
		punch.tween_property(model, "scale", Vector3.ONE * base_scale, 0.1)


func _track_damage(source: String, amount: float) -> void:
	if source != "":
		damage_by_source[source] = float(damage_by_source.get(source, 0.0)) + amount


## Erfahrung für den Kill: Wert aus enemies.json, sonst 10 je Gegnerstufe.
func get_xp() -> int:
	return int(data.get("xp", int(data.get("level", 1)) * 10))


func _die() -> void:
	health = 0.0
	_set_state(State.DEAD) # zuerst, damit Folgeeffekte (z. B. Inferno-Explosion) diesen Gegner nicht erneut treffen
	var killer = get_tree().get_first_node_in_group("player")
	if killer != null and not damage_by_source.is_empty():
		killer.on_enemy_killed(self, get_xp(), damage_by_source.duplicate())
	damage_by_source.clear()
	collision.set_deferred("disabled", true)
	bar_root.visible = false
	_kill_anim()
	body_material.emission_energy_multiplier = 0.0
	model.scale = Vector3.ONE * base_scale
	if figur:
		figur.satz_einmal("tod", "Death01", -1.0, true)
	else:
		anim_tween = create_tween()
		anim_tween.tween_property(model, "rotation_degrees:z", 90.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_drop_loot()

	# Häutbare Leichen bleiben eine Weile liegen, andere verschwinden bald
	life_id += 1
	corpse_present = true
	var respawn_time := float(data.get("respawn", 30.0))
	var corpse_time := minf(40.0, respawn_time - 2.0) if data.get("skinnable", false) else 2.5
	if einmalig:
		corpse_time = maxf(corpse_time, 2.5)
		get_tree().create_timer(corpse_time).timeout.connect(_remove_corpse.bind(life_id))
		get_tree().create_timer(corpse_time + 2.0).timeout.connect(queue_free)
		return
	get_tree().create_timer(corpse_time).timeout.connect(_remove_corpse.bind(life_id))
	get_tree().create_timer(respawn_time).timeout.connect(_respawn)


func _drop_loot() -> void:
	var drops := Game.roll_drops(data.get("loot", []))
	if drops.is_empty():
		return
	var bag = LootBagScript.new()
	bag.items = drops
	var spot := global_position + _forward() * (radius + 0.6)
	bag.position = Vector3(spot.x, global_position.y, spot.z)
	get_tree().current_scene.add_child.call_deferred(bag)


func _remove_corpse(for_life: int) -> void:
	if for_life != life_id or not corpse_present:
		return
	corpse_present = false
	_kill_anim()
	anim_tween = create_tween()
	anim_tween.tween_property(model, "position:y", -1.0 * base_scale, 1.5)
	anim_tween.tween_callback(func() -> void: model.visible = false)


func _respawn() -> void:
	corpse_present = false
	damage_by_source.clear()
	sunder_stacks = 0
	poison_stacks = 0
	stun_time = 0.0
	stun_meter = 0.0
	taunt_time = 0.0
	bleed_time = 0.0
	slow_time = 0.0
	expose_time = 0.0
	schock_time = 0.0
	geschwaecht_time = 0.0
	fest_time = 0.0
	burn_time = 0.0
	frost_stacks = 0
	frozen = false
	freeze_immune = 0.0
	_frost_tint()
	var angle := randf() * TAU
	global_position = home + Vector3(cos(angle) * 2.0, 0.5, sin(angle) * 2.0)
	health = max_health
	move_velocity = Vector3.ZERO
	knockback_velocity = Vector3.ZERO
	attack_cooldown = 0.0
	_kill_anim()
	if figur:
		figur.zuruecksetzen()
	model.visible = true
	model.position = Vector3.ZERO
	model.rotation = Vector3(0, randf() * TAU, 0)
	if weapon_pivot:
		weapon_pivot.rotation_degrees = waffe_ruhe
	collision.set_deferred("disabled", false)
	_set_state(State.IDLE)


func _kill_anim() -> void:
	if anim_tween and anim_tween.is_valid():
		anim_tween.kill()


func _return_to_rest(t: float) -> void:
	_kill_anim()
	anim_tween = create_tween().set_parallel(true)
	anim_tween.tween_property(body_material, "emission_energy_multiplier", 0.0, t)
	if weapon_pivot:
		anim_tween.tween_property(weapon_pivot, "rotation_degrees", waffe_ruhe, t)
	anim_tween.tween_property(model, "rotation_degrees:x", 0.0, t)
