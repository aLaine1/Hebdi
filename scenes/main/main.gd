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
##
## Onboarding progressif (TutorialService) : Atelier/Marché/Journal et
## QuestTabButton sont verrouillés au tout premier lancement, révélés étape
## par étape. `_refresh_tab_locks()` (appelée au `_ready()` et sur
## `EventBus.tutorial_stage_changed`) grise l'icône normale et affiche un
## cadenas à la place (voir LockIcon dans Main.tscn, sprite
## assets/sprites/nav_bar/ico_lock.png) pour un onglet pas encore débloqué, et
## désactive son bouton ; GardenButton
## n'est jamais concerné (toujours débloqué).

const TABS := {
	"garden": preload("res://scenes/garden/Garden.tscn"),
	"atelier": preload("res://scenes/atelier/Atelier.tscn"),
	"market": preload("res://scenes/market/Market.tscn"),
	"journal": preload("res://scenes/journal/Journal.tscn"),
}

@onready var view_container: Control = $ViewContainer
@onready var settings_overlay: Control = $SettingsOverlay
@onready var settings_panel: Control = $SettingsOverlay/Card/VBox/Scroll/Settings
@onready var composition_popup: Control = $CompositionPopup
@onready var quest_popup: Control = $QuestPopup
@onready var quest_tab_button: Button = $QuestTabButton
@onready var shop_popup: Control = $ShopPopup
@onready var journal_popup: Control = $JournalPopup
@onready var weekly_recap_popup: Control = $WeeklyRecapPopup
## Nav en icônes seules (pas de texte, pour rester lisible à petite taille sur
## téléphone — voir nav_icon.gd) : l'onglet actif se marque en teintant l'icône,
## pas en changeant une couleur de police.
@onready var _nav_icons: Dictionary = {
	"garden": $NavBar/Buttons/GardenButton/Icon,
	"atelier": $NavBar/Buttons/AtelierButton/Icon,
	"market": $NavBar/Buttons/MarketButton/Icon,
	"journal": $NavBar/Buttons/JournalButton/Icon,
}
## GardenButton volontairement absent : toujours débloqué, jamais concerné par
## _refresh_tab_locks().
@onready var _lockable_tabs: Dictionary = {
	"atelier": {"button": $NavBar/Buttons/AtelierButton, "lock_icon": $NavBar/Buttons/AtelierButton/LockIcon},
	"market": {"button": $NavBar/Buttons/MarketButton, "lock_icon": $NavBar/Buttons/MarketButton/LockIcon},
	"journal": {"button": $NavBar/Buttons/JournalButton, "lock_icon": $NavBar/Buttons/JournalButton/LockIcon},
}

var _current_view: Node

## Geste caché (mode développeur toujours dispo en prod, jamais visible pour
## l'unique utilisatrice/utilisateur, voir HabitService.dev_tools_unlocked) :
## N taps rapprochés sur le titre "Réglages" révèlent le toggle mode
## développeur (voir _on_settings_title_gui_input).
const _DEV_UNLOCK_TAPS := 7
const _DEV_UNLOCK_WINDOW_MSEC := 3000
var _dev_unlock_tap_count := 0
var _dev_unlock_last_tap_msec := 0

func _ready() -> void:
	# Connecté AVANT check_week_rollover() : le rollover du tout premier
	# _ready() peut lui-même émettre ce signal (récolte(s) de la semaine
	# passée), voir HabitService.check_week_rollover(). Reste connecté après
	# coup pour le déclenchement dev sans reload — voir
	# HabitService.dev_show_harvest_recap().
	EventBus.harvest_recap_ready.connect(_on_harvest_recap_ready)
	HabitService.check_week_rollover()
	EventBus.tutorial_stage_changed.connect(_on_tutorial_stage_changed)
	_refresh_tab_locks()
	_show_tab("garden")

func _on_harvest_recap_ready(entries: Array) -> void:
	# Ferme les Réglages si ouverts : seul déclenchement possible pendant
	# qu'ils le sont, c'est le bouton dev de prévisualisation (voir
	# HabitService.dev_show_harvest_recap) — sans quoi le récap resterait
	# invisible derrière l'overlay.
	settings_overlay.visible = false
	weekly_recap_popup.open(entries)

func _on_tutorial_stage_changed(_stage: int) -> void:
	_refresh_tab_locks()

func _refresh_tab_locks() -> void:
	for tab_id in _lockable_tabs:
		var unlocked: bool = TutorialService.is_tab_unlocked(tab_id)
		var refs: Dictionary = _lockable_tabs[tab_id]
		var button: Button = refs["button"]
		button.disabled = not unlocked
		_nav_icons[tab_id].visible = unlocked
		refs["lock_icon"].visible = not unlocked
	quest_tab_button.visible = TutorialService.is_quest_bookmark_unlocked()

func _on_garden_button_pressed() -> void:
	_show_tab("garden")

func _on_atelier_button_pressed() -> void:
	_show_tab("atelier")

func _on_market_button_pressed() -> void:
	_show_tab("market")

func _on_journal_button_pressed() -> void:
	_show_tab("journal")

func _show_tab(tab_id: String) -> void:
	TutorialService.refresh()
	if not TutorialService.is_tab_unlocked(tab_id):
		return  # défense en profondeur : le bouton correspondant est déjà désactivé
	if _current_view:
		_current_view.queue_free()
	_current_view = TABS[tab_id].instantiate()
	view_container.add_child(_current_view)
	if _current_view.has_signal("composition_requested"):
		_current_view.composition_requested.connect(_on_composition_requested)
		composition_popup.visibility_changed.connect(_current_view.refresh_gold_label)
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

## _DEV_UNLOCK_TAPS taps sur le titre "Réglages" en moins de
## _DEV_UNLOCK_WINDOW_MSEC révèlent le toggle mode développeur, sinon caché
## (voir settings.gd::reveal_dev_mode_toggle). Même vérif touch+mouse OR'd que
## tutorial_banner.gd::_on_gui_input : sans risque de double-comptage ici,
## gui_input (contrairement à _input/_unhandled_input) ne délivre qu'un seul
## des deux événements par vraie pression sur Android.
func _on_settings_title_gui_input(event: InputEvent) -> void:
	var tapped: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if not tapped:
		return
	var now := Time.get_ticks_msec()
	if now - _dev_unlock_last_tap_msec > _DEV_UNLOCK_WINDOW_MSEC:
		_dev_unlock_tap_count = 0
	_dev_unlock_last_tap_msec = now
	_dev_unlock_tap_count += 1
	if _dev_unlock_tap_count >= _DEV_UNLOCK_TAPS:
		_dev_unlock_tap_count = 0
		settings_panel.reveal_dev_mode_toggle()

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
