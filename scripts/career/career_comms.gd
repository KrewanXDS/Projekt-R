class_name CareerComms
extends Comms
## Gespräche als Kapitän: Die eigene Crew wie gewohnt, dazu ein Kanal zum Mutterschiff statt Befehle an alle.

const HELP_GAP := 75.0

var _help_at := -99.0


func _say(t: String) -> void:
	super((battle as CareerBattle).title(t))


func _all() -> void:
	var b := battle as CareerBattle
	if b.role == "admiral":
		super()
		return
	who = b.mother_speaker()
	face = b.data.admiral
	color = b.data.color
	if not b.mother.alive():
		_say("Der Kanal ist tot.")
		_add("Verstanden.", close)
		return
	_say(b.task.text if not b.task.is_empty() else "Hier das Mutterschiff. Sprechen Sie.")
	var t := b.flagship.target
	if t and t.alive():
		_add("Erbitte Feuerunterstützung gegen die %s." % t.ship_name, _support.bind(t))
	_add("Erbitte Reparatur oder Geleitschutz.", _escort)
	if not b.task.is_empty() and b.task.type != "schutz":
		_add("Ich übernehme das Ziel, Kurs liegt an.", func() -> void:
			close()
			b.set_target(b.task.ship, false)
			b.flagship.give_part_order(b.task.kind)
			b.flagship.helm = "auto"
			b.crew("steuer", "Aye, wir gehen ran."))
	_add("Gehen in Formation mit dem Mutterschiff.", func() -> void:
		close()
		b.flagship.helm_pos = b.mother.position + b.mother.global_basis.orthonormalized() * Vector3(500, 0, 200)
		b.flagship.helm = "position"
		b.crew("steuer", "Aye, Kurs zum Mutterschiff."))
	_add("Das ist alles.", close)


## Die Sensorik plant hier nur für das eigene Schiff.
func _plan() -> void:
	var b := battle as CareerBattle
	if b.role == "admiral":
		super()
		return
	var t := b.best_target()
	if t == null:
		_say("Keine Feinde mehr auf dem Schirm.")
		return
	_say("Die %s (%s) steht am günstigsten. Am Heck ist ihre Panzerung am schwächsten." % [t.ship_name, t.spec.label])
	options.clear()
	_add("Setzen Sie uns an ihr Heck!", _go_for.bind(t, "heck"))
	_add("Breitseite, Feuer frei!", _go_for.bind(t, "auto"))
	_add("Noch nicht.", close)


func _go_for(t: Ship, mode: String) -> void:
	battle.set_target(t, false)
	_set_helm(mode, "Aye, neues Ziel: die %s." % t.ship_name)


func _ready_again() -> bool:
	if battle.time - _help_at < HELP_GAP:
		_say("Wir haben gerade alles im Einsatz. Fragen Sie in %d Sekunden noch einmal." % int(HELP_GAP - (battle.time - _help_at)))
		options.clear()
		_add("Verstanden.", close)
		return false
	_help_at = battle.time
	return true


func _friends() -> Array[Ship]:
	var b := battle as CareerBattle
	var out: Array[Ship] = []
	for s in b.ships:
		if s.side == 0 and s.state == Ship.St.ACTIVE and s != b.flagship and s != b.lame and s not in b.freighters:
			out.append(s)
	out.sort_custom(func(x: Ship, y: Ship) -> bool: return x.distance_to(b.flagship) < y.distance_to(b.flagship))
	return out


func _support(t: Ship) -> void:
	if not _ready_again():
		return
	close()
	for s in _friends().slice(0, 3):
		s.give_order("angriff", t)
	(battle as CareerBattle).hail("Bewilligt. Unsere Geschütze drehen auf die %s." % t.ship_name)


func _escort() -> void:
	if not _ready_again():
		return
	close()
	var b := battle as CareerBattle
	var list := _friends()
	list.erase(b.mother)
	if list.is_empty():
		b.hail("Wir haben niemanden mehr, den wir schicken können. Halten Sie durch.")
		return
	var pick := list[0]
	for s in list:
		if s.spec.role == "hilfe":
			pick = s
	pick.give_order("bewegen", null, b.flagship.position - b.flagship.forward() * 300.0)
	b.after(20.0, func() -> void:
		if pick.state == Ship.St.ACTIVE:
			pick.give_order("angriff", b.pick_target(pick)))
	b.hail("Die %s ist auf dem Weg zu Ihnen." % pick.ship_name)
