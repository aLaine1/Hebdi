extends VBoxContainer

## Onglet Boutique : 3 sous-onglets (Marché, Composition, Quêtes) partageant
## le même compteur de Pièces d'or affiché en tête. Chaque sous-onglet émet
## `state_changed` après une action qui modifie l'or, pour que ce compteur
## reste à jour sans que les sous-onglets aient besoin de se connaître entre
## eux (voir tabs/market_tab.gd pour un exemple d'émission).

const TABS := {
	"market": preload("res://scenes/shop/tabs/MarketTab.tscn"),
	"composition": preload("res://scenes/shop/tabs/CompositionTab.tscn"),
	"quests": preload("res://scenes/shop/tabs/QuestsTab.tscn"),
}

@onready var gold_label: Label = $GoldCounter
@onready var view_container: Control = $ViewContainer

var _current_view: Node

func _ready() -> void:
	_refresh_gold_label()
	_show_tab("market")

func _on_market_button_pressed() -> void:
	_show_tab("market")

func _on_composition_button_pressed() -> void:
	_show_tab("composition")

func _on_quests_button_pressed() -> void:
	_show_tab("quests")

func _show_tab(tab_id: String) -> void:
	if _current_view:
		_current_view.queue_free()
	_current_view = TABS[tab_id].instantiate()
	view_container.add_child(_current_view)
	if _current_view.has_signal("state_changed"):
		_current_view.state_changed.connect(_refresh_gold_label)

func _refresh_gold_label() -> void:
	gold_label.text = "%d Pièces d'or" % int(SaveManager.data["gold_currency"])
