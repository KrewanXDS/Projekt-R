class_name CareerFighters
extends Fighters
## Wie Fighters, nur ohne die Maschine, in der der Spieler gerade sitzt.

var hidden: Squadron.Craft


func render() -> void:
	if hidden:
		hidden.delay = 1.0
	super()
	if hidden:
		hidden.delay = 0.0
