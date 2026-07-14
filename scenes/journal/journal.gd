extends VBoxContainer

## Onglet Journal : 3 sous-onglets (Herbier, Suivi, Succès) façon TabBar —
## même pattern que Marché/Atelier (voir market.gd) : boutons construits
## dynamiquement, stylés avec les styleboxes/couleurs "tab_selected"/
## "tab_unselected" du thème global. Regroupe les écrans Herbier et Suivi
## existants (inchangés) avec la nouvelle vitrine Succès.

const TABS := {
	"herbarium": preload("res://scenes/herbarium/Herbarium.tscn"),
	"tracker": preload("res://scenes/tracker/Tracker.tscn"),
	"achievements": preload("res://scenes/journal/AchievementsView.tscn"),
}
const TAB_LABELS := {
	"herbarium": "Herbier",
	"tracker": "Suivi",
	"achievements": "Succès",
}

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

	_show_tab("herbarium")

func _show_tab(tab_id: String) -> void:
	_current_tab_id = tab_id
	_update_tab_styles()
	if _current_view:
		_current_view.queue_free()
	_current_view = TABS[tab_id].instantiate()
	view_container.add_child(_current_view)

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
