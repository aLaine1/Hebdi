class_name PlantPlaceholder
extends Control

## Affiche la plante d'une variété à un stade donné : un vrai SPRITE s'il existe
## (assets/sprites/<variety_id>/stage_<n>.png, via SpriteLibrary), sinon un repli
## PROCÉDURAL doux et coloré. L'app reste jolie même sans aucun asset, et chaque
## sprite déposé apparaît automatiquement (voir docs/sprite_spec.md).
##
## La plante repose sur un plateau ovale aplati (façon terrain de combat
## Pokémon) plutôt qu'une bande de terre : plus cosy, et un socle neutre qui met
## en valeur aussi bien les sprites transparents que le rendu procédural.

## Couleur du stade final selon le type de plante (alignée sur la palette).
const FINAL_COLORS := {
	CategoryDef.PlantKind.FLOWER: Palette.SPORT,
	CategoryDef.PlantKind.VEGETABLE: Palette.ACTIVITY,
	CategoryDef.PlantKind.TREE: Palette.LESSON,
}
const LEAF_COLOR := Color(0.51, 0.78, 0.46)   # vert tendre des stades intermédiaires
const STEM_COLOR := Color(0.46, 0.68, 0.38)

var plant_kind: CategoryDef.PlantKind = CategoryDef.PlantKind.FLOWER
var stage: int = 0
var max_stage: int = 3
var _texture: Texture2D = null

func set_plant(variety_id: String, new_kind: CategoryDef.PlantKind, new_stage: int, new_max_stage: int = 3) -> void:
	plant_kind = new_kind
	stage = new_stage
	max_stage = max(new_max_stage, 1)
	_texture = SpriteLibrary.get_stage_texture(variety_id, stage) if stage > 0 else null
	queue_redraw()

func _draw() -> void:
	var radii := _platform_radii()
	var center := Vector2(size.x * 0.5, size.y - radii.y - 2.0)
	_draw_platform(center, radii)
	if stage <= 0:
		return
	# La plante s'ancre légèrement au-dessus du centre du plateau : posée
	# dessus plutôt qu'à cheval pile sur son milieu.
	var anchor := center - Vector2(0, radii.y * 0.15)
	if _texture:
		_draw_sprite(anchor, radii)
	else:
		_draw_procedural(anchor, radii)

func _platform_radii() -> Vector2:
	var platform_w := size.x * 0.86
	var platform_h := platform_w * 0.32
	return Vector2(platform_w * 0.5, platform_h * 0.5)

## Plateau ovale aplati à deux tons (contour olive + dessus vert tendre),
## façon terrain de combat Pokémon : un socle qui indique clairement où la
## plante "pose", sans dépendre d'un sprite ni d'une texture de sol.
func _draw_platform(center: Vector2, radii: Vector2) -> void:
	_draw_ellipse(center, radii, Palette.PLATFORM_EDGE)
	_draw_ellipse(center - Vector2(0, radii.y * 0.14), radii * 0.82, Palette.PLATFORM_TOP)

func _draw_ellipse(center: Vector2, radii: Vector2, color: Color, segments: int = 40) -> void:
	var points := PackedVector2Array()
	for i in segments:
		var angle := TAU * i / segments
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	draw_colored_polygon(points, color)

## Sprite carré, ancré en bas-centre sur le plateau : sa base plonge légèrement
## dedans pour paraître posée plutôt que flottante au-dessus.
func _draw_sprite(anchor: Vector2, radii: Vector2) -> void:
	var side: float = min(size.x, size.y - radii.y)
	var pos := Vector2((size.x - side) * 0.5, anchor.y - side + radii.y * 0.3)
	draw_texture_rect(_texture, Rect2(pos, Vector2(side, side)), false)

func _draw_procedural(anchor: Vector2, radii: Vector2) -> void:
	var w := size.x
	var growth := float(stage) / float(max_stage)
	var base := anchor + Vector2(0, radii.y * 0.2)
	var top := base - Vector2(0, size.y * 0.5 * growth)

	draw_line(base, top, STEM_COLOR, max(w * 0.035, 3.0))

	var head_radius: float = lerp(w * 0.09, w * 0.24, growth)
	var mature := stage >= max_stage
	var head_color: Color = FINAL_COLORS.get(plant_kind, LEAF_COLOR) if mature else LEAF_COLOR

	# ombre portée douce
	draw_circle(top + Vector2(0, head_radius * 0.2), head_radius, Color(0.2, 0.16, 0.12, 0.1))

	if mature and plant_kind == CategoryDef.PlantKind.FLOWER:
		var petal_r := head_radius * 0.6
		for i in 5:
			var angle := TAU * i / 5.0
			draw_circle(top + Vector2(cos(angle), sin(angle)) * head_radius * 0.95, petal_r, head_color)
		draw_circle(top, head_radius * 0.55, head_color.darkened(0.14))  # cœur
	else:
		draw_circle(top, head_radius, head_color)
		# reflet doux
		draw_circle(top - Vector2(head_radius * 0.28, head_radius * 0.28), head_radius * 0.34, head_color.lightened(0.22))
