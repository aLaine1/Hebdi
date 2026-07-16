extends Control

## Popup de composition d'un bouquet/panier, ouvert depuis une des deux cartes
## de l'Atelier (voir atelier.gd). Grille des plantes en stock pour la
## catégorie choisie (sprite + quantité possédée) : taper une plante fait
## cycler sa quantité sélectionnée (0 -> 1 -> 2 -> ... -> retour à 0), plutôt
## que des boutons +/- séparés — "sélectionner un sprite le met en évidence"
## se lit comme un highlight qui reste actif tant que la quantité est > 0.
## Un tap seul (compter 1 exemplaire) marche pour une composition diversifiée,
## mais cycler permet aussi de composer avec une seule variété en stock (ex.
## 4x la même fleur, voir BouquetService._DIVERSITY_MULTIPLIER_BY_DISTINCT_COUNT
## — un bouquet à diversité 1 reste vendable, juste moins valorisé). 2 à 4
## plantes au total, tous stocks/catégories confondus (BouquetService.MIN_ITEMS/
## MAX_ITEMS). Un bouton optionnel ouvre la liste des accessoires possédés. Le
## bouton "Vendre" route automatiquement vers la quête active de la catégorie
## si la composition matche (récompense fixe), sinon vers la vente au prix
## marché (BouquetService) — le joueur n'a rien à choisir entre les deux
## (décision produit explicite).

const COLUMNS := 3
const CELL_SIZE := Vector2(96, 118)
const ICON_SIZE := Vector2(76, 76)

const _SELECTED_STYLE := preload("res://scenes/atelier/composition_cell_selected.tres")
const _UNSELECTED_STYLE := preload("res://scenes/atelier/composition_cell_unselected.tres")

@onready var title_label: Label = $Card/VBox/Header/Title
@onready var ingredients_grid: GridContainer = $Card/VBox/Scroll/Content/IngredientsGrid
@onready var empty_label: Label = $Card/VBox/Scroll/Content/EmptyLabel
@onready var price_label: Label = $Card/VBox/PriceLabel
@onready var accessory_section: VBoxContainer = $Card/VBox/AccessorySection
@onready var accessory_list: VBoxContainer = $Card/VBox/AccessorySection/AccessoryList
@onready var accessory_button: Button = $Card/VBox/Actions/AccessoryButton
@onready var sell_button: Button = $Card/VBox/Actions/SellButton

var _category_id: String = ""
var _selected: Dictionary = {}  # variety_id -> quantité choisie (somme <= MAX_ITEMS)
var _selected_accessory_id: String = ""
var _accessory_section_open: bool = false

func open(category_id: String, title: String) -> void:
	_category_id = category_id
	title_label.text = title
	_selected.clear()
	_selected_accessory_id = ""
	_accessory_section_open = false
	visible = true
	_refresh()

func close() -> void:
	visible = false

func _on_dim_gui_input(event: InputEvent) -> void:
	var tapped: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed)
	if tapped:
		close()

func _on_close_button_pressed() -> void:
	close()

func _refresh() -> void:
	_prune_selection()
	_build_grid()
	_build_accessory_section()
	_update_price_and_actions()

## Retire de la sélection ce qui n'est plus en stock, ou en réduit la quantité
## si le stock a baissé (ex. vendu depuis l'onglet Marché entre-temps) — et
## l'accessoire choisi s'il n'est plus possédé — plutôt que de laisser une
## sélection fantôme invisible à l'écran.
func _prune_selection() -> void:
	for variety_id in _selected.keys():
		_selected[variety_id] = min(_selected[variety_id], InventoryService.get_quantity(variety_id))
		if _selected[variety_id] <= 0:
			_selected.erase(variety_id)
	if not _selected_accessory_id.is_empty() and not AccessoryService.is_owned(_selected_accessory_id):
		_selected_accessory_id = ""

func _selected_total() -> int:
	var total := 0
	for quantity in _selected.values():
		total += quantity
	return total

## Composition à plat (une entrée par plante, doublons inclus) — le format
## attendu par BouquetService/QuestService.
func _selected_variety_ids() -> Array:
	var ids: Array = []
	for variety_id in _selected:
		for i in _selected[variety_id]:
			ids.append(variety_id)
	return ids

func _build_grid() -> void:
	for child in ingredients_grid.get_children():
		child.queue_free()

	var category_def: CategoryDef = ContentDB.get_category(_category_id)
	var inventory: Dictionary = InventoryService.get_all()
	var variety_ids: Array = inventory.keys().filter(
		func(variety_id: String) -> bool:
			var variety: PlantVarietyDef = ContentDB.get_variety(variety_id)
			return variety != null and variety.category_id == _category_id and inventory[variety_id] > 0
	)

	empty_label.visible = variety_ids.is_empty()
	ingredients_grid.visible = not variety_ids.is_empty()
	if variety_ids.is_empty() or category_def == null:
		return

	for variety_id in variety_ids:
		ingredients_grid.add_child(_build_ingredient_cell(variety_id, category_def, inventory[variety_id]))

func _build_ingredient_cell(variety_id: String, category_def: CategoryDef, owned: int) -> Control:
	var picked: int = _selected.get(variety_id, 0)

	var cell := PanelContainer.new()
	cell.custom_minimum_size = CELL_SIZE
	cell.add_theme_stylebox_override("panel", _SELECTED_STYLE if picked > 0 else _UNSELECTED_STYLE)
	cell.gui_input.connect(_on_ingredient_gui_input.bind(variety_id))

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = MOUSE_FILTER_IGNORE
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	cell.add_child(vbox)

	var icon := PlantPlaceholder.new()
	icon.custom_minimum_size = ICON_SIZE
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.set_plant(variety_id, category_def.plant_kind, category_def.max_stage, category_def.max_stage)
	vbox.add_child(icon)

	var quantity_label := Label.new()
	quantity_label.text = "%d/%d" % [picked, owned] if picked > 0 else "×%d" % owned
	quantity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	quantity_label.mouse_filter = MOUSE_FILTER_IGNORE
	vbox.add_child(quantity_label)

	return cell

## Seul InputEventMouseButton est écouté ici (pas de OR avec
## InputEventScreenTouch comme ailleurs dans l'app) : Android émule par défaut
## un clic souris à partir de chaque tap tactile (emulate_mouse_from_touch),
## donc un OR ferait avancer le cycle de DEUX crans par tap physique — invisible
## pour un simple dismiss/toggle idempotent (le reste de l'app), mais faux pour
## un compteur. La souris seule couvre desktop (clic natif) ET Android (clic
## émulé du tap).
func _on_ingredient_gui_input(event: InputEvent, variety_id: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_cycle_ingredient(variety_id)

## Un tap fait avancer la quantité choisie pour cette variété d'une unité,
## bornée par le stock possédé ET par MAX_ITEMS au total (toutes variétés
## confondues) — puis revient à 0 au tap suivant (cycle plutôt que +/-).
func _cycle_ingredient(variety_id: String) -> void:
	var owned := InventoryService.get_quantity(variety_id)
	var current: int = _selected.get(variety_id, 0)
	var room: int = BouquetService.MAX_ITEMS - (_selected_total() - current)
	var next := current + 1
	if next > owned or next > room:
		next = 0
	if next <= 0:
		_selected.erase(variety_id)
	else:
		_selected[variety_id] = next
	_refresh()

func _build_accessory_section() -> void:
	accessory_section.visible = _accessory_section_open
	if _selected_accessory_id.is_empty():
		accessory_button.text = "Ajouter un accessoire"
	else:
		var accessory: AccessoryDef = ContentDB.get_accessory(_selected_accessory_id)
		accessory_button.text = "Accessoire : %s" % (accessory.display_name if accessory else _selected_accessory_id)

	if not _accessory_section_open:
		return

	for child in accessory_list.get_children():
		child.queue_free()

	var none_button := Button.new()
	none_button.text = "Aucun accessoire"
	none_button.toggle_mode = true
	none_button.button_pressed = _selected_accessory_id.is_empty()
	none_button.pressed.connect(_on_pick_accessory.bind(""))
	accessory_list.add_child(none_button)

	var owned: Array = AccessoryService.get_owned()
	if owned.is_empty():
		var hint := Label.new()
		hint.text = "Aucun accessoire possédé — disponibles au Marché."
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		accessory_list.add_child(hint)
		return

	for accessory_id in owned:
		var accessory: AccessoryDef = ContentDB.get_accessory(accessory_id)
		if accessory == null:
			continue
		var button := Button.new()
		button.text = "%s (bonus ×%.2f)" % [accessory.display_name, accessory.bonus_multiplier]
		button.toggle_mode = true
		button.button_pressed = _selected_accessory_id == accessory_id
		button.pressed.connect(_on_pick_accessory.bind(accessory_id))
		accessory_list.add_child(button)

func _on_accessory_button_pressed() -> void:
	_accessory_section_open = not _accessory_section_open
	_refresh()

func _on_pick_accessory(accessory_id: String) -> void:
	_selected_accessory_id = accessory_id
	_accessory_section_open = false
	_refresh()

func _update_price_and_actions() -> void:
	var ids := _selected_variety_ids()
	var bonus := AccessoryService.bonus_multiplier_for(_selected_accessory_id)
	var value := BouquetService.compute_value(ids, bonus)
	price_label.text = "%d/%d sélectionné(s) \n Valeur estimée : %d Pièces d'or" % [ids.size(), BouquetService.MAX_ITEMS, int(round(value))]
	sell_button.disabled = ids.size() < BouquetService.MIN_ITEMS

## Bouton unique et "intelligent" : remet à un client si la composition matche
## la quête active (récompense fixe), sinon vend au marché (prix courant ×
## diversité × accessoire) — voir QuestService.matches.
func _on_sell_button_pressed() -> void:
	var ids := _selected_variety_ids()
	var bonus := AccessoryService.bonus_multiplier_for(_selected_accessory_id)
	var quest := QuestService.get_active_quest()
	var sold := false
	if QuestService.matches(quest, ids, _selected_accessory_id):
		sold = QuestService.complete_quest(ids, _selected_accessory_id)
	else:
		sold = BouquetService.sell_bouquet(ids, bonus)
	if sold:
		close()
