extends PanelContainer

## Bannière persistante de tutoriel (TutorialService) : affiche le texte du
## palier courant pour l'écran hébergeant cette instance (`tab_id`, fixé une
## fois pour toutes dans la scène — Garden.tscn a "garden", Atelier.tscn
## "atelier", Market.tscn "market"). Se met à jour toute seule (habit_completed/
## week_rolled_over pour le texte engrais du palier 0, tutorial_stage_changed
## pour les transitions de palier) et disparaît d'elle-même
## (TutorialService.get_banner_text renvoie "") une fois l'objectif de
## l'étape atteint ou le tutoriel terminé — jamais de bouton pour la fermer
## manuellement, cohérent avec "bannière persistante" plutôt que ponctuelle.
##
## En mode développeur (HabitService.dev_mode), taper n'importe où sur la
## bannière force le passage au palier suivant sans attendre sa vraie
## condition (voir TutorialService.dev_advance_stage()) — plus simple qu'une
## flèche dédiée : `Label` ignore la souris (mouse_filter=2), donc le clic
## remonte directement au gui_input de ce PanelContainer, sans complexité de
## mise en page supplémentaire (même pattern que les cases de
## CompositionPopup/ShopPopup, où seul le conteneur racine gère gui_input).

@export var tab_id: String = ""

@onready var label: RichTextLabel = $Label

func _ready() -> void:
	EventBus.habit_completed.connect(_on_habit_completed)
	EventBus.week_rolled_over.connect(_on_week_rolled_over)
	EventBus.tutorial_stage_changed.connect(_on_tutorial_stage_changed)
	_refresh()

func _on_habit_completed(_category_id: String) -> void:
	_refresh()

func _on_week_rolled_over(_category_id: String, _week_state: Dictionary) -> void:
	_refresh()

func _on_tutorial_stage_changed(_stage: int) -> void:
	_refresh()

func _refresh() -> void:
	var text := TutorialService.get_banner_text(tab_id)
	label.text = text
	visible = not text.is_empty()

## Même convention que les autres outils dev (Réglages) : recharge la scène
## pour que tout (verrous d'onglets, cartes du Marché, etc.) reflète le
## nouveau palier tout de suite, pas seulement via les signaux réactifs.
func _on_gui_input(event: InputEvent) -> void:
	if not HabitService.dev_mode:
		return
	var tapped: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if tapped:
		TutorialService.dev_advance_stage()
		get_tree().reload_current_scene()
