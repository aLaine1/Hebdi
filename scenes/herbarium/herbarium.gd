extends Control

## Onglet Herbier : une grille par catégorie, avec TOUTES les variétés de la
## collection (doc section 6). Chaque case part verrouillée (silhouette) et
## se débloque dès qu'une entrée d'herbier existe pour cette variété — pas
## de filtres séparés, l'état de chaque case raconte déjà tout.

const HERBARIUM_CELL := preload("res://scenes/herbarium/HerbariumCell.tscn")

@onready var category_tabs: TabBar = $CategoryTabs
@onready var counter_label: Label = $Counter
@onready var grid: GridContainer = $GridView

var _current_category_id: String = ""

func _ready() -> void:
	for category_id in ContentDB.categories.keys():
		category_tabs.add_tab(ContentDB.get_category(category_id).display_name)
	category_tabs.tab_selected.connect(_on_category_selected)
	if category_tabs.tab_count > 0:
		_on_category_selected(0)

func _on_category_selected(tab_index: int) -> void:
	_current_category_id = ContentDB.categories.keys()[tab_index]
	_refresh()

func _refresh() -> void:
	for child in grid.get_children():
		child.queue_free()

	# Le nom/sprite ne se révèle qu'à la complétion (stade final atteint : 3/3
	# fleur, 2/2 fruit/légume, 4/4 arbre), pas dès la première rencontre — une
	# plante encore incomplète reste "???", comme jamais rencontrée. La donnée
	# de progression (habit_service.gd) garde quand même son entrée en interne
	# pour ne jamais régresser une fois la variété complétée.
	var revealed_by_variety: Dictionary = {}
	for entry in SaveManager.data["herbarium"]:
		if entry["category_id"] == _current_category_id and entry["status"] == "complete":
			revealed_by_variety[entry["variety_id"]] = entry

	var varieties: Array[PlantVarietyDef] = ContentDB.variety_database.get_by_category(_current_category_id)
	counter_label.text = "%d / %d" % [revealed_by_variety.size(), varieties.size()]

	for variety in varieties:
		var cell: PanelContainer = HERBARIUM_CELL.instantiate()
		grid.add_child(cell)
		if revealed_by_variety.has(variety.id):
			cell.set_entry(variety, revealed_by_variety[variety.id])
		else:
			cell.set_locked(variety)
