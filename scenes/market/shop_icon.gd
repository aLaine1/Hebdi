class_name ShopIcon
extends Control

## Icônes des 3 catégories du Marché, dessinées en code (même approche que
## NavIcon — pas d'assets externes à charger, cf. scenes/main/nav_icon.gd).
## Un badge circulaire en fond donne du poids visuel à un simple tracé de
## lignes, pour rester lisible en grand sur l'écran d'entrée (pas juste une
## icône de barre de nav).
enum Kind { SEEDS, ACCESSORIES, DECORATIONS }

const LINE_WIDTH := 3.2

@export var kind: Kind = Kind.SEEDS:
	set(value):
		kind = value
		queue_redraw()

func _draw() -> void:
	var s: float = min(size.x, size.y)
	var c: Vector2 = size * 0.5
	draw_circle(c, s * 0.5, Palette.SURFACE_ALT)
	var color := Palette.PRIMARY
	match kind:
		Kind.SEEDS:
			_draw_seeds(c, s, color)
		Kind.ACCESSORIES:
			_draw_accessories(c, s, color)
		Kind.DECORATIONS:
			_draw_decorations(c, s, color)

## Graines : 3 petites graines ovales groupées.
func _draw_seeds(c: Vector2, s: float, color: Color) -> void:
	var offsets: Array[Vector2] = [Vector2(-0.16, 0.08), Vector2(0.16, 0.08), Vector2(0.0, -0.16)]
	for offset: Vector2 in offsets:
		_draw_seed(c + offset * s, s * 0.15, color)

func _draw_seed(pos: Vector2, r: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 16:
		var angle := TAU * i / 16.0
		points.append(pos + Vector2(cos(angle) * r * 0.62, sin(angle) * r))
	draw_colored_polygon(points, color)

## Accessoires : ruban/nœud (deux triangles + un nœud central).
func _draw_accessories(c: Vector2, s: float, color: Color) -> void:
	var half := s * 0.26
	var left_wing := PackedVector2Array([c, c + Vector2(-half, -half * 0.7), c + Vector2(-half, half * 0.7)])
	var right_wing := PackedVector2Array([c, c + Vector2(half, -half * 0.7), c + Vector2(half, half * 0.7)])
	draw_colored_polygon(left_wing, color)
	draw_colored_polygon(right_wing, color)
	draw_circle(c, s * 0.08, color)

## Décorations : petite clôture (3 piquets + une lisse).
func _draw_decorations(c: Vector2, s: float, color: Color) -> void:
	var top_y := c.y - s * 0.22
	var base_y := c.y + s * 0.22
	var rail_y := c.y - s * 0.02
	for dx: float in [-0.22, 0.0, 0.22]:
		var x: float = c.x + dx * s
		draw_line(Vector2(x, top_y), Vector2(x, base_y), color, LINE_WIDTH)
	draw_line(Vector2(c.x - s * 0.28, rail_y), Vector2(c.x + s * 0.28, rail_y), color, LINE_WIDTH)
