class_name CommanderDB
## Kommandanten: Stufen, Erfahrung und Fertigkeiten. Gemeinsame Grundlage für Schlacht und Galaxiekarte.
##
## Ein Kommandant ist ein Wörterbuch:
## {id, persona, name, level, xp, points, skills, trust, ship}
## persona: Schlüssel in CaptainDB, ship: ID seines Flaggschiffs (-1 ohne Schiff).
## xp zählt alles, was er je gesammelt hat, points sind noch nicht vergebene Fertigkeitspunkte.

const ACTIVE := 2               # so viele Kommandanten kämpfen neben dem Mutterschiff
const MAX_LEVEL := 10
## Jede Fertigkeit wirkt auf alle Schiffe seines Verbands. step: Wirkung je Punkt.
const SKILLS := {
	"angriff": {"label": "Angriff", "info": "Schaden aller Schiffe seines Verbands", "max": 3, "step": 0.06},
	"abwehr": {"label": "Abwehr", "info": "Rumpf und Schilde aller Schiffe seines Verbands", "max": 3, "step": 0.06},
	"manoever": {"label": "Manöver", "info": "Tempo aller Schiffe seines Verbands", "max": 3, "step": 0.08},
}
const XP_BATTLE := 30           # für jede überlebte Schlacht
const XP_WIN := 40              # zusätzlich für einen Sieg
const XP_KILL := {"schlachtschiff": 60, "traeger": 45, "kreuzer": 35, "torpedo": 25, "hilfe": 20, "fregatte": 15, "anlage": 25}


static func create(persona: String, name := "") -> Dictionary:
	var c: Dictionary = CaptainDB.CAPTAINS[persona]
	var n: String = name if name != "" else c.name
	return {"id": n, "persona": persona, "name": n, "level": 1, "xp": 0, "points": 0, "skills": {}, "trust": float(c.loyal), "ship": -1}


## Neuer Kommandant der Fraktion: erst die bekannten Personen, danach neue Namen. used: vergebene Namen.
static func recruit(faction: String, used: Array, rng: RandomNumberGenerator) -> Dictionary:
	var list := CaptainDB.of(faction)
	for persona: String in list:
		if CaptainDB.CAPTAINS[persona].name not in used:
			return create(persona)
	var name := GalaxyDB.captain_name(faction, rng)
	while name in used:
		name = GalaxyDB.captain_name(faction, rng)
	return create(list[rng.randi() % list.size()], name)


## Erfahrung, die insgesamt für diese Stufe nötig ist.
static func xp_for(level: int) -> int:
	return 50 * level * (level - 1)


## Fortschritt zur nächsten Stufe von 0 bis 1.
static func progress(c: Dictionary) -> float:
	if int(c.level) >= MAX_LEVEL:
		return 1.0
	var from := xp_for(c.level)
	return clampf(float(int(c.xp) - from) / float(xp_for(int(c.level) + 1) - from), 0.0, 1.0)


## Verbucht Erfahrung. Gibt zurück, wie viele Stufen er aufgestiegen ist.
static func gain(c: Dictionary, xp: int) -> int:
	c.xp += xp
	var up := 0
	while int(c.level) < MAX_LEVEL and int(c.xp) >= xp_for(int(c.level) + 1):
		c.level += 1
		c.points += 1
		up += 1
	return up


static func can_learn(c: Dictionary, skill: String) -> bool:
	return int(c.points) > 0 and int(c.skills.get(skill, 0)) < int(SKILLS[skill].max)


static func learn(c: Dictionary, skill: String) -> bool:
	if not can_learn(c, skill):
		return false
	c.skills[skill] = int(c.skills.get(skill, 0)) + 1
	c.points -= 1
	return true


## Faktoren für jedes Schiff seines Verbands.
static func mods(c: Dictionary) -> Dictionary:
	var f := func(skill: String) -> float: return 1.0 + float(SKILLS[skill].step) * int(c.skills.get(skill, 0))
	var tough: float = f.call("abwehr")
	return {"dmg": f.call("angriff"), "hull": tough, "shield": tough, "speed": f.call("manoever")}


## Erfahrung für den Abschuss eines Schiffs. Die Konföderation bringt doppelt so viele, dafür schwächere Schiffe.
static func kill_xp(cls: String) -> int:
	return roundi(XP_KILL[ShipDB.CLASSES[cls].role] * (1.0 if ShipDB.CLASSES[cls].faction == "republik" else 0.6))


## Verteilt Schiffe ohne Verband (wing -1) nach Gewicht gleichmäßig. ships: [{class, wing}], wing 0 ist das Mutterschiff.
## Der Verband des Mutterschiffs bekommt etwas mehr Begleiter, weil sein Flaggschiff nur halb zählt.
static func distribute(ships: Array, commanders: int, mother := true) -> void:
	var first := 0 if mother or commanders == 0 else 1
	var load: Array[float] = []
	load.resize(commanders + 1)
	load.fill(0.0)
	var open := []
	for i in ships.size():
		if ships[i].wing >= 0:
			load[ships[i].wing] += XP_KILL[ShipDB.CLASSES[ships[i]["class"]].role] * (0.5 if i == 0 else 1.0)
		else:
			open.append(ships[i])
	open.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return XP_KILL[ShipDB.CLASSES[a["class"]].role] > XP_KILL[ShipDB.CLASSES[b["class"]].role])
	for s: Dictionary in open:
		var best := first
		for w in range(first, commanders + 1):
			if load[w] < load[best]:
				best = w
		s.wing = best
		load[best] += XP_KILL[ShipDB.CLASSES[s["class"]].role]
