extends Control

## Coquille racine : navigation par onglets (Jardin/Atelier/Marché/Journal),
## instancie la vue courante dans ViewContainer. Déclenche aussi le rollover
## hebdo au lancement.
##
## Les réglages ne sont plus dans la barre de nav (accès temporaire réservé
## au développement, voir SettingsOverlay ci-dessous) : SettingsButton, en
## haut à gauche, vit directement ici (pas dans un onglet) et ouvre l'overlay
## d'un clic direct — visible sur les 4 onglets, comme QuestTabButton en haut
## à droite (voir plus bas).
##
## CompositionPopup/ShopPopup suivent un principe voisin : ce sont des enfants
## de Main (pas des onglets), pour qu'un popup ouvert assombrisse TOUT l'écran
## y compris NavBar et empêche son usage — impossible s'ils restaient des
## enfants de l'onglet, puisque NavBar est un sibling de ViewContainer dessiné
## (et cliqué) par-dessus. Atelier/Marché se contentent d'émettre une demande
## (composition_requested/shop_requested), reçue ici pendant que l'onglet est
## affiché.
##
## QuestPopup, lui, s'ouvre depuis QuestTabButton — un marque-page qui vit ici
## directement (pas dans un onglet) : la quête active + le petit boulot du
## jour ne dépendent d'aucun onglet particulier, il doit rester accessible
## partout plutôt que seulement depuis l'Atelier (ancien comportement).

const TABS := {
	"garden": preload("res://scenes/garden/Garden.tscn"),
	"atelier": preload("res://scenes/atelier/Atelier.tscn"),
	"market": preload("res://scenes/market/Market.tscn"),
	"journal": preload("res://scenes/journal/Journal.tscn"),
}

@onready var view_container: Control = $ViewContainer
@onready var settings_overlay: Control = $SettingsOverlay
@onready var composition_popup: Control = $CompositionPopup
@onready var quest_popup: Control = $QuestPopup
@onready var shop_popup: Control = $ShopPopup
@onready var journal_popup: Control = $JournalPopup
## Nav en icônes seules (pas de texte, pour rester lisible à petite taille sur
## téléphone — voir nav_icon.gd) : l'onglet actif se marque en teintant l'icône,
## pas en changeant une couleur de police.
@onready var _nav_icons: Dictionary = {
	"garden": $NavBar/Buttons/GardenButton/Icon,
	"atelier": $NavBar/Buttons/AtelierButton/Icon,
	"market": $NavBar/Buttons/MarketButton/Icon,
	"journal": $NavBar/Buttons/JournalButton/Icon,
}

var _current_view: Node

func _ready() -> void:
	HabitService.check_week_rollover()
	_show_tab("garden")

func _on_garden_button_pressed() -> void:
	_show_tab("garden")

func _on_atelier_button_pressed() -> void:
	_show_tab("atelier")

func _on_market_button_pressed() -> void:
	_show_tab("market")

func _on_journal_button_pressed() -> void:
	_show_tab("journal")

func _show_tab(tab_id: String) -> void:
	if _current_view:
		_current_view.queue_free()
	_current_view = TABS[tab_id].instantiate()
	view_container.add_child(_current_view)
	if _current_view.has_signal("composition_requested"):
		_current_view.composition_requested.connect(_on_composition_requested)
	if _current_view.has_signal("shop_requested"):
		_current_view.shop_requested.connect(_on_shop_requested)
		shop_popup.visibility_changed.connect(_current_view.refresh_gold_label)
	if _current_view.has_signal("journal_view_requested"):
		_current_view.journal_view_requested.connect(_on_journal_view_requested)
	_highlight_active_tab(tab_id)

## Onglet actif = sprite vert ; les autres restent sur leur sprite gris (voir
## nav_bar_icon.gd — les deux teintes sont des textures distinctes fournies
## telles quelles, pas un tint appliqué en code).
func _highlight_active_tab(tab_id: String) -> void:
	for id in _nav_icons:
		var icon: NavBarIcon = _nav_icons[id]
		icon.set_active(id == tab_id)

func _on_settings_requested() -> void:
	settings_overlay.visible = true

func _on_composition_requested(category_id: String, title: String) -> void:
	composition_popup.open(category_id, title)

func _on_quest_tab_button_pressed() -> void:
	quest_popup.open()

func _on_shop_requested(kind: String) -> void:
	shop_popup.open(kind)

func _on_journal_view_requested(view_id: String) -> void:
	journal_popup.open(view_id)

func _on_settings_close_button_pressed() -> void:
	settings_overlay.visible = false

## Ferme au relâchement : voir le commentaire équivalent dans
## composition_popup.gd (SettingsOverlay affiche aussi par-dessus la NavBar —
## fermer à l'appui laisserait le relâchement du même tap tomber sur un
## bouton de nav fraîchement démasqué).
func _on_settings_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		settings_overlay.visible = false
