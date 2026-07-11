class_name PlantPlaceholder
extends Control

## Affiche la plante d'une variété à un stade donné : un vrai SPRITE s'il existe
## (assets/sprites/<variety_id>/stage_<n>.png, via SpriteLibrary), sinon un repli
## PROCÉDURAL doux et coloré. L'app reste jolie même sans aucun asset, et chaque
## sprite déposé apparaît automatiquement (voir docs/sprite_spec.md).

const SOIL_COLOR := Color(0.42, 0.30, 0.20)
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
	_draw_soil()
	if stage <= 0:
		return
	if _texture:
		_draw_sprite()
	else:
		_draw_procedural()

func _draw_soil() -> void:
	var soil_h := size.y * 0.1
	draw_rect(Rect2(0, size.y - soil_h, size.x, soil_h), SOIL_COLOR)

## Sprite carré, ancré en bas-centre : sa base plonge légèrement dans la terre.
func _draw_sprite() -> void:
	var soil_h := size.y * 0.1
	var side: float = min(size.x, size.y - soil_h * 0.5)
	var pos := Vector2((size.x - side) * 0.5, (size.y - soil_h * 0.5) - side)
	draw_texture_rect(_texture, Rect2(pos, Vector2(side, side)), false)

func _draw_procedural() -> void:
	var w := size.x
	var h := size.y
	var soil_h := h * 0.1
	var growth := float(stage) / float(max_stage)
	var base := Vector2(w * 0.5, h - soil_h)
	var top := base - Vector2(0, h * 0.5 * growth)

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
