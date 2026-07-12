class_name NavIcon
extends Control

## Icônes de la barre de navigation, dessinées en code (même approche que le
## rendu procédural des plantes — pas d'assets externes à charger). Style
## uniforme : traits fins, pas de remplissage, pour rester cohérent et lisible
## à petite taille. Dessinées en blanc ; la teinte active/inactive vient du
## `modulate`, réglé par main.gd (voir _highlight_active_tab).

enum Kind { GARDEN, TRACKER, HERBARIUM, SHOP, SETTINGS }

const LINE_WIDTH := 2.6

@export var kind: Kind = Kind.GARDEN:
	set(value):
		kind = value
		queue_redraw()

func _draw() -> void:
	var s: float = min(size.x, size.y)
	var c: Vector2 = size * 0.5
	var color := Color.WHITE
	match kind:
		Kind.GARDEN:
			_draw_garden(c, s, color)
		Kind.TRACKER:
			_draw_tracker(c, s, color)
		Kind.HERBARIUM:
			_draw_herbarium(c, s, color)
		Kind.SHOP:
			_draw_shop(c, s, color)
		Kind.SETTINGS:
			_draw_settings(c, s, color)

## Jardin : pousse (tige + 2 feuilles) au-dessus d'une ligne de sol — écho du
## motif déjà utilisé pour les plantes (plant_placeholder.gd).
func _draw_garden(c: Vector2, s: float, color: Color) -> void:
	var base := c + Vector2(0, s * 0.30)
	var top := c + Vector2(0, -s * 0.26)
	draw_line(base, top, color, LINE_WIDTH)
	_draw_leaf(top + Vector2(-s * 0.02, s * 0.02), Vector2(-1, -0.35), s * 0.30, s * 0.16, color)
	_draw_leaf(top + Vector2(s * 0.02, s * 0.10), Vector2(1, -0.2), s * 0.30, s * 0.16, color)
	draw_line(c + Vector2(-s * 0.28, s * 0.30), c + Vector2(s * 0.28, s * 0.30), color, LINE_WIDTH)

## Silhouette de feuille (contour en amande) partant de `origin` en direction
## de `dir`, longue de `length`, large de `width`.
func _draw_leaf(origin: Vector2, dir: Vector2, length: float, width: float, color: Color) -> void:
	var d := dir.normalized()
	var perp := Vector2(-d.y, d.x)
	var tip := origin + d * length
	var points := PackedVector2Array()
	var segments := 10
	for i in segments + 1:
		var t := float(i) / segments
		points.append(origin.lerp(tip, t) + perp * sin(t * PI) * width * 0.5)
	for i in range(segments, -1, -1):
		var t := float(i) / segments
		points.append(origin.lerp(tip, t) - perp * sin(t * PI) * width * 0.5)
	draw_polyline(points, color, LINE_WIDTH, true)

## Suivi : 3 barres croissantes, écho du heatmap de l'onglet Suivi.
func _draw_tracker(c: Vector2, s: float, color: Color) -> void:
	var w := s * 0.15
	var gap := s * 0.09
	var base_y := c.y + s * 0.30
	var heights := [s * 0.32, s * 0.50, s * 0.68]
	var start_x := c.x - (w * 3 + gap * 2) * 0.5
	for i in 3:
		var h: float = heights[i]
		var x := start_x + i * (w + gap)
		draw_rect(Rect2(x, base_y - h, w, h), color, false, LINE_WIDTH)

## Herbier : livre ouvert (deux pages + reliure centrale).
func _draw_herbarium(c: Vector2, s: float, color: Color) -> void:
	var top := c.y - s * 0.28
	var bottom := c.y + s * 0.26
	var spine := c.x
	draw_line(Vector2(spine, top - s * 0.02), Vector2(spine, bottom), color, LINE_WIDTH)
	var left_page := PackedVector2Array([
		Vector2(spine, top), Vector2(c.x - s * 0.32, top + s * 0.04),
		Vector2(c.x - s * 0.32, bottom - s * 0.02), Vector2(spine, bottom - s * 0.06),
	])
	var right_page := PackedVector2Array([
		Vector2(spine, top), Vector2(c.x + s * 0.32, top + s * 0.04),
		Vector2(c.x + s * 0.32, bottom - s * 0.02), Vector2(spine, bottom - s * 0.06),
	])
	draw_polyline(left_page, color, LINE_WIDTH, true)
	draw_polyline(right_page, color, LINE_WIDTH, true)

## Boutique : sac (corps + anse en arc).
func _draw_shop(c: Vector2, s: float, color: Color) -> void:
	var bag_w := s * 0.56
	var bag_h := s * 0.46
	# Décalé vers le haut (vs un simple c.y - 0.06s) pour que le milieu du sac
	# (corps + anse) tombe au centre de l'icône, comme les autres — sinon le
	# gros corps du sac pèse plus que sa petite anse et l'icône paraît "basse".
	var top := c.y - s * 0.16
	draw_rect(Rect2(c.x - bag_w * 0.5, top, bag_w, bag_h), color, false, LINE_WIDTH)
	draw_arc(Vector2(c.x, top - s * 0.02), s * 0.16, PI, TAU, 24, color, LINE_WIDTH, true)

## Réglages : rouage (anneau denté + trou central).
func _draw_settings(c: Vector2, s: float, color: Color) -> void:
	var outer_r := s * 0.32
	var inner_r := s * 0.22
	var teeth := 8
	var points := PackedVector2Array()
	for i in teeth * 2:
		var angle := TAU * i / float(teeth * 2)
		var r: float = outer_r if i % 2 == 0 else inner_r
		points.append(c + Vector2(cos(angle), sin(angle)) * r)
	points.append(points[0])
	draw_polyline(points, color, LINE_WIDTH, true)
	draw_circle(c, inner_r * 0.42, color, false, LINE_WIDTH, true)
