extends Control

## Onglet Herbier : une grille par catégorie, avec TOUTES les variétés de la
## collection (doc section 6). Chaque case part verrouillée (silhouette) et
## son sprite se met à jour dès qu'une entrée d'herbier existe pour cette
## variété (progression en direct) ; le nom, lui, reste masqué "???" jusqu'à
## la complétion (voir herbarium_cell.gd) — pas de filtres séparés, l'état de
## chaque case raconte déjà tout.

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
