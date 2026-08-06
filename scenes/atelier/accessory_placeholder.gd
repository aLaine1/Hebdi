class_name AccessoryPlaceholder
extends Control

## Icône d'un accessoire : un vrai sprite (AccessoryDef.sprite, assets/sprites/
## Accessories/) si renseigné, sinon un repli procédural doux et coloré plutôt
## qu'un rectangle gris — même esprit que PlantPlaceholder (scenes/garden/
## plant_placeholder.gd), "l'app reste jolie même sans asset". Une silhouette
## par famille (AccessoryDef.category_id) — ruban noué pour un bouquet
## (sport), panier tressé pour un panier (activity) — teintée par
## AccessoryDef.swatch_color pour rester reconnaissable même en petite taille
## dans le carrousel de CompositionPopup.
##
## Fond circulaire à ton neutre MOYEN derrière la silhouette PROCÉDURALE
## (même idée que le plateau de PlantPlaceholder, en plus simple) : un
## swatch_color très clair (cordon blanc) comme très sombre/saturé (ruban
## rouge) restent tous les deux lisibles contre un fond ni trop clair ni trop
## foncé. Un vrai sprite n'en a pas besoin (déjà lisible tel quel, même
## traitement que les icônes de la nav bar/du Journal).

const _BACKDROP_COLOR := Color(0.78, 0.75, 0.70)

var category_id: String = "sport"
var swatch_color: Color = Color.WHITE
var sprite: Texture2D = null

func set_accessory(accessory: AccessoryDef) -> void:
	category_id = accessory.category_id
	swatch_color = accessory.swatch_color
	sprite = accessory.sprite
	queue_redraw()

func _draw() -> void:
	if sprite:
		draw_texture_rect(sprite, Rect2(Vector2.ZERO, size), false)
		return
	var radius: float = min(size.x, size.y) * 0.48
	draw_circle(size * 0.5, radius, _BACKDROP_COLOR)
	if category_id == "activity":
		_draw_basket()
	else:
		_draw_ribbon()

## Nœud papillon : deux ailes triangulaires PLEINES de part et d'autre d'un
## nœud central, plus un pan qui retombe — des triangles/quadrilatères
## convexes simples plutôt qu'une silhouette concave, pour un remplissage
## fiable quelle que soit la taille de l'icône.
func _draw_ribbon() -> void:
	var w := size.x
	var h := size.y
	var center := Vector2(w * 0.5, h * 0.42)

	var left_wing := PackedVector2Array([
		center, center + Vector2(-w * 0.34, -h * 0.24), center + Vector2(-w * 0.34, h * 0.24),
	])
	var right_wing := PackedVector2Array([
		center, center + Vector2(w * 0.34, -h * 0.24), center + Vector2(w * 0.34, h * 0.24),
	])
	_draw_outlined_polygon(left_wing)
	_draw_outlined_polygon(right_wing)

	var tail := PackedVector2Array([
		center + Vector2(-w * 0.09, 0.0), center + Vector2(w * 0.09, 0.0),
		center + Vector2(w * 0.06, h * 0.36), center + Vector2(-w * 0.06, h * 0.36),
	])
	_draw_outlined_polygon(tail)

	draw_circle(center, w * 0.11, swatch_color.darkened(0.25))

## Panier trapézoïdal (convexe) avec anse arquée et quelques traits de
## tressage — même idée de silhouette simple que _draw_ribbon(), pour la
## famille panier.
func _draw_basket() -> void:
	var w := size.x
	var h := size.y
	var top := h * 0.34
	var bottom := h * 0.82
	var half_top := w * 0.36
	var half_bottom := w * 0.26

	var body := PackedVector2Array([
		Vector2(w * 0.5 - half_top, top), Vector2(w * 0.5 + half_top, top),
		Vector2(w * 0.5 + half_bottom, bottom), Vector2(w * 0.5 - half_bottom, bottom),
	])
	_draw_outlined_polygon(body)

	var handle_center := Vector2(w * 0.5, top)
	var handle_radii := Vector2(w * 0.2, h * 0.22)
	var handle_points := PackedVector2Array()
	for i in 17:
		var t: float = PI * i / 16.0
		handle_points.append(handle_center + Vector2(cos(PI - t) * handle_radii.x, -sin(t) * handle_radii.y))
	for i in handle_points.size() - 1:
		draw_line(handle_points[i], handle_points[i + 1], swatch_color.darkened(0.3), max(w * 0.03, 2.0))

	for i in 3:
		var ratio := float(i + 1) / 4.0
		var y: float = lerp(top, bottom, ratio)
		var half: float = lerp(half_top, half_bottom, ratio)
		draw_line(Vector2(w * 0.5 - half, y), Vector2(w * 0.5 + half, y), swatch_color.darkened(0.35), 1.5)

func _draw_outlined_polygon(points: PackedVector2Array) -> void:
	draw_colored_polygon(points, swatch_color)
	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, swatch_color.darkened(0.4), 1.5, true)
