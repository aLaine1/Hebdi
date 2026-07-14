extends VBoxContainer

## Onglet Boutique : 3 sous-onglets (Marché, Composition, Quêtes) façon
## TabBar — même pattern que l'Herbier (voir herbarium.gd) : boutons
## construits dynamiquement et stylés avec les styleboxes/couleurs
## "tab_selected"/"tab_unselected" du thème global, plutôt que de gros
## boutons pleins. Partagent le même compteur de Pièces d'or affiché en tête ;
## chaque sous-onglet émet `state_changed` après une action qui modifie l'or,
## pour que ce compteur reste à jour sans que les sous-onglets se connaissent
## entre eux (voir tabs/market_tab.gd pour un exemple d'émission).

const TABS := {
	"market": preload("res://scenes/shop/tabs/MarketTab.tscn"),
	"composition": preload("res://scenes/shop/tabs/CompositionTab.tscn"),
	"quests": preload("res://scenes/shop/tabs/QuestsTab.tscn"),
}
const TAB_LABELS := {
	"market": "Marché",
	"composition": "Composition",
	"quests": "Quêtes",
}

@onready var gold_label: Label = $GoldCounter
@onready var sub_tab_bar: HBoxContainer = $SubTabBar
@onready var view_container: Control = $ViewContainer

var _current_view: Node
var _current_tab_id: String = ""
var _tab_buttons: Dictionary = {}
var _tab_selected_style: StyleBox
var _tab_unselected_style: StyleBox
var _tab_selected_color: Color
var _tab_unselected_color: Color

func _ready() -> void:
	_tab_selected_style = get_theme_stylebox(&"tab_selected", &"TabBar")
	_tab_unselected_style = get_theme_stylebox(&"tab_unselected", &"TabBar")
	_tab_selected_color = get_theme_color(&"font_selected_color", &"TabBar")
	_tab_unselected_color = get_theme_color(&"font_unselected_color", &"TabBar")

	for tab_id in TAB_LABELS:
		var button := Button.new()
		button.text = TAB_LABELS[tab_id]
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_show_tab.bind(tab_id))
		sub_tab_bar.add_child(button)
		_tab_buttons[tab_id] = button

	_refresh_gold_label()
	_show_tab("market")

func _show_tab(tab_id: String) -> void:
	_current_tab_id = tab_id
	_update_tab_styles()
	if _current_view:
		_current_view.queue_free()
	_current_view = TABS[tab_id].instantiate()
	view_container.add_child(_current_view)
	if _current_view.has_signal("state_changed"):
		_current_view.state_changed.connect(_refresh_gold_label)

func _update_tab_styles() -> void:
	for tab_id in _tab_buttons:
		var button: Button = _tab_buttons[tab_id]
		var active: bool = tab_id == _current_tab_id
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
