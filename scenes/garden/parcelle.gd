extends Control

## Une parcelle affiche la plante de la semaine d'une catégorie et permet
## de l'arroser. category_id est fixé par instance dans Garden.tscn.
##
## Piège Godot rencontré sur FertilizerParticles (Parcelle.tscn) : un
## commentaire `#` placé entre l'en-tête `[sub_resource type="Gradient" ...]`
## et ses propriétés `offsets`/`colors` corrompt silencieusement le parsing
## dès que le Gradient a plus de 2 points (les offsets intermédiaires
## retombent à 0.0, les couleurs se retrouvent dans le désordre) — sans
## erreur de chargement, donc invisible tant qu'on ne relit pas les valeurs
## réellement chargées. Un Gradient à 2 points a semblé fonctionner avec un
## commentaire (corruption non visible sur seulement 2 points), ce qui a
## d'abord fait croire le problème résolu. Un commentaire placé AVANT la
## ligne d'en-tête casse le parsing différemment (erreur de chargement
## franche). Ne jamais mettre de `#` à l'intérieur d'un bloc
## `[sub_resource]`/`[resource]` dans un .tscn/.tres — mettre la doc côté
## script comme ici, pas dans la ressource elle-même.

const DOT_SIZE := Vector2(14, 14)
const DOT_EMPTY := Color(0.83, 0.80, 0.73)  # taupe clair, visible sur le fond crème

@export var category_id: String = ""

@onready var plant_sprite: Control = $Center/Content/PlantSprite  # script plant_placeholder.gd (set_plant appelé dynamiquement)
@onready var fertilizer_particles: GPUParticles2D = $Center/Content/PlantSprite/FertilizerParticles
@onready var progress_dots: HBoxContainer = $Center/Content/ProgressDots
@onready var water_button: Button = $Center/Content/WaterButton
@onready var kicker_label: Label = $CategoryPrompt/Kicker
@onready var prompt_label: Label = $CategoryPrompt/Prompt

# Construits au runtime, seulement en mode développeur (voir _build_dev_tools).
var _dev_complete_button: Button
var _dev_progress_label: Label
var _water_button_tween: Tween

func _ready() -> void:
	EventBus.habit_completed.connect(_on_habit_completed)
	EventBus.week_rolled_over.connect(_on_week_rolled_over)
	# Halo de rareté (voir plant_placeholder.gd) : n'active cette instance-ci
	# que pour le Jardin — l'Herbier (herbarium_cell.gd) n'y touche jamais.
	plant_sprite.enable_rarity_glow = true
	# PlantSprite a une taille fixe (voir Parcelle.tscn : shrink-center pour ne
	# PAS suivre la largeur des boutons — sinon le bouton dev, plus large,
	# agrandirait le sprite). On recentre les particules dès que sa taille est
	# connue au premier layout.
	plant_sprite.resized.connect(_center_fertilizer_particles)
	_center_fertilizer_particles()
	# Le bouton change de texte ("Arroser" / "Ajouter de l'engrais" / "Terminé"),
	# donc sa largeur bouge : on garde le pivot du rebond centré à chaque resize,
	# sinon la mise à l'échelle parting d'un coin plutôt que du milieu.
	water_button.resized.connect(_center_water_button_pivot)
	_center_water_button_pivot()
	_build_progress_dots()
	_build_category_prompt()
	_build_dev_tools()
	_refresh()

func _center_fertilizer_particles() -> void:
	fertilizer_particles.position = plant_sprite.size / 2

func _center_water_button_pivot() -> void:
	water_button.pivot_offset = water_button.size / 2

## Petit rebond (creux puis retour avec léger dépassement) au clic, pour un
## bouton qui donne une sensation "vivante" plutôt qu'un simple changement
## d'état instantané.
func _bounce_water_button() -> void:
	if _water_button_tween and _water_button_tween.is_valid():
		_water_button_tween.kill()
	water_button.scale = Vector2(0.92, 0.92)
	_water_button_tween = create_tween()
	_water_button_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_water_button_tween.tween_property(water_button, "scale", Vector2.ONE, 0.28)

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

## Rien n'indique ailleurs à quelle habitude correspond cette parcelle (3
## parcelles identiques visuellement) : un petit rappel en haut d'écran, dans
## la couleur d'accent de la catégorie, plutôt qu'un simple titre technique.
## Statique pour la durée de vie de la parcelle (category_id ne change pas
## après l'instanciation) : posé une fois en _ready, pas dans _refresh.
func _build_category_prompt() -> void:
	var category_def: CategoryDef = ContentDB.get_category(category_id)
	if category_def == null:
		return
	kicker_label.text = category_def.display_name
	kicker_label.add_theme_color_override("font_color", Palette.category_accent(category_id))
	prompt_label.text = category_def.garden_prompt

func _on_water_button_pressed() -> void:
	_bounce_water_button()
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
		plant_sprite.set_plant(state.get("variety_id", ""), category_def.plant_kind, stage, max_stage)

	# Halo de rareté : une variété non-commune ne peut venir que d'une graine
	# achetée (le tirage commun ne pioche que dans Rarity.COMMON, voir
	# HabitService._draw_common_variety) — pas de logique de "fin de cycle"
	# dédiée, la variété du cycle suivant écrase simplement celle-ci au
	# prochain _refresh().
	var variety_id: String = state.get("variety_id", "")
	var variety: PlantVarietyDef = ContentDB.get_variety(variety_id) if not variety_id.is_empty() else null
	plant_sprite.set_rarity_glow(variety.rarity if variety else PlantVarietyDef.Rarity.COMMON)

	# Show, don't tell (même logique que le cadre doré de l'Herbier) : le
	# bonus doré (engrais ou, pour un arbre, semaines consécutives) se voit
	# tout de suite dans le Jardin, pas juste en fin de semaine dans l'Herbier.
	fertilizer_particles.emitting = is_fertilized
	# Pastilles atteintes : couleur d'accent de la catégorie (dorées si fertilisé) ;
	# pastilles vides : taupe clair. Contrastées sur le fond crème clair (les
	# anciennes teintes blanches étaient invisibles).
	var lit_color := Palette.GOLD if is_fertilized else Palette.category_accent(category_id)
	for i in progress_dots.get_child_count():
		var dot: Control = progress_dots.get_child(i)
		dot.modulate = lit_color if i < stage else DOT_EMPTY

	# État du bouton d'arrosage :
	#  - plante en cours -> "Arroser"
	#  - plante complète non fertilisée (cycle hebdo) -> "Ajouter de l'engrais"
	#    (un seul bonus possible)
	#  - bonus déjà pris, ou arbre complété -> "Terminé" (désactivé) : plus rien
	#    à faire ce cycle, impossible de cumuler l'engrais.
	# Dans les deux premiers cas, la période courante (jour ou semaine selon le
	# cycle) peut déjà avoir reçu son arrosage : complete_today() serait alors
	# un no-op silencieux, donc le bouton se désactive visuellement plutôt que
	# de rester cliquable sans aucun effet. Le mode dev contourne toujours
	# cette limite (dev_force_water), le bouton y reste donc actif.
	var is_complete: bool = stage >= max_stage
	var can_fertilize: bool = is_complete and not is_fertilized \
		and category_def != null and category_def.cycle_period == CategoryDef.CyclePeriod.WEEK
	var already_watered: bool = not HabitService.dev_mode and HabitService.has_watered_current_period(category_id)
	if can_fertilize:
		water_button.text = "Ajouter de l'engrais"
		water_button.disabled = already_watered
	elif is_complete:
		water_button.text = "Terminé"
		water_button.disabled = true
	else:
		water_button.text = "Arroser"
		water_button.disabled = already_watered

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
