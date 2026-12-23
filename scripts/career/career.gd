class_name Career
extends RefCounted
## Spielstand der Kampagne: Rang, Fortschritt, Fertigkeiten. Daraus entsteht die Aufstellung der nächsten Mission.

const VERSION := 1
static var path := "user://kampagne.sav"

var name := ""
var faction := "republik"
var mission := 0                     # Index in CareerDB.MISSIONS, am Ende gleich deren Anzahl
var points := 0
var skills := {"waffen": 0, "technik": 0, "fuehrung": 0}
var merits := 0
var kills := 0
var parts := 0
var losses := 0
var medals: Array = []               # je Mission 0 bis 3


static func start(who: String, side: String) -> Career:
	var c := Career.new()
	c.name = who.strip_edges().left(24)
	c.faction = side
	return c


func done() -> bool:
	return mission >= CareerDB.MISSIONS.size()


func current() -> Dictionary:
	return CareerDB.MISSIONS[mini(mission, CareerDB.MISSIONS.size() - 1)]


func rank() -> int:
	return current().rank


func rank_label() -> String:
	return CareerDB.RANKS[rank()].label


func role(m: Dictionary) -> String:
	return m.get("role", CareerDB.RANKS[m.rank].role)


## Missionstext, je Fraktion anders erzählt.
func text(m: Dictionary) -> String:
	return fill(CareerDB.SIDES[faction].texte.get(m.id, m.text), m)


func fill(text: String, m: Dictionary) -> String:
	var side: Dictionary = CareerDB.SIDES[faction]
	var foe := str(ShipDB.FACTIONS[enemy_of(m)].label)
	var out := text.replace("der {feind}", "der " + foe).replace("{feind}", "die " + foe).replace("{mutter}", mother_name(m)) \
		.replace("{schiff}", side.schiffe[m.rank]).replace("{admiral}", side.admiral)
	return out.left(1).to_upper() + out.substr(1)


## Kommodore und Admiral führen ihr eigenes Mutterschiff.
func mother_name(m: Dictionary) -> String:
	var side: Dictionary = CareerDB.SIDES[faction]
	return side.schiffe[m.rank] if CareerDB.RANKS[m.rank].role == "admiral" else side.mutter


func enemy_of(m: Dictionary) -> String:
	return CareerDB.SIDES[faction].feind if m.enemy == "feind" else m.enemy


func can_train(id: String) -> bool:
	return points > 0 and int(skills[id]) < CareerDB.SKILL_MAX


func train(id: String) -> void:
	if can_train(id):
		points -= 1
		skills[id] += 1
		save()


## Verbucht das Ergebnis. Gibt zurück, was sich geändert hat: {won, medal, promoted, done}.
func finish(result: Dictionary) -> Dictionary:
	var before := rank()
	kills += int(result.kills)
	parts += int(result.parts)
	merits += int(result.merits)
	var out := {"won": result.won, "medal": 0, "promoted": false, "done": false}
	if result.won and not done():
		out.medal = medal_for(result.merits)
		medals.append(out.medal)
		points += 1 + int(out.medal == 3)
		mission += 1
		out.done = done()
		out.promoted = not done() and rank() > before
	elif not result.won:
		losses += 1
	save()
	return out


static func medal_for(m: int) -> int:
	var best := 1                    # ein Sieg ist immer Bronze wert
	for i in CareerDB.MEDAL_FROM.size():
		if m >= CareerDB.MEDAL_FROM[i]:
			best = maxi(best, i)
	return best


## Aufstellung für die Schlacht, siehe Battle.campaign. "career" enthält alles, was CareerBattle zusätzlich braucht.
func setup(m: Dictionary = current()) -> Dictionary:
	var foe := enemy_of(m)
	var r := role(m)
	var side: Dictionary = CareerDB.SIDES[faction]
	var own := CareerDB.fleet(m.own, faction, "Geleit", 0)
	own[0].name = mother_name(m)
	var names: Array = ShipDB.NAMES[faction].filter(func(n: String) -> bool: return n not in side.schiffe)
	for i in range(1, own.size()):
		own[i].name = names[(i - 1) % names.size()] if i <= names.size() else own[i].name
	var mine := 0
	if r in ["kanonier", "kapitaen"] and CareerDB.RANKS[m.rank].ship != m.own[0]:
		var cls := ShipDB.class_of(faction, CareerDB.RANKS[m.rank].ship)
		for i in range(1, own.size()):
			if own[i]["class"] == cls and mine == 0:
				mine = i
		own[mine].name = side.schiffe[m.rank]
	var dmg := 1.0 + 0.06 * int(skills.fuehrung)
	var mods := {"dmg": dmg, "speed": 1.0, "hull": dmg, "shield": 1.0}
	# Das eigene Schiff trägt die Mission, deshalb hält es mehr aus als seine Nachbarn.
	var tough := (1.0 + 0.08 * int(skills.technik)) * (1.0 if r == "admiral" else 1.7)
	own[mine]["mods"] = {"dmg": (1.0 + 0.08 * int(skills.waffen)) * (1.35 if r == "kapitaen" else 1.0), "speed": 1.12 if r == "kapitaen" else 1.0, "hull": tough, "shield": tough}
	if r != "admiral" and mine != 0:
		own[0]["mods"] = {"dmg": 0.8, "speed": 1.0, "hull": dmg * 1.5, "shield": 1.4}
	var told := 0
	var crew: Array = CaptainDB.of(faction)
	for i in range(1, own.size()):
		if i == mine:
			continue
		if told < mini(crew.size(), 5 if r == "admiral" else 2):
			own[i].captain = crew[told]
			own[i].trust = 0.6 + 0.06 * int(skills.fuehrung)
			told += 1
	var hard: int = Settings.value("spiel/gegner")
	var edge: float = [0.75, 0.95, 1.15][hard] * float(m.get("edge", 1.0))
	if faction == "konfoederation":
		edge *= 0.9                      # dünne Hüllen verzeihen weniger, gerade am einzelnen Geschütz
	var foes := CareerDB.fleet(m.foes, foe, "Klinge" if foe != "piraten" else "Plünderer", 1000)
	var foe_names: Array = ShipDB.NAMES.get(foe, ShipDB.NAMES.konfoederation)
	for i in foes.size():
		if foe != "piraten" or i == 0:
			foes[i].name = foe_names[i % foe_names.size()]
	return {"title": m.title, "planet": m.planet, "seed": 3.7 + 11.3 * mission, "terrain": m.terrain,
		"player": {"faction": faction, "mods": mods, "ships": own},
		"enemy": {"faction": foe, "mods": {"dmg": edge, "speed": 1.0, "hull": edge, "shield": edge}, "ships": foes},
		"career": {"mission": m, "role": r, "gun": CareerDB.RANKS[m.rank].gun, "mine": mine, "skills": skills.duplicate(), "name": name,
			"rank": CareerDB.RANKS[m.rank].label, "text": text(m), "admiral": side.admiral, "color": side.color}}


# --- Speichern -------------------------------------------------------------------

func save() -> bool:
	var f := FileAccess.open(path + ".neu", FileAccess.WRITE)
	if f == null:
		return false
	f.store_var({"version": VERSION, "name": name, "faction": faction, "mission": mission, "points": points, "skills": skills,
		"merits": merits, "kills": kills, "parts": parts, "losses": losses, "medals": medals})
	f.close()
	return DirAccess.rename_absolute(path + ".neu", path) == OK


## null, wenn es keinen lesbaren Spielstand gibt.
static func load_saved() -> Career:
	var f := FileAccess.open(path, FileAccess.READ)
	var d: Variant = f.get_var() if f and f.get_length() > 8 else null
	if not d is Dictionary or int(d.get("version", 0)) != VERSION or not ShipDB.FACTIONS.has(d.get("faction", "")):
		return null
	var c := Career.new()
	for key: String in ["name", "faction", "mission", "points", "skills", "merits", "kills", "parts", "losses", "medals"]:
		c.set(key, d[key])
	return c
