class_name PartIcons
## Große Symbole für die angreifbaren Teile eines Schiffs, gleich in jeder Ansicht.

const R := 17.0
const BACK := Color(0.02, 0.05, 0.09, 0.82)

## Flächen je Teil, Maße von -1 bis 1.
const SHAPES := {
	"kanone": [[Vector2(-0.62, 0.55), Vector2(-0.45, 0.0), Vector2(0.45, 0.0), Vector2(0.62, 0.55)],
		[Vector2(-0.34, 0.0), Vector2(-0.34, -0.65), Vector2(-0.12, -0.65), Vector2(-0.12, 0.0)],
		[Vector2(0.12, 0.0), Vector2(0.12, -0.65), Vector2(0.34, -0.65), Vector2(0.34, 0.0)]],
	"schild": [[Vector2(0, -0.68), Vector2(0.56, -0.44), Vector2(0.5, 0.18), Vector2(0, 0.68), Vector2(-0.5, 0.18), Vector2(-0.56, -0.44)]],
	"triebwerk": [[Vector2(-0.28, -0.62), Vector2(0.28, -0.62), Vector2(0.52, 0.0), Vector2(-0.52, 0.0)],
		[Vector2(-0.36, 0.14), Vector2(0.36, 0.14), Vector2(0, 0.72)]],
	"bruecke": [[Vector2(-0.62, -0.1), Vector2(-0.42, -0.5), Vector2(0.42, -0.5), Vector2(0.62, -0.1)],
		[Vector2(-0.24, 0.04), Vector2(0.24, 0.04), Vector2(0.4, 0.6), Vector2(-0.4, 0.6)]],
	"torpedo": [[Vector2(0, -0.72), Vector2(0.22, -0.34), Vector2(0.22, 0.4), Vector2(-0.22, 0.4), Vector2(-0.22, -0.34)],
		[Vector2(-0.46, 0.66), Vector2(-0.22, 0.2), Vector2(0.22, 0.2), Vector2(0.46, 0.66)]],
	"hangar": [[Vector2(0, -0.66), Vector2(0.64, 0.52), Vector2(0, 0.22)], [Vector2(0, -0.66), Vector2(0, 0.22), Vector2(-0.64, 0.52)]],
}


static func icon(ci: CanvasItem, p: Vector2, r: float, kind: String, c: Color) -> void:
	for shape: Array in SHAPES[kind]:
		ci.draw_colored_polygon(PackedVector2Array(shape.map(func(v: Vector2) -> Vector2: return p + v * r)), c)


## Scheibe mit Symbol, der Ring zeigt den Zustand. spot ist die Stelle am Schiff.
static func badge(ci: CanvasItem, p: Vector2, spot: Vector2, kind: String, health: float, c: Color, bright: bool) -> void:
	var r := R * (1.2 if bright else 1.0)
	if p.distance_to(spot) > r + 3.0:
		ci.draw_line(spot, p + (spot - p).normalized() * r, Color(c, 0.75), 1.5, true)
		ci.draw_circle(spot, 3.0, c)
	ci.draw_circle(p, r, BACK)
	ci.draw_arc(p, r, 0.0, TAU, 40, Color(c, 0.28), 3.0, true)
	ci.draw_arc(p, r, -PI * 0.5, -PI * 0.5 + TAU * health, 40, c, 4.5 if bright else 3.2, true)
	icon(ci, p, r * 0.72, kind, Color(c, 1.0) if bright else Color(1, 1, 1, 0.92))


## Zerstörtes Teil: kleines Kreuz, kein Ziel mehr.
static func broken(ci: CanvasItem, p: Vector2) -> void:
	var c := Color(1.0, 0.36, 0.28, 0.55)
	ci.draw_line(p - Vector2(6, 6), p + Vector2(6, 6), c, 2.0, true)
	ci.draw_line(p - Vector2(6, -6), p + Vector2(6, -6), c, 2.0, true)


## Schiebt Symbole auseinander, die sich im Bild überdecken würden.
static func spread(spots: Array) -> Array:
	var out := spots.duplicate()
	var gap := R * 2.0 + 8.0
	for n in 12:
		for i in out.size():
			for j in range(i + 1, out.size()):
				var d: Vector2 = out[j] - out[i]
				if d.length() < gap:
					var way := d.normalized() if d.length() > 0.5 else Vector2.RIGHT.rotated(i + 0.5)
					var push := way * (gap - d.length()) * 0.5
					out[i] -= push
					out[j] += push
	return out
