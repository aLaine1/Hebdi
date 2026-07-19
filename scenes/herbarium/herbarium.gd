extends Control

## Onglet Herbier : une grille par catégorie, avec TOUTES les variétés de la
## collection (doc section 6). Chaque case part verrouillée (silhouette) et
## son sprite se met à jour dès qu'une entrée d'herbier existe pour cette
## variété (progression en direct) ; le nom, lui, reste masqué "???" jusqu'à
## la complétion (voir herbarium_cell.gd) — pas de filtres séparés, l'état de
## chaque case raconte déjà tout.
##
## Les onglets de catégorie sont des Button dans un HBoxContainer (pas un
## TabBar) : TabBar dimensionne chaque onglet à son propre texte, sans mode
## "répartir sur toute la largeur" — un Button avec size_flags EXPAND_FILL le
## fait nativement. Le style reprend directement les styleboxes/couleurs
## "tab_selected"/"tab_unselected" déjà définis pour TabBar dans le thème
## global (même apparence, juste portée sur des Button).

const HERBARIUM_CELL := preload("res://scenes/herbarium/HerbariumCell.tscn")

@onready var category_tabs: HBoxContainer = $CategoryTabs
@onready var counter_label: Label = $Counter
@onready var grid: GridContainer = $Scroll/GridView

var _current_category_id: String = ""
var _tab_buttons: Dictionary = {}  # category_id -> Button
var _tab_selected_style: StyleBox
var _tab_unselected_style: StyleBox
var _tab_selected_color: Color
var _tab_unselected_color: Color

func _ready() -> void:
	_tab_selected_style = get_theme_stylebox(&"tab_selected", &"TabBar")
	_tab_unselected_style = get_theme_stylebox(&"tab_unselected", &"TabBar")
	_tab_selected_color = get_theme_color(&"font_selected_color", &"TabBar")
	_tab_unselected_color = get_theme_color(&"font_unselected_color", &"TabBar")

	var category_ids := ContentDB.categories.keys()
	for category_id in category_ids:
		var button := Button.new()
		button.text = ContentDB.get_category(category_id).display_name
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_category_selected.bind(category_id))
		category_tabs.add_child(button)
		_tab_buttons[category_id] = button

	if category_ids.size() > 0:
		_on_category_selected(category_ids[0])

func _on_category_selected(category_id: String) -> void:
	_current_category_id = category_id
	_update_tab_styles()
	_refresh()

func _update_tab_styles() -> void:
	for category_id in _tab_buttons:
		var button: Button = _tab_buttons[category_id]
		var active: bool = category_id == _current_category_id
		var style: StyleBox = _tab_selected_style if active else _tab_unselected_style
		var color: Color = _tab_selected_color if active else _tab_unselected_color
		button.add_theme_stylebox_override("normal", style)
		button.add_theme_stylebox_override("hover", style)
		button.add_theme_stylebox_override("pressed", style)
		button.add_theme_color_override("font_color", color)
		button.add_theme_color_override("font_hover_color", color)
		button.add_theme_color_override("font_pressed_color", color)

func _refresh() -> void:
	for child in grid.get_children():
		child.queue_free()

	# Une variété rencontrée (stade > 0) affiche déjà son entrée : le SPRITE
	# suit la progression en direct (herbarium_cell.set_entry met à jour l'icône
	# à chaque nouveau stade), mais le NOM reste masqué "???" tant que le stade
	# final n'est pas atteint (herbarium_cell décide ça lui-même via
	# entry["status"]). Seule une variété jamais rencontrée (stade 0, pas
	# d'entrée du tout) affiche la silhouette générique verrouillée.
	var entry_by_variety: Dictionary = {}
	var completed_count := 0
	for entry in SaveManager.data["herbarium"]:
		if entry["category_id"] != _current_category_id:
			continue
		entry_by_variety[entry["variety_id"]] = entry
		if entry["status"] == "complete":
			completed_count += 1

	var varieties: Array[PlantVarietyDef] = ContentDB.variety_database.get_by_category(_current_category_id)
	counter_label.text = "%d / %d" % [completed_count, varieties.size()]

	for variety in varieties:
		var cell: PanelContainer = HERBARIUM_CELL.instantiate()
		grid.add_child(cell)
		if entry_by_variety.has(variety.id):
			cell.set_entry(variety, entry_by_variety[variety.id])
		else:
			cell.set_locked(variety)
