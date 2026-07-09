extends Control

## Une parcelle affiche la plante de la semaine d'une catégorie et permet
## de l'arroser. category_id est fixé par instance dans Garden.tscn.

const FERTILIZER_COLOR := Color(0.95, 0.8, 0.35)
const DOT_SIZE := Vector2(12, 12)

@export var category_id: String = ""

@onready var plant_sprite: Control = $Center/Content/PlantSprite  # script plant_placeholder.gd (set_plant appelé dynamiquement)
@onready var fertilizer_particles: GPUParticles2D = $Center/Content/PlantSprite/FertilizerParticles
@onready var progress_dots: HBoxContainer = $Center/Content/ProgressDots
@onready var water_button: Button = $Center/Content/WaterButton

func _ready() -> void:
	EventBus.habit_completed.connect(_on_habit_completed)
	EventBus.week_rolled_over.connect(_on_week_rolled_over)
	# PlantSprite est étiré par le VBoxContainer parent pour matcher la
	# largeur du bouton (ex. "Ajouter de l'engrais") : son centre réel n'est
	# donc pas figé à (48, 48), il faut le suivre au runtime.
	plant_sprite.resized.connect(_center_fertilizer_particles)
	_center_fertilizer_particles()
	_build_progress_dots()
	_refresh()

func _center_fertilizer_particles() -> void:
	fertilizer_particles.position = plant_sprite.size / 2

## Le nombre de pastilles suit max_stage de la catégorie (3 pour fleurs/
## légumes, 4 pour les arbres) — construites au runtime plutôt que figées
## dans la scène, une seule Parcelle servant à toutes les catégories.
func _build_progress_dots() -> void:
	var category_def: CategoryDef = ContentDB.get_category(category_id)
	var dot_count: int = category_def.max_stage if category_def else 3
	for child in progress_dots.get_children():
		child.queue_free()
	for i in dot_count:
		var dot := ColorRect.new()
		dot.custom_minimum_size = DOT_SIZE
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		progress_dots.add_child(dot)

func _on_water_button_pressed() -> void:
	if HabitService.dev_mode:
		HabitService.dev_force_water(category_id)
	else:
		HabitService.complete_today(category_id)

## Seul signal émis à CHAQUE arrosage, stade changé ou non (l'engrais seul
## n'émet pas plant_stage_changed) : c'est celui qu'il faut écouter pour que
## l'engrais se voie tout de suite (particules, pastilles dorées).
func _on_habit_completed(changed_category_id: String) -> void:
	if changed_category_id == category_id:
		_refresh()

func _on_week_rolled_over(changed_category_id: String, _week_state: Dictionary) -> void:
	if changed_category_id == category_id:
		_refresh()

func _refresh() -> void:
	var state: Dictionary = SaveManager.data["categories"].get(category_id, {})
	var stage: int = state.get("stage", 0)
	var is_fertilized: bool = HabitService.is_gilded(category_id)
	var category_def: CategoryDef = ContentDB.get_category(category_id)
	var max_stage: int = category_def.max_stage if category_def else 3

	if category_def != null:
		plant_sprite.set_plant(category_def.plant_kind, stage, max_stage)

	# Show, don't tell (même logique que le cadre doré de l'Herbier) : le
	# bonus doré (engrais ou, pour un arbre, semaines consécutives) se voit
	# tout de suite dans le Jardin, pas juste en fin de semaine dans l'Herbier.
	fertilizer_particles.emitting = is_fertilized
	var lit_color := FERTILIZER_COLOR if is_fertilized else Color.WHITE
	for i in progress_dots.get_child_count():
		var dot: Control = progress_dots.get_child(i)
		dot.modulate = lit_color if i < stage else Color(1, 1, 1, 0.3)

	# Le prochain arrosage donnera de l'engrais plutôt qu'un stade : le
	# bouton l'annonce avant le clic.
	water_button.text = "Ajouter de l'engrais" if stage >= max_stage else "Arroser"
