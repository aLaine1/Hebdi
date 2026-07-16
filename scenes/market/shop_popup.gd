extends Control

## Popup générique du Marché : affiche les articles disponibles pour UNE
## catégorie (Graines/Accessoires/Décorations), ouvert au tap de l'icône
## correspondante sur l'écran d'entrée (voir market.gd) — même schéma que
## CompositionPopup côté Atelier (Dim + Card + Header/Scroll), un seul popup
## réutilisé pour les 3 catégories plutôt que 3 scènes presque identiques.

const KIND_TITLES := {
	"seeds": "Graines",
	"accessories": "Accessoires",
	"decorations": "Décorations",
}

const SEED_RARITIES: Array[PlantVarietyDef.Rarity] = [
	PlantVarietyDef.Rarity.UNCOMMON, PlantVarietyDef.Rarity.RARE, PlantVarietyDef.Rarity.EPIC,
]

@onready var title_label: Label = $Card/VBox/Header/Title
@onready var content: VBoxContainer = $Card/VBox/Scroll/Content

var _kind: String = ""

func open(kind: String) -> void:
	_kind = kind
	title_label.text = KIND_TITLES.get(kind, "")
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
	for child in content.get_children():
		child.queue_free()
	match _kind:
		"seeds":
			_build_seeds()
		"accessories":
			_build_accessories()
		"decorations":
			_build_decorations()

## --- Graines ---

func _build_seeds() -> void:
	for category_id in ContentDB.categories.keys():
		var category_def: CategoryDef = ContentDB.get_category(category_id)
		_add_row_label(category_def.display_name)
		var locked := SeedShopService.is_locked(category_id)
		if locked:
			_add_row_label("  Graine en attente de plantation")
			continue
		for rarity in SEED_RARITIES:
			if not SeedShopService.has_seeds_available(category_id, rarity):
				continue
			var cost := SeedShopService.cost_for(rarity)
			var can_afford: bool = SaveManager.data["gold_currency"] >= cost
			var row_text := "  %s — %d Pièces d'or" % [_rarity_label(rarity), cost]
			var button := _add_action_row(row_text, not can_afford)
			button.pressed.connect(_on_buy_seed.bind(category_id, rarity))

func _on_buy_seed(category_id: String, rarity: PlantVarietyDef.Rarity) -> void:
	if SeedShopService.buy_seed(category_id, rarity):
		_refresh()

## --- Accessoires ---

func _build_accessories() -> void:
	for accessory: AccessoryDef in ContentDB.get_accessories():
		if AccessoryService.is_owned(accessory.id):
			_add_row_label("%s — possédé" % accessory.display_name)
			continue
		var can_afford: bool = SaveManager.data["gold_currency"] >= accessory.cost_gold
		var button := _add_action_row("%s — %d Pièces d'or" % [accessory.display_name, accessory.cost_gold], not can_afford)
		button.pressed.connect(_on_buy_accessory.bind(accessory.id))

func _on_buy_accessory(accessory_id: String) -> void:
	if AccessoryService.buy_accessory(accessory_id):
		_refresh()

## --- Décorations ---

func _build_decorations() -> void:
	for decoration: DecorationDef in ContentDB.get_decorations():
		if DecorationService.is_owned(decoration.id):
			var equipped := DecorationService.get_equipped(decoration.slot) == decoration.id
			_add_row_label("%s — %s" % [decoration.display_name, "équipée" if equipped else "possédée"])
			if not equipped:
				var equip_button := _add_action_row("  Équiper", false, "Équiper")
				equip_button.pressed.connect(_on_equip_decoration.bind(decoration.id))
			continue
		var can_afford: bool = SaveManager.data["gold_currency"] >= decoration.cost_gold
		var button := _add_action_row("%s — %d Pièces d'or" % [decoration.display_name, decoration.cost_gold], not can_afford)
		button.pressed.connect(_on_buy_decoration.bind(decoration.id))

func _on_equip_decoration(decoration_id: String) -> void:
	DecorationService.equip(decoration_id)
	_refresh()

func _on_buy_decoration(decoration_id: String) -> void:
	if DecorationService.buy_decoration(decoration_id):
		_refresh()

## --- Aides UI ---

func _rarity_label(rarity: PlantVarietyDef.Rarity) -> String:
	match rarity:
		PlantVarietyDef.Rarity.UNCOMMON: return "Graine peu commune"
		PlantVarietyDef.Rarity.RARE: return "Graine rare"
		PlantVarietyDef.Rarity.EPIC: return "Graine épique"
	return "Graine"

func _add_row_label(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(label)

func _add_action_row(text: String, disabled: bool, button_text: String = "Acheter") -> Button:
	var row := HBoxContainer.new()
	content.add_child(row)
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
