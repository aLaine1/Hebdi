extends VBoxContainer

## Onglet Marché : bascule Acheter (graines/accessoires/déco) / Vendre (vente
## rapide à l'unité depuis l'inventaire, au prix marché brut — sans le bonus
## de diversité/accessoire, réservé à la composition groupée dans l'Atelier).
## Écran top-level de la nav (plus nesté sous une "Boutique").

const SEED_RARITIES: Array[PlantVarietyDef.Rarity] = [
	PlantVarietyDef.Rarity.UNCOMMON, PlantVarietyDef.Rarity.RARE, PlantVarietyDef.Rarity.EPIC,
]
const MODE_LABELS := {"buy": "Acheter", "sell": "Vendre"}

@onready var gold_label: Label = $GoldCounter
@onready var mode_tab_bar: HBoxContainer = $ModeTabBar
@onready var buy_view: VBoxContainer = $Scroll/Content/BuyView
@onready var sell_view: VBoxContainer = $Scroll/Content/SellView

var _current_mode: String = ""
var _mode_buttons: Dictionary = {}
var _tab_selected_style: StyleBox
var _tab_unselected_style: StyleBox
var _tab_selected_color: Color
var _tab_unselected_color: Color

func _ready() -> void:
	_tab_selected_style = get_theme_stylebox(&"tab_selected", &"TabBar")
	_tab_unselected_style = get_theme_stylebox(&"tab_unselected", &"TabBar")
	_tab_selected_color = get_theme_color(&"font_selected_color", &"TabBar")
	_tab_unselected_color = get_theme_color(&"font_unselected_color", &"TabBar")

	for mode in MODE_LABELS:
		var button := Button.new()
		button.text = MODE_LABELS[mode]
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_show_mode.bind(mode))
		mode_tab_bar.add_child(button)
		_mode_buttons[mode] = button

	_refresh_gold_label()
	_show_mode("buy")

func _show_mode(mode: String) -> void:
	_current_mode = mode
	_update_mode_styles()
	buy_view.visible = mode == "buy"
	sell_view.visible = mode == "sell"
	if mode == "buy":
		_refresh_buy()
	else:
		_refresh_sell()

func _update_mode_styles() -> void:
	for mode in _mode_buttons:
		var button: Button = _mode_buttons[mode]
		var active: bool = mode == _current_mode
		var style: StyleBox = _tab_selected_style if active else _tab_unselected_style
		var color: Color = _tab_selected_color if active else _tab_unselected_color
		button.add_theme_stylebox_override("normal", style)
		button.add_theme_stylebox_override("hover", style)
		button.add_theme_stylebox_override("pressed", style)
		button.add_theme_color_override("font_color", color)
		button.add_theme_color_override("font_hover_color", color)
		button.add_theme_color_override("font_pressed_color", color)

func _refresh_gold_label() -> void:
	gold_label.text = "%d Pièces d'or" % int(SaveManager.data["gold_currency"])

## --- Acheter ---

func _refresh_buy() -> void:
	for child in buy_view.get_children():
		child.queue_free()
	_build_seed_section()
	_build_accessory_section()
	_build_decoration_section()

func _build_seed_section() -> void:
	_add_section_title(buy_view, "Graines")
	for category_id in ContentDB.categories.keys():
		var category_def: CategoryDef = ContentDB.get_category(category_id)
		_add_row_label(buy_view, category_def.display_name)
		var locked := SeedShopService.is_locked(category_id)
		if locked:
			_add_row_label(buy_view, "  Graine en attente de plantation")
			continue
		for rarity in SEED_RARITIES:
			if not SeedShopService.has_seeds_available(category_id, rarity):
				continue
			var cost := SeedShopService.cost_for(rarity)
			var can_afford: bool = SaveManager.data["gold_currency"] >= cost
			var row_text := "  %s — %d Pièces d'or" % [_rarity_label(rarity), cost]
			var button := _add_action_row(buy_view, row_text, not can_afford)
			button.pressed.connect(_on_buy_seed.bind(category_id, rarity))

func _on_buy_seed(category_id: String, rarity: PlantVarietyDef.Rarity) -> void:
	if SeedShopService.buy_seed(category_id, rarity):
		_refresh_buy()
		_refresh_gold_label()

func _build_accessory_section() -> void:
	_add_section_title(buy_view, "Accessoires")
	for accessory: AccessoryDef in ContentDB.get_accessories():
		if AccessoryService.is_owned(accessory.id):
			_add_row_label(buy_view, "%s — possédé" % accessory.display_name)
			continue
		var can_afford: bool = SaveManager.data["gold_currency"] >= accessory.cost_gold
		var button := _add_action_row(buy_view, "%s — %d Pièces d'or" % [accessory.display_name, accessory.cost_gold], not can_afford)
		button.pressed.connect(_on_buy_accessory.bind(accessory.id))

func _on_buy_accessory(accessory_id: String) -> void:
	if AccessoryService.buy_accessory(accessory_id):
		_refresh_buy()
		_refresh_gold_label()

func _build_decoration_section() -> void:
	_add_section_title(buy_view, "Décorations")
	for decoration: DecorationDef in ContentDB.get_decorations():
		if DecorationService.is_owned(decoration.id):
			var equipped := DecorationService.get_equipped(decoration.slot) == decoration.id
			_add_row_label(buy_view, "%s — %s" % [decoration.display_name, "équipée" if equipped else "possédée"])
			if not equipped:
				var equip_button := _add_action_row(buy_view, "  Équiper", false, "Équiper")
				equip_button.pressed.connect(_on_equip_decoration.bind(decoration.id))
			continue
		var can_afford: bool = SaveManager.data["gold_currency"] >= decoration.cost_gold
		var button := _add_action_row(buy_view, "%s — %d Pièces d'or" % [decoration.display_name, decoration.cost_gold], not can_afford)
		button.pressed.connect(_on_buy_decoration.bind(decoration.id))

func _on_equip_decoration(decoration_id: String) -> void:
	DecorationService.equip(decoration_id)
	_refresh_buy()

func _on_buy_decoration(decoration_id: String) -> void:
	if DecorationService.buy_decoration(decoration_id):
		_refresh_buy()
		_refresh_gold_label()

## --- Vendre ---

func _refresh_sell() -> void:
	for child in sell_view.get_children():
		child.queue_free()
	var inventory: Dictionary = InventoryService.get_all()
	if inventory.is_empty():
		_add_row_label(sell_view, "Inventaire vide — récoltez des plantes dans le Jardin.")
		return
	for variety_id in inventory:
		var variety: PlantVarietyDef = ContentDB.get_variety(variety_id)
		var display_name: String = variety.get_display_name() if variety else variety_id
		var quantity: int = inventory[variety_id]
		var price := MarketService.get_current_price(variety_id)
		var row_text := "%s ×%d — %d Pièces d'or/u." % [display_name, quantity, int(round(price))]
		var button := _add_action_row(sell_view, row_text, false, "Vendre 1")
		button.pressed.connect(_on_sell.bind(variety_id))

func _on_sell(variety_id: String) -> void:
	if MarketService.sell(variety_id, 1):
		_refresh_sell()
		_refresh_gold_label()

## --- Aides UI ---

func _rarity_label(rarity: PlantVarietyDef.Rarity) -> String:
	match rarity:
		PlantVarietyDef.Rarity.UNCOMMON: return "Graine peu commune"
		PlantVarietyDef.Rarity.RARE: return "Graine rare"
		PlantVarietyDef.Rarity.EPIC: return "Graine épique"
	return "Graine"

func _add_section_title(parent: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 18)
	parent.add_child(label)

func _add_row_label(parent: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)

func _add_action_row(parent: Control, text: String, disabled: bool, button_text: String = "Acheter") -> Button:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var button := Button.new()
	button.text = button_text
	button.disabled = disabled
	row.add_child(button)
	return button
