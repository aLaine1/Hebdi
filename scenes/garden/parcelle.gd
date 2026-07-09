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

# Construits au runtime, seulement en mode développeur (voir _build_dev_tools).
var _dev_complete_button: Button
var _dev_progress_label: Label

func _ready() -> void:
	EventBus.habit_completed.connect(_on_habit_completed)
	EventBus.week_rolled_over.connect(_on_week_rolled_over)
	# PlantSprite est étiré par le VBoxContainer parent pour matcher la
	# largeur du bouton (ex. "Ajouter de l'engrais") : son centre réel n'est
	# donc pas figé à (48, 48), il faut le suivre au runtime.
	plant_sprite.resized.connect(_center_fertilizer_particles)
	_center_fertilizer_particles()
	_build_progress_dots()
	_build_dev_tools()
	_refresh()

func _center_fertilizer_particles() -> void:
	fertilizer_particles.position = plant_sprite.size / 2

## Le nombre de pastilles suit max_stage de la catégorie (3 pour fleurs/
## légumes, 4 pour les arbres) — construites au runtime plutôt que figées
## dans la scène, une seule Parcelle servant à toutes les catégories.
func _build_progress_dots() -> void:
	var category_def: CategoryDef = ContentDB.get_category(category_id)
	var growth_dots: int = category_def.max_stage if category_def else 3
	# Une pastille "secrète" en plus pour l'engrais quand la catégorie l'affiche
	# ainsi (fruits : 2 pastilles de pousse + 1 secrète 3/2).
	var secret_dot: int = 1 if (category_def and category_def.show_fertilizer_dot) else 0
	for child in progress_dots.get_children():
		child.queue_free()
	for i in growth_dots + secret_dot:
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
	var show_secret_dot: bool = category_def != null and category_def.show_fertilizer_dot
	for i in progress_dots.get_child_count():
		var dot: Control = progress_dots.get_child(i)
		if show_secret_dot and i == max_stage:
			# Pastille secrète (engrais) : dorée une fois fertilisée, sinon un
			# simple indice discret (plus effacé qu'une pastille de pousse vide).
			dot.modulate = FERTILIZER_COLOR if is_fertilized else Color(1, 1, 1, 0.15)
		elif i < stage:
			# Pastille de pousse atteinte. Sans pastille secrète (fleurs, arbre),
			# la dorure colore aussi les pastilles de pousse ; avec pastille
			# secrète (fruits), seule cette dernière dore.
			dot.modulate = FERTILIZER_COLOR if (is_fertilized and not show_secret_dot) else Color.WHITE
		else:
			dot.modulate = Color(1, 1, 1, 0.3)

	# Le prochain arrosage donnera de l'engrais plutôt qu'un stade : le
	# bouton l'annonce avant le clic.
	water_button.text = "Ajouter de l'engrais" if stage >= max_stage else "Arroser"

	_update_dev_progress()

## Mode développeur : un bouton pour compléter le cycle d'un coup + un compteur
## live de progression vers le badge (threshold cycles complets = 1 badge).
## Construits au runtime, seulement en mode dev, pour vérifier la mécanique de
## badge sans attendre de vraies semaines ni quitter le Jardin.
func _build_dev_tools() -> void:
	if not HabitService.dev_mode:
		return
	var content: VBoxContainer = $Center/Content
	_dev_complete_button = Button.new()
	_dev_complete_button.text = "Compléter le cycle (dev)"
	_dev_complete_button.pressed.connect(_on_dev_complete_pressed)
	content.add_child(_dev_complete_button)

	_dev_progress_label = Label.new()
	_dev_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dev_progress_label.add_theme_font_size_override("font_size", 11)
	content.add_child(_dev_progress_label)

## dev_complete_cycle finalise le cycle PUIS en démarre un nouveau (stade 0) ;
## les signaux émis pendant l'opération rafraîchissent la parcelle avec l'état
## intermédiaire (plante complétée) avant que le nouveau cycle soit posé. Un
## _refresh() après l'appel resynchronise l'affichage sur le cycle fraîchement
## tiré.
func _on_dev_complete_pressed() -> void:
	HabitService.dev_complete_cycle(category_id)
	_refresh()

func _update_dev_progress() -> void:
	if _dev_progress_label == null:
		return
	var badge: BadgeDef = ContentDB.get_badge_for_category(category_id)
	if badge == null:
		_dev_progress_label.text = ""
		return
	var state: Dictionary = SaveManager.data["categories"].get(category_id, {})
	var count: int = state.get("complete_cycles_count", 0)
	var earned: int = SaveManager.data["badges"].get(badge.id, 0)
	_dev_progress_label.text = "Cycles complets : %d/%d · %s ×%d" % [count, badge.threshold, badge.display_name, earned]
