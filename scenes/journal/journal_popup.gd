extends Control

## Popup hébergeant l'une des 3 vues du Journal (Herbier/Suivi/Succès), ouvert
## depuis les icônes triforce de journal.gd — même pattern que ShopPopup côté
## Marché (Dim + Card + Header, voir scenes/market/shop_popup.gd), sauf que le
## contenu n'est pas construit ici : on instancie directement la vue existante
## (Herbarium.tscn/Tracker.tscn/AchievementsView.tscn, inchangées) dans
## ViewSlot, chacune gérant déjà son propre affichage/scroll interne.
## Vit au niveau de Main (pas de Journal), voir main.gd — même raison que les
## autres popups : s'afficher par-dessus la NavBar et la bloquer tant qu'il
## est ouvert.

const VIEWS := {
	"herbarium": preload("res://scenes/herbarium/Herbarium.tscn"),
	"tracker": preload("res://scenes/tracker/Tracker.tscn"),
	"achievements": preload("res://scenes/journal/AchievementsView.tscn"),
}
const TITLES := {
	"herbarium": "Herbier",
	"tracker": "Suivi",
	"achievements": "Succès",
}

@onready var title_label: Label = $Card/VBox/Header/Title
@onready var view_slot: Control = $Card/VBox/ViewSlot

var _current_view: Node

func open(view_id: String) -> void:
	title_label.text = TITLES.get(view_id, "")
	if _current_view:
		_current_view.queue_free()
	_current_view = VIEWS[view_id].instantiate()
	view_slot.add_child(_current_view)
	visible = true

func close() -> void:
	visible = false

## Ferme au relâchement, pas à l'appui : voir le commentaire équivalent dans
## composition_popup.gd (ce popup vit aussi au niveau de Main, par-dessus la
## NavBar — fermer à l'appui laisserait le relâchement du même tap tomber sur
## un bouton de nav fraîchement démasqué).
func _on_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close()

func _on_close_button_pressed() -> void:
	close()
