class_name CareerMain
extends Main
## Ablauf einer Kampagnenmission. Kanonier und Pilot spielen in Ego-Perspektive, Kapitän und Admiral
## von der Brücke aus wie in der freien Schlacht.

const MAX_SPEED_ROLE := ["kapitaen", "admiral"]

var ion := 0.0                          # Lichtblitz der Ionenfront


func role() -> String:
	return campaign.career.role


## Kanonier und Pilot: Die Maus steuert, es gibt keine Vogelperspektive.
func hands_on() -> bool:
	return role() in ["kanonier", "pilot"]


func make_battle() -> Battle:
	return CareerBattle.new()


func make_hud() -> Hud:
	return CareerHud.new()


func _new_battle() -> void:
	super()
	var b := battle as CareerBattle
	b.ship_added.connect(func(s: Ship) -> void:
		if bridge and not hands_on():
			bridge.add_holo(s))
	b.ion_front.connect(func() -> void: ion = 1.0)


## Nur der Admiral stellt selbst auf, alle anderen fliegen mit.
func start_deploy() -> void:
	if role() == "admiral":
		super()
		return
	if mode != Mode.MENU:
		_new_battle()
	start_battle()


func _build_bridge(seated: bool) -> void:
	if not hands_on():
		super(seated)
		return
	bridge = GunView.new() if role() == "kanonier" else FighterView.new()
	battle.flagship.add_child(bridge)
	bridge.setup(battle)


func set_bird(on: bool) -> void:
	if hands_on() and on and battle.flagship.alive():
		return
	super(on)


func toggle_seat() -> void:
	if not hands_on():
		super()


func walking() -> bool:
	return not hands_on() and super()


func _mouse() -> void:
	if not hands_on():
		super()
		return
	order_from = Vector2.INF
	looking = mode == Mode.BATTLE and not menu_open and not show_help and not bird_view
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if looking else Input.MOUSE_MODE_VISIBLE
	if not looking:
		_release()


func _release() -> void:
	if bridge is GunView:
		(bridge as GunView).trigger = false
		(bridge as GunView).zoomed = false
	elif bridge is FighterView:
		(bridge as FighterView).trigger = false


func _process(delta: float) -> void:
	super(delta)
	ion = maxf(0.0, ion - delta * 1.4)


func _notification(what: int) -> void:
	# Wer das Fenster wechselt, soll nicht blind weiterkämpfen.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and battle and hands_on() and mode == Mode.BATTLE and not menu_open:
		toggle_menu()


# --- Eingaben ---------------------------------------------------------------------

func _mouse_button(e: InputEventMouseButton) -> void:
	if not hands_on() or not looking:
		super(e)
		return
	var gun := bridge as GunView
	var jet := bridge as FighterView
	if e.button_index == MOUSE_BUTTON_LEFT:
		if gun:
			gun.trigger = e.pressed
		else:
			jet.trigger = e.pressed
	elif e.button_index == MOUSE_BUTTON_RIGHT:
		if gun:
			gun.zoomed = e.pressed
		elif e.pressed:
			jet.rocket()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and hands_on() and looking and paused:
		return
	super(e)


func _digit(n: int, shift: bool) -> void:
	if not hands_on():
		super(n, shift)


func _key_battle(a: String) -> void:
	if not hands_on():
		super(a)
		return
	var gun := bridge as GunView
	var jet := bridge as FighterView
	match a:
		"pause": paused = not paused
		"faehigkeit_1":
			if gun: gun.special()
			else: jet.toggle_wing()
		"faehigkeit_2":
			if gun: gun.next_turret()
			else: jet.pick_focus()


# --- Ergebnis ----------------------------------------------------------------------

func _result() -> Dictionary:
	var b := battle as CareerBattle
	return {"won": victory, "merits": b.merits, "kills": b.own_kills, "parts": b.own_parts}
