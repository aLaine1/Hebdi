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
## MAX_ITEMS).
##
## Les accessoires possédés se choisissent via un vrai carrousel
## (PagedCarousel, voir scripts/ui/paged_carousel.gd — algorithme repris du
## carrousel de parcelles du Jardin, non modifié) plutôt que l'ancien
## sélecteur à icône unique flanquée de deux vignettes figées et non
## interactives : suivi de doigt continu, flick par vélocité, pastilles de
## pagination, et aperçu ("peek") réellement tapable des accessoires voisins
## pour y sauter directement. PrevButton/NextButton restent une alternative
## non tactile, empruntant le même tween d'accroche que le drag
## (carousel.go_to_previous/go_to_next). La sélection affichée
## (_selected_accessory_id) est pilotée par le signal PagedCarousel.
## page_changed, pas par un swap manuel d'icône. Le bouton "Vendre" route
## automatiquement vers la quête active de la catégorie si la composition
## matche (récompense fixe), sinon vers la vente au prix marché
## (BouquetService) — le joueur n'a rien à choisir entre les deux (décision
## produit explicite).

const COLUMNS := 3
const CELL_SIZE := Vector2(96, 118)
const ICON_SIZE := Vector2(76, 76)
const ACCESSORY_ICON_SIZE := Vector2(44, 44)
## Plus petit que le corps de texte par défaut (19, voir Design_v5 §19) :
## le libellé partage une page étroite avec l'icône dans un carrousel à
## aperçu ("peek"), pas une rangée pleine largeur — la taille par défaut
## provoquait des sauts de ligne inutiles sur des noms courts comme
## "Ruban doré ×5".
const ACCESSORY_LABEL_FONT_SIZE := 15

const _SELECTED_STYLE := preload("res://scenes/atelier/composition_cell_selected.tres")
const _UNSELECTED_STYLE := preload("res://scenes/atelier/composition_cell_unselected.tres")
const _GOLD_COIN_TEXTURE := preload("res://assets/sprites/GoldCoin.png")

@onready var title_label: Label = $Card/VBox/Header/Title
@onready var ingredients_grid: GridContainer = $Card/VBox/Scroll/Content/IngredientsGrid
@onready var empty_label: Label = $Card/VBox/Scroll/Content/EmptyLabel
@onready var price_label: RichTextLabel = $Card/VBox/PriceLabel
@onready var prev_button: Button = $Card/VBox/AccessorySection/AccessoryCarousel/PrevButton
@onready var next_button: Button = $Card/VBox/AccessorySection/AccessoryCarousel/NextButton
@onready var carousel: PagedCarousel = $Card/VBox/AccessorySection/AccessoryCarousel/Carousel
@onready var page_indicator: Control = %PageIndicator
@onready var sell_button: Button = $Card/VBox/Actions/SellButton

var _category_id: String = ""
var _selected: Dictionary = {}  # variety_id -> quantité choisie (somme <= MAX_ITEMS)
var _selected_accessory_id: String = ""
var _owned_accessories: Array[AccessoryDef] = []  # famille de _category_id, reconstruit à chaque _refresh()
var _displayed_accessory_ids: Array[String] = []  # ids affichés dans le carrousel, pour détecter un vrai changement (voir _build_accessory_carousel)
var _accessory_page_labels: Array[Label] = []  # parallèle à _owned_accessories, pour rafraîchir le texte sans reconstruire les pages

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
	## Force _build_accessory_carousel à traiter le prochain _refresh() comme
	## un changement, même si l'ensemble d'accessoires possédés est identique
	## à la dernière fermeture — sinon le carrousel resterait scrollé sur
	## l'accessoire affiché lors de la session précédente au lieu de revenir
	## sur le nouveau _selected_accessory_id (défaut de la catégorie).
	_displayed_accessory_ids = []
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
	# CELL_SIZE n'est qu'un plancher : sans ce drapeau, GridContainer laisse
	# chaque colonne à sa largeur minimale et tasse les 3 colonnes à gauche,
	# laissant toute la marge en trop d'un seul côté de la grille plutôt que
	# de la répartir — SIZE_EXPAND_FILL fait grandir les colonnes à parts
	# égales jusqu'à occuper toute la largeur du popup.
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
## voir AccessoryService.is_owned, direction le Marché pour ça).
##
## Différentiel exprès : cette fonction est appelée à CHAQUE _refresh(), y
## compris pour un simple tap sur une plante sans rapport avec les
## accessoires. Si l'ensemble d'ids possédés n'a pas changé depuis le dernier
## appel, on ne touche pas au carrousel (pas de clear_pages/add_page/
## jump_to_page) — seulement le texte des libellés au cas où (utilisations
## restantes) — pour ne jamais faire sauter/clignoter le carrousel sur un
## rafraîchissement qui ne le concerne pas. Seul un changement réel de
## l'ensemble (achat, lot épuisé, ou changement de catégorie via open())
## reconstruit les pages et resynchronise _selected_accessory_id.
func _build_accessory_carousel() -> void:
	var new_accessories: Array[AccessoryDef] = []
	## .assign() plutôt qu'une réaffectation directe (=) : get_accessories_for_category
	## renvoie un Array générique (non typé), et GDScript refuse au runtime
	## d'assigner un Array générique à une variable Array[AccessoryDef] —
	## .assign() copie les éléments avec la vérification de type attendue.
	new_accessories.assign(ContentDB.get_accessories_for_category(_category_id).filter(
		func(a: AccessoryDef) -> bool: return AccessoryService.is_owned(a.id)
	))
	var new_ids: Array[String] = []
	new_ids.assign(new_accessories.map(func(a: AccessoryDef) -> String: return a.id))
	var changed := new_ids != _displayed_accessory_ids
	_owned_accessories = new_accessories

	if changed:
		_displayed_accessory_ids = new_ids
		carousel.clear_pages()
		_accessory_page_labels.clear()
		for accessory in _owned_accessories:
			var label := Label.new()
			carousel.add_page(_build_accessory_page(accessory, label))
			_accessory_page_labels.append(label)
		var index := maxi(_current_accessory_index(), 0)
		if not _owned_accessories.is_empty():
			_selected_accessory_id = _owned_accessories[index].id
		carousel.jump_to_page(index)  # instantané, pas de tween — même intention que l'ancien direction=0
	else:
		_refresh_accessory_labels()

	var multiple: bool = _owned_accessories.size() > 1
	prev_button.visible = multiple
	next_button.visible = multiple
	prev_button.disabled = not multiple
	next_button.disabled = not multiple
	page_indicator.visible = multiple

func _current_accessory_index() -> int:
	for i in _owned_accessories.size():
		if _owned_accessories[i].id == _selected_accessory_id:
			return i
	return -1

## Une page = icône procédurale (AccessoryPlaceholder, réutilisée telle
## quelle) + libellé, centrés — le `label` est construit par l'appelant et
## injecté ici pour rester accessible ensuite via _accessory_page_labels
## sans avoir à retraverser l'arbre de nœuds du carrousel.
##
## `page` est directement le VBoxContainer, PAS un CenterContainer qui
## l'envelopperait : un CenterContainer place son enfant à SA taille minimale
## propre plutôt que de l'étirer sur la largeur allouée — et la taille
## minimale d'un Label en autowrap s'effondre à un mot, pas à la largeur du
## texte complet. Résultat, avec un CenterContainer, le libellé se voyait
## comprimé sur une largeur minuscule et sautait des lignes inutilement même
## quand la page avait largement la place. Un VBoxContainer nu, lui, étire
## ses enfants sans drapeau "shrink" sur toute sa largeur (le libellé n'en a
## pas, l'icône si, via SIZE_SHRINK_CENTER) — le texte se centre visuellement
## via horizontal_alignment, pas en rétrécissant son conteneur.
func _build_accessory_page(accessory: AccessoryDef, label: Label) -> Control:
	var page := VBoxContainer.new()
	page.alignment = BoxContainer.ALIGNMENT_CENTER

	var icon := AccessoryPlaceholder.new()
	icon.custom_minimum_size = ACCESSORY_ICON_SIZE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.set_accessory(accessory)
	page.add_child(icon)

	label.text = _accessory_label_text(accessory)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.add_theme_font_size_override("font_size", ACCESSORY_LABEL_FONT_SIZE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(label)

	return page

## Même convention "×N" que les quantités de plantes dans cette même popup
## (voir quantity_label plus haut) : le nombre d'utilisations restantes du
## lot (design v4 §1-2) plutôt que le bonus, qui lui ne change jamais tant
## qu'on n'achète pas un autre accessoire.
func _accessory_label_text(accessory: AccessoryDef) -> String:
	return accessory.display_name if accessory.is_default else "%s ×%d" % [accessory.display_name, AccessoryService.remaining_uses(accessory.id)]

## Filet de sécurité pour l'appel "ensemble inchangé" de _build_accessory_carousel :
## en pratique les utilisations restantes ne peuvent pas changer sans qu'une
## vente ferme le popup (donc sans que l'ensemble d'ids change aussi), mais
## rafraîchir le texte en place reste correct et sans risque de clignotement.
func _refresh_accessory_labels() -> void:
	for i in _owned_accessories.size():
		if i < _accessory_page_labels.size():
			_accessory_page_labels[i].text = _accessory_label_text(_owned_accessories[i])

## Suit le carrousel plutôt que de le piloter : la page affichée change en
## réponse au drag/flick/bouton/tap-sur-voisine (voir PagedCarousel), et
## c'est CE signal, une fois l'accroche stabilisée, qui met à jour la
## sélection — couvre uniformément tous les chemins de navigation.
func _on_carousel_page_changed(index: int) -> void:
	if index < 0 or index >= _owned_accessories.size():
		return
	_selected_accessory_id = _owned_accessories[index].id
	_update_price_and_actions()

func _on_prev_button_pressed() -> void:
	carousel.go_to_previous()

func _on_next_button_pressed() -> void:
	carousel.go_to_next()

## Le bouton Vendre affiche directement la valeur (icône + nombre, voir
## CompositionPopup.tscn) plutôt qu'un simple texte "Vendre" — plus dense
## d'information, pas besoin d'une ligne "Valeur estimée" séparée.
func _update_price_and_actions() -> void:
	var ids := _selected_variety_ids()
	var bonus := AccessoryService.bonus_multiplier_for(_selected_accessory_id)
	var value := BouquetService.compute_value(ids, bonus)
	# Remise à un client : le montant affiché inclut la prime de quête, versée
	# en plus du prix de vente (voir QuestService.complete_quest).
	var quest := QuestService.get_active_quest()
	if QuestService.matches(quest, ids, _selected_accessory_id):
		value += float(quest["reward_gold"])
	price_label.text = "[center]%d/%d sélectionné(s)[/center]" % [ids.size(), BouquetService.MAX_ITEMS]
	sell_button.text = str(int(round(value)))
	sell_button.disabled = ids.size() < BouquetService.MIN_ITEMS

## Bouton unique et "intelligent" : remet à un client si la composition matche
## la quête active (prix de vente normal + prime de quête, voir
## QuestService.complete_quest), sinon vend au marché (prix courant ×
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
		# Rafraîchit tout de suite (pas seulement au prochain changement
		# d'onglet, voir main.gd::_show_tab) : une vente est le seul moyen de
		# franchir les seuils d'or du tutoriel pendant les paliers 1-3, le
		# joueur ne doit pas avoir à changer d'onglet pour voir le Marché se
		# débloquer dans la barre de nav.
		TutorialService.refresh()
		close()
