extends Control

## Popup de composition d'un bouquet/panier, ouvert depuis une des deux cartes
## de l'Atelier (voir atelier.gd). Grille des plantes en stock pour la
## catégorie choisie (sprite + quantité possédée) : taper une plante fait
## cycler sa quantité sélectionnée (0 -> 1 -> 2 -> ... -> retour à 0), plutôt
## que des boutons +/- séparés — "sélectionner un sprite le met en évidence"
## se lit comme un highlight qui reste actif tant que la quantité est > 0.
## Un tap seul (compter 1 exemplaire) marche pour une composition diversifiée,
## mais cycler permet aussi de composer avec une seule variété en stock (ex.
## 4x la même fleur, voir BouquetService._SAME_VARIETY_PENALTY/
## _DIVERSITY_BONUS_BY_DISTINCT_COUNT — un bouquet à diversité 1 reste
## vendable, juste nettement moins valorisé, design v4). 2 à 4 plantes au
## total, tous stocks/catégories confondus (BouquetService.MIN_ITEMS/
## MAX_ITEMS). Les accessoires possédés se choisissent via un carrousel à
## taille FIXE (AccessoryCarousel) plutôt qu'une liste dont la hauteur varie
## selon le nombre d'accessoires possédés : l'accessoire courant au centre
## (icône procédurale, voir AccessoryPlaceholder, + nom/utilisations
## restantes) flanqué d'un aperçu réduit et estompé (modulate alpha, voir
## CompositionPopup.tscn) des deux voisins immédiats — ça donne tout de suite
## l'air d'un vrai carrousel plutôt qu'un simple sélecteur, sans qu'on ait à
## deviner qu'il y a d'autres accessoires à côté. Le swipe horizontal (voir
## _on_carousel_gui_input — seuil de distance, pas de suivi continu du doigt,
## contrairement au carrousel du Jardin qui affiche un contenu bien plus
## grand) est l'interaction privilégiée ; PrevButton/NextButton restent une
## alternative tap. Un tap direct sur un aperçu voisin est délibérément SANS
## effet (design : le swipe doit rester le geste naturel, pas concurrencé par
## un raccourci). Chaque changement d'accessoire (bouton ou swipe, jamais un
## simple _refresh) glisse+fond l'icône dans le sens du mouvement — voir
## _animate_icon_transition. Le bouton "Vendre" route automatiquement vers
## la quête active de la catégorie
## si la composition matche (récompense fixe), sinon vers la vente au prix
## marché (BouquetService) — le joueur n'a rien à choisir entre les deux
## (décision produit explicite).

const COLUMNS := 3
const CELL_SIZE := Vector2(96, 118)
const ICON_SIZE := Vector2(76, 76)

const _SELECTED_STYLE := preload("res://scenes/atelier/composition_cell_selected.tres")
const _UNSELECTED_STYLE := preload("res://scenes/atelier/composition_cell_unselected.tres")
const _GOLD_COIN_TEXTURE := preload("res://assets/sprites/GoldCoin.png")

@onready var title_label: Label = $Card/VBox/Header/Title
@onready var ingredients_grid: GridContainer = $Card/VBox/Scroll/Content/IngredientsGrid
@onready var empty_label: Label = $Card/VBox/Scroll/Content/EmptyLabel
@onready var price_label: RichTextLabel = $Card/VBox/PriceLabel
@onready var prev_button: Button = $Card/VBox/AccessoryCarousel/PrevButton
@onready var next_button: Button = $Card/VBox/AccessoryCarousel/NextButton
@onready var prev_preview: AccessoryPlaceholder = $Card/VBox/AccessoryCarousel/CarouselCenter/PrevPreview
@onready var next_preview: AccessoryPlaceholder = $Card/VBox/AccessoryCarousel/CarouselCenter/NextPreview
@onready var accessory_icon: AccessoryPlaceholder = $Card/VBox/AccessoryCarousel/CarouselCenter/CurrentAccessory/AccessoryIcon
@onready var accessory_label: Label = $Card/VBox/AccessoryCarousel/CarouselCenter/CurrentAccessory/AccessoryLabel
@onready var sell_button: Button = $Card/VBox/Actions/SellButton

## Seuil de distance (en pixels logiques du Control, indépendant de la
## densité de l'écran) au-delà duquel un glissement sur le carrousel compte
## comme un swipe plutôt qu'un simple tap — voir _on_carousel_gui_input.
const _SWIPE_THRESHOLD := 30.0
## Distance et durée du glissement d'icône lors d'un changement d'accessoire
## (voir _animate_icon_transition) — assez court pour rester réactif à des
## swipes répétés, assez large pour se voir clairement sur une icône de 56px.
const _SLIDE_DISTANCE := 46.0
const _SLIDE_DURATION := 0.2

var _category_id: String = ""
var _selected: Dictionary = {}  # variety_id -> quantité choisie (somme <= MAX_ITEMS)
var _selected_accessory_id: String = ""
var _owned_accessories: Array[AccessoryDef] = []  # famille de _category_id, reconstruit à chaque _refresh()
var _displayed_accessory: AccessoryDef = null  # ce qu'affiche actuellement accessory_icon, pour le clone sortant
var _slide_tween: Tween
var _outgoing_icon: AccessoryPlaceholder = null  # clone en cours de sortie, pour le nettoyer si une nouvelle transition l'interrompt
var _carousel_drag_start_x: float = 0.0
var _carousel_dragging: bool = false

## Même largeur figée que les boutons-prix du Marché (voir
## Palette.price_button_min_width et shop_popup.gd::_add_action_row), centré
## verticalement dans la rangée Actions (seul enfant, l'accessoire ayant sa
## propre rangée dédiée — voir AccessoryCarousel).
func _ready() -> void:
	sell_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sell_button.custom_minimum_size.x = Palette.price_button_min_width(self, _GOLD_COIN_TEXTURE, 18)

func open(category_id: String, title: String) -> void:
	_category_id = category_id
	title_label.text = title
	_selected.clear()
	var default_accessory: AccessoryDef = ContentDB.get_default_accessory(category_id)
	_selected_accessory_id = default_accessory.id if default_accessory else ""
	visible = true
	_refresh()

func close() -> void:
	visible = false

## Ferme au RELÂCHEMENT (pas à l'appui) : depuis que ce popup vit au niveau de
## Main et s'affiche par-dessus la NavBar (voir main.gd), fermer dès l'appui
## rend Dim invisible avant que l'événement de relâchement du MÊME tap ne soit
## traité — celui-ci tombe alors directement sur le bouton de nav désormais
## démasqué et déclenche un changement d'onglet fantôme (confirmé par debug
## logging sur device : un seul événement MouseButton pressed=true atteint
## Dim, puis GardenButton.pressed s'est déclenché juste après). Fermer sur le
## relâchement laisse Dim consommer tout le geste avant de disparaître.
func _on_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close()

func _on_close_button_pressed() -> void:
	close()

func _refresh() -> void:
	_prune_selection()
	_build_grid()
	_build_accessory_carousel()
	_update_price_and_actions()

## Retire de la sélection ce qui n'est plus en stock, ou en réduit la quantité
## si le stock a baissé (ex. vendu depuis l'onglet Marché entre-temps) —
## plutôt que de laisser une sélection fantôme invisible à l'écran. Si
## l'accessoire choisi a épuisé son lot d'utilisations entre-temps (design v4
## §1-2, ex. rouvert après une vente d'une session précédente), retombe sur
## l'accessoire par défaut de la catégorie plutôt que sur "" — il y a
## toujours un accessoire sélectionné (voir open()), jamais "aucun".
func _prune_selection() -> void:
	for variety_id in _selected.keys():
		_selected[variety_id] = min(_selected[variety_id], InventoryService.get_quantity(variety_id))
		if _selected[variety_id] <= 0:
			_selected.erase(variety_id)
	if not AccessoryService.is_owned(_selected_accessory_id):
		var default_accessory: AccessoryDef = ContentDB.get_default_accessory(_category_id)
		_selected_accessory_id = default_accessory.id if default_accessory else ""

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

## Reconstruit la liste des accessoires possédés de la famille de cette
## catégorie (rubans/fils pour un bouquet, paniers/cagettes pour un panier —
## voir AccessoryDef.category_id ; alternatives pas encore achetées exclues,
## voir AccessoryService.is_owned, direction le Marché pour ça), puis affiche
## celui actuellement sélectionné — ou le premier de la liste si l'accessoire
## choisi n'y est plus (lot épuisé entre-temps, déjà retombé sur le défaut
## via _prune_selection avant cet appel).
func _build_accessory_carousel() -> void:
	## .assign() plutôt qu'une réaffectation directe (=) : get_accessories_for_category
	## renvoie un Array générique (non typé), et GDScript refuse au runtime
	## d'assigner un Array générique à une variable Array[AccessoryDef] —
	## .assign() copie les éléments avec la vérification de type attendue.
	_owned_accessories.assign(ContentDB.get_accessories_for_category(_category_id).filter(
		func(a: AccessoryDef) -> bool: return AccessoryService.is_owned(a.id)
	))
	var index := _current_accessory_index()
	_show_accessory_at(maxi(index, 0))  # direction=0 (défaut) : pas d'animation, simple rafraîchissement

func _current_accessory_index() -> int:
	for i in _owned_accessories.size():
		if _owned_accessories[i].id == _selected_accessory_id:
			return i
	return -1

## Affiche l'accessoire à `index`, en bouclant (le carrousel "tourne" : après
## le dernier revient au premier, et inversement) — met à jour l'icône
## procédurale, le libellé, les deux aperçus voisins (flanquant le centre, en
## réduit/estompé — voir CompositionPopup.tscn) et le prix de vente, SANS
## reconstruire toute la popup (contrairement à _refresh) : un tap sur une
## flèche ou un swipe ne doit pas faire clignoter la grille d'ingrédients pour
## rien. `direction` (+1/-1) anime un glissement dans ce sens (voir
## _animate_icon_transition) ; 0 (défaut, utilisé par _build_accessory_carousel
## à chaque _refresh) met à jour instantanément, sans animation — un tap sur
## une plante ne doit pas faire glisser le carrousel pour rien.
func _show_accessory_at(index: int, direction: int = 0) -> void:
	var multiple: bool = _owned_accessories.size() > 1
	prev_button.disabled = not multiple
	next_button.disabled = not multiple
	prev_preview.visible = multiple
	next_preview.visible = multiple
	if _owned_accessories.is_empty():
		return
	index = wrapi(index, 0, _owned_accessories.size())
	var accessory: AccessoryDef = _owned_accessories[index]
	_selected_accessory_id = accessory.id

	if direction != 0 and _displayed_accessory != null and _displayed_accessory.id != accessory.id:
		_animate_icon_transition(accessory, direction)
	else:
		accessory_icon.set_accessory(accessory)
	_displayed_accessory = accessory

	## Même convention "×N" que les quantités de plantes dans cette même popup
	## (voir quantity_label plus haut) : le nombre d'utilisations restantes du
	## lot (design v4 §1-2) plutôt que le bonus, qui lui ne change jamais tant
	## qu'on n'achète pas un autre accessoire.
	accessory_label.text = accessory.display_name if accessory.is_default else "%s ×%d" % [accessory.display_name, AccessoryService.remaining_uses(accessory.id)]
	if multiple:
		var count := _owned_accessories.size()
		prev_preview.set_accessory(_owned_accessories[wrapi(index - 1, 0, count)])
		next_preview.set_accessory(_owned_accessories[wrapi(index + 1, 0, count)])
	_update_price_and_actions()

## Glissement + fondu dans le sens du mouvement (direction +1 = "suivant",
## le contenu arrive depuis la droite comme l'aperçu qui s'y trouvait ;
## -1 = "précédent", arrive depuis la gauche) : un clone temporaire affiche
## l'ANCIEN accessoire et glisse hors du cadre en s'estompant, pendant que
## l'icône réelle (déjà mise à jour avec le nouvel accessoire) glisse depuis
## le bord opposé jusqu'à sa place. Même esprit que le fondu+pop de
## PlantPlaceholder (scenes/garden/plant_placeholder.gd) pour un changement de
## stade, mais en glissement horizontal — plus adapté à la sémantique "on
## tourne le carrousel" qu'un grossissement. Le clone est ajouté au popup
## lui-même (pas dans le VBoxContainer de l'icône) : un Container repositionne
## tout nouvel enfant selon sa mise en page, ce qui casserait le calque exact
## par-dessus l'icône réelle.
func _animate_icon_transition(accessory: AccessoryDef, direction: int) -> void:
	if _slide_tween and _slide_tween.is_valid():
		_slide_tween.kill()
	if _outgoing_icon and is_instance_valid(_outgoing_icon):
		_outgoing_icon.queue_free()  # transition précédente interrompue (swipe/tap répété) : son propre nettoyage (tween_callback) ne se déclenchera jamais puisqu'on vient de tuer son tween

	var outgoing := AccessoryPlaceholder.new()
	outgoing.size = accessory_icon.size
	outgoing.global_position = accessory_icon.global_position
	outgoing.set_accessory(_displayed_accessory)
	add_child(outgoing)
	_outgoing_icon = outgoing

	accessory_icon.set_accessory(accessory)
	var base_x: float = accessory_icon.position.x
	accessory_icon.position.x = base_x + direction * _SLIDE_DISTANCE
	accessory_icon.modulate.a = 0.0

	_slide_tween = create_tween()
	_slide_tween.set_parallel(true)
	_slide_tween.tween_property(outgoing, "position:x", outgoing.position.x - direction * _SLIDE_DISTANCE, _SLIDE_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_slide_tween.tween_property(outgoing, "modulate:a", 0.0, _SLIDE_DURATION)
	_slide_tween.tween_property(accessory_icon, "position:x", base_x, _SLIDE_DURATION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_slide_tween.tween_property(accessory_icon, "modulate:a", 1.0, _SLIDE_DURATION)
	_slide_tween.chain().tween_callback(func() -> void:
		outgoing.queue_free()
		if _outgoing_icon == outgoing:
			_outgoing_icon = null
	)

func _on_prev_button_pressed() -> void:
	_show_accessory_at(_current_accessory_index() - 1, -1)

func _on_next_button_pressed() -> void:
	_show_accessory_at(_current_accessory_index() + 1, 1)

## Swipe horizontal sur l'icône/le libellé : un seuil de distance au
## relâchement plutôt qu'un suivi continu du doigt (contrairement au
## carrousel du Jardin, garden.gd, qui anime tout un écran de contenu — ici
## un simple pas suffit, pas besoin de faire glisser visuellement l'icône).
## Souris uniquement, même raison que _on_ingredient_gui_input : un OR avec
## InputEventScreenTouch ferait avancer de 2 crans par tap Android (émulation
## tactile->souris).
func _on_carousel_gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var mouse_event := event as InputEventMouseButton
	if mouse_event.pressed:
		_carousel_drag_start_x = mouse_event.position.x
		_carousel_dragging = true
	elif _carousel_dragging:
		_carousel_dragging = false
		var delta: float = mouse_event.position.x - _carousel_drag_start_x
		if delta <= -_SWIPE_THRESHOLD:
			_on_next_button_pressed()
		elif delta >= _SWIPE_THRESHOLD:
			_on_prev_button_pressed()

## Le bouton Vendre affiche directement la valeur (icône + nombre, voir
## CompositionPopup.tscn) plutôt qu'un simple texte "Vendre" — plus dense
## d'information, pas besoin d'une ligne "Valeur estimée" séparée.
func _update_price_and_actions() -> void:
	var ids := _selected_variety_ids()
	var bonus := AccessoryService.bonus_multiplier_for(_selected_accessory_id)
	var value := BouquetService.compute_value(ids, bonus)
	price_label.text = "[center]%d/%d sélectionné(s)[/center]" % [ids.size(), BouquetService.MAX_ITEMS]
	sell_button.text = str(int(round(value)))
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
		sold = BouquetService.sell_bouquet(ids, bonus, _selected_accessory_id)
	if sold:
		close()
