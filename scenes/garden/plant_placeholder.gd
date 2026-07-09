class_name PlantPlaceholder
extends Control

## Rendu placeholder simple (formes procédurales, pas de sprite) en attendant
## de vrais assets par variété : une tige qui grandit avec un "bourgeon" au
## bout, coloré selon le stade et le type de plante. max_stage varie par
## catégorie (3 pour fleurs/légumes, 4 pour les arbres).

const STAGE_COLORS := {
	CategoryDef.PlantKind.FLOWER: Color(0.93, 0.32, 0.55),
	CategoryDef.PlantKind.TREE: Color(0.22, 0.5, 0.25),
	CategoryDef.PlantKind.VEGETABLE: Color(0.95, 0.55, 0.15),
}
const GROWING_COLOR := Color(0.45, 0.72, 0.35)
const SOIL_COLOR := Color(0.4, 0.28, 0.18)

var plant_kind: CategoryDef.PlantKind = CategoryDef.PlantKind.FLOWER
var stage: int = 0
var max_stage: int = 3

func set_plant(new_kind: CategoryDef.PlantKind, new_stage: int, new_max_stage: int = 3) -> void:
	plant_kind = new_kind
	stage = new_stage
	max_stage = max(new_max_stage, 1)
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var soil_height := h * 0.12
	draw_rect(Rect2(0, h - soil_height, w, soil_height), SOIL_COLOR)

	if stage <= 0:
		return

	var growth: float = float(stage) / float(max_stage)
	var stem_height := h * 0.55 * growth
	var stem_top := Vector2(w * 0.5, h - soil_height - stem_height)
	var stem_bottom := Vector2(w * 0.5, h - soil_height)
	draw_line(stem_bottom, stem_top, GROWING_COLOR, max(w * 0.03, 2.0))

	var head_radius: float = lerp(w * 0.08, w * 0.22, growth)
	var head_color: Color = GROWING_COLOR if stage < max_stage else STAGE_COLORS.get(plant_kind, GROWING_COLOR)
	draw_circle(stem_top, head_radius, head_color)

	if stage >= max_stage and plant_kind == CategoryDef.PlantKind.FLOWER:
		var petal_radius: float = head_radius * 0.55
		for i in 5:
			var angle := TAU * i / 5.0
			var offset := Vector2(cos(angle), sin(angle)) * head_radius * 0.9
			draw_circle(stem_top + offset, petal_radius, head_color.lightened(0.15))
