extends Control

## Onglet Atelier : assemble jusqu'à BouquetService.MAX_ITEMS plantes d'une
## même catégorie (+ un accessoire optionnel), puis choisit sa destination —
## "Vendre au marché" (BouquetService.sell_bouquet, prix marché × diversité ×
## accessoire) ou "Remettre au client" (QuestService.complete_quest,
## récompense fixe, actif seulement si la composition matche la quête active
## de sa catégorie). Un bouton flottant façon marque-page ouvre en popup la
## liste des quêtes actives + le petit boulot du jour (voir QuestPopup.tscn).

@onready var summary_label: Label = $Content/Summary
@onready var items_list: VBoxContainer = $Content/Scroll/Inner/ItemsList
@onready var accessory_list: VBoxContainer = $Content/Scroll/Inner/AccessoryList
@onready var sell_button: Button = $Content/Actions/SellButton
@onready var quest_button: Button = $Content/Actions/QuestButton
@onready var quest_popup: Control = $QuestPopup

var _selected: Dictionary = {}  # variety_id -> quantité choisie (somme <= MAX_ITEMS)
var _selected_accessory_id: String = ""

func _ready() -> void:
	_refresh()

func _on_quest_tab_button_pressed() -> void:
	quest_popup.open()

func _refresh() -> void:
	_prune_selection()
	_build_items_list()
	_build_accessory_list()
	_update_summary_and_actions()

## Retire de la sélection ce qui n'est plus en stock (ex. vendu depuis
## l'onglet Marché entre-temps) plutôt que de laisser une sélection fantôme.
func _prune_selection() -> void:
	for variety_id in _selected.keys():
		_selected[variety_id] = min(_selected[variety_id], InventoryService.get_quantity(variety_id))
		if _selected[variety_id] <= 0:
			_selected.erase(variety_id)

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

func _build_items_list() -> void:
	for child in items_list.get_children():
		child.queue_free()
	var inventory: Dictionary = InventoryService.get_all()
	if inventory.is_empty():
		var label := Label.new()
		label.text = "Inventaire vide — récoltez des plantes dans le Jardin."
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		items_list.add_child(label)
		return

	for variety_id in inventory:
		var variety: PlantVarietyDef = ContentDB.get_variety(variety_id)
		var display_name: String = variety.get_display_name() if variety else variety_id
		var owned: int = inventory[variety_id]
		var picked: int = _selected.get(variety_id, 0)

		var row := HBoxContainer.new()
		items_list.add_child(row)

		var label := Label.new()
		label.text = "%s (%d/%d en stock)" % [display_name, picked, owned]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)

		var minus := Button.new()
		minus.text = "-"
		minus.disabled = picked <= 0
		minus.pressed.connect(_on_decrement.bind(variety_id))
		row.add_child(minus)

		var plus := Button.new()
		plus.text = "+"
		plus.disabled = picked >= owned or _selected_total() >= BouquetService.MAX_ITEMS
		plus.pressed.connect(_on_increment.bind(variety_id))
		row.add_child(plus)

func _on_increment(variety_id: String) -> void:
	if _selected_total() >= BouquetService.MAX_ITEMS:
		return
	if _selected.get(variety_id, 0) >= InventoryService.get_quantity(variety_id):
		return
	_selected[variety_id] = _selected.get(variety_id, 0) + 1
	_refresh()

func _on_decrement(variety_id: String) -> void:
	if _selected.get(variety_id, 0) <= 0:
		return
	_selected[variety_id] -= 1
	if _selected[variety_id] <= 0:
		_selected.erase(variety_id)
	_refresh()

func _build_accessory_list() -> void:
	for child in accessory_list.get_children():
		child.queue_free()

	var none_button := Button.new()
	none_button.text = "Aucun accessoire"
	none_button.toggle_mode = true
	none_button.button_pressed = _selected_accessory_id.is_empty()
	none_button.pressed.connect(_on_pick_accessory.bind(""))
	accessory_list.add_child(none_button)

	for accessory_id in AccessoryService.get_owned():
		var accessory: AccessoryDef = ContentDB.get_accessory(accessory_id)
		if accessory == null:
			continue
		var button := Button.new()
		button.text = "%s (bonus ×%.2f)" % [accessory.display_name, accessory.bonus_multiplier]
		button.toggle_mode = true
		button.button_pressed = _selected_accessory_id == accessory_id
		button.pressed.connect(_on_pick_accessory.bind(accessory_id))
		accessory_list.add_child(button)

func _on_pick_accessory(accessory_id: String) -> void:
	_selected_accessory_id = accessory_id
	_refresh()

func _update_summary_and_actions() -> void:
	var ids := _selected_variety_ids()
	var bonus := AccessoryService.bonus_multiplier_for(_selected_accessory_id)
	var value := BouquetService.compute_value(ids, bonus)
	summary_label.text = "%d/%d plantes sélectionnées — valeur estimée : %d Pièces d'or" % [ids.size(), BouquetService.MAX_ITEMS, int(round(value))]

	sell_button.disabled = not BouquetService.is_valid_composition(ids)

	var category_id := _selection_category_id(ids)
	var quest_ok := not category_id.is_empty() and QuestService.matches(QuestService.get_active_quest(category_id), ids, _selected_accessory_id)
	quest_button.disabled = not quest_ok

func _selection_category_id(ids: Array) -> String:
	if ids.is_empty():
		return ""
	var variety: PlantVarietyDef = ContentDB.get_variety(ids[0])
	return variety.category_id if variety else ""

func _on_sell_button_pressed() -> void:
	var ids := _selected_variety_ids()
	var bonus := AccessoryService.bonus_multiplier_for(_selected_accessory_id)
	if BouquetService.sell_bouquet(ids, bonus):
		_selected.clear()
		_refresh()

func _on_quest_button_pressed() -> void:
	var ids := _selected_variety_ids()
	if QuestService.complete_quest(ids, _selected_accessory_id):
		_selected.clear()
		_refresh()
