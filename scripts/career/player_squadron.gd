class_name PlayerSquadron
extends Squadron
## Die Staffel des Spielers. Eine Maschine (me) fliegt er selbst, die anderen folgen seinen Befehlen.

var me: Craft
var _refill := 0.0                      # Sekunden, bis die nächste Ersatzmaschine startet
var with_me := true                     # Geleit für den Spieler statt Angriff auf sein Ziel


func _init(b: Battle, ship: Ship, wingmen: int) -> void:
	super(b, ship, "jaeger", wingmen + 1, null)
	call_sign = "Staffel Rot"
	for c in crafts:
		c.hp *= float(CareerDB.FIGHTER.wing_hp)
	me = crafts[crafts.size() - 1]           # hinten, damit die Flugabwehr erst die Nachbarn sieht
	me.delay = 0.0
	me.pos = ship.position + ship.forward() * (ship.length * 0.5 + 120.0) + Vector3(0, 40, 0)
	me.vel = ship.forward() * 160.0
	me.cd = 1e9


## Verluste ersetzt das Mutterschiff nach und nach, solange der Spieler selbst fliegt.
func step(dt: float) -> void:
	super(dt)
	if me == null or not home.alive() or crafts.size() > int(CareerDB.FIGHTER.wing):
		_refill = float(CareerDB.FIGHTER.refill)
		return
	_refill -= dt
	if _refill <= 0.0:
		_refill = float(CareerDB.FIGHTER.refill)
		var c := Craft.new()
		c.hp = float(spec.hp) * float(CareerDB.FIGHTER.wing_hp)
		c.delay = 0.1
		c.pos = home.position
		crafts.insert(0, c)


## Der Hangar kann die Maschine des Spielers nicht zurückrufen.
func recall() -> bool:
	return false


func _decide() -> void:
	var b := battle as CareerBattle
	mode = "angriff"
	target = b.focus if b.focus and b.focus.alive() else battle.nearest_enemy_at(center, side)
	super()
	if with_me and foe and me and foe.center.distance_to(me.pos) > 1100.0:
		foe = null


func _fly(c: Craft, i: int, dt: float) -> void:
	if c == me:
		return
	if not with_me or foe or me == null or c.breaking > 0.0:
		super(c, i, dt)
		return
	c.cd -= dt
	# Keilformation hinter dem Spieler. Wer ein Ziel vor der Nase hat, schießt mit.
	var side_x := (1.0 if i % 2 == 0 else -1.0) * (32.0 + 26.0 * (i / 2))
	var fwd := me.vel.normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var spot := me.pos + right * side_x - fwd * (22.0 + 20.0 * (i / 2)) + Vector3(0, -5, 0)
	var gap := spot - c.pos
	var want := (gap + fwd * 220.0).normalized()
	var dir := c.vel.normalized().slerp(want, minf(1.0, dt * 2.6)).normalized()
	c.vel = dir * move_toward(c.vel.length(), clampf(me.vel.length() + gap.dot(fwd) * 0.8, 90.0, 560.0), dt * 300.0)
	c.pos += c.vel * dt
	if target and c.cd <= 0.0:
		var to := target.global_transform * target.sub_pos(_aim(i)) - c.pos
		if to.length() < float(spec.range) and to.normalized().dot(dir) > 0.93:
			c.cd = float(spec.reload) * randf_range(0.9, 1.3)
			battle.projectiles.launch(home, c.pos, target, _aim(i), spec.weapon)


## Die Hälfte der Staffel schießt auf das Teil, das der Spieler markiert hat.
func _aim(i: int) -> String:
	var b := battle as CareerBattle
	if target == b.focus and b.focus_part != "" and i % 2 == 0 and target.part_up(b.focus_part):
		return b.focus_part
	return super(i)
