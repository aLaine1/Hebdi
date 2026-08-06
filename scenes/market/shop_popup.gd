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
	PlantVarietyDef.Rarity.UNCOMMON, PlantVarietyDef.Rarity.RARE, PlantVarietyDef.Rarity.LEGENDARY,
]

## L'onglet Graines groupe par TYPE de plante (Fleurs/Légumes, cf.
## CategoryDef.plant_kind) plutôt que par catégorie d'habitude (Sport/
## Activité) — le joueur choisit "quelle rareté de fleur", pas "pour quelle
## habitude". Leçon (Arbres) n'a volontairement pas de graines en boutique
## (design v3 §4 ne prévoit pas d'équivalent bouquet/panier pour les arbres,
## cf. atelier.gd/COMPOSITION_TITLES). Accord grammatical au pluriel écrit à
## la main par palier plutôt que déduit d'un genre générique (2 catégories
## seulement, pas besoin d'un système d'accord générique).
const SEED_ROW_LABELS := {
	"sport": {
		PlantVarietyDef.Rarity.UNCOMMON: "Fleurs peu communes",
		PlantVarietyDef.Rarity.RARE: "Fleurs rares",
		PlantVarietyDef.Rarity.LEGENDARY: "Fleurs légendaires",
	},
	"activity": {
		PlantVarietyDef.Rarity.UNCOMMON: "Légumes peu communs",
		PlantVarietyDef.Rarity.RARE: "Légumes rares",
		PlantVarietyDef.Rarity.LEGENDARY: "Légumes légendaires",
	},
}
const SEED_TYPE_LABELS := {
	"sport": "Fleurs",
	"activity": "Légumes",
}
## Ombre de texte par palier, pour repérer la rareté d'un coup d'œil en plus
## du mot — voir Palette.RARITY_SHADOW_*. Légendaire reprend Palette.GOLD.
const SEED_RARITY_SHADOW := {
	PlantVarietyDef.Rarity.UNCOMMON: Palette.RARITY_SHADOW_UNCOMMON,
	PlantVarietyDef.Rarity.RARE: Palette.RARITY_SHADOW_RARE,
	PlantVarietyDef.Rarity.LEGENDARY: Palette.GOLD,
}

const GOLD_COIN_TEXTURE := preload("res://assets/sprites/GoldCoin.png")

@onready var title_label: Label = $Card/VBox/Header/Title
@onready var gold_counter: GoldCounter = $Card/VBox/Footer/CenterContainer/GoldCounter
@onready var content: VBoxContainer = $Card/VBox/Scroll/Content

var _kind: String = ""

func open(kind: String) -> void:
	_kind = kind
	title_label.text = KIND_TITLES.get(kind, "")
	visible = true
	_refresh()

func close() -> void:
	visible = false

## Ferme au relâchement : voir le commentaire équivalent dans
## composition_popup.gd (ce popup vit aussi au niveau de Main, par-dessus la
## NavBar).
func _on_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close()

func _on_close_button_pressed() -> void:
	close()

func _refresh() -> void:
	gold_counter.refresh()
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
	var first_category := true
	for category_id in SEED_ROW_LABELS.keys():
		if not first_category:
			content.add_child(HSeparator.new())
		first_category = false
		if SeedShopService.is_locked(category_id):
			_add_row_label("%s — graine en attente de plantation" % SEED_TYPE_LABELS[category_id])
			continue
		for rarity in SEED_RARITIES:
			if not SeedShopService.has_seeds_available(category_id, rarity):
				continue
			var cost := SeedShopService.cost_for(rarity)
			var can_afford: bool = SaveManager.data["gold_currency"] >= cost
			var label: String = SEED_ROW_LABELS[category_id][rarity]
			var shadow_color: Color = SEED_RARITY_SHADOW.get(rarity, Color(0, 0, 0, 0))
			var button := _add_action_row(label, not can_afford, cost, "", shadow_color)
			button.pressed.connect(_on_buy_seed.bind(category_id, rarity))

func _on_buy_seed(category_id: String, rarity: PlantVarietyDef.Rarity) -> void:
	if SeedShopService.buy_seed(category_id, rarity):
		TutorialService.on_seed_purchased(category_id, rarity)
		_refresh()

## --- Accessoires ---

## Groupé par famille (rubans/fils de bouquet -> "sport", paniers/cagettes ->
## "activity", voir AccessoryDef.category_id), même schéma de séparateur que
## _build_seeds(). L'accessoire par défaut de chaque catégorie (cordon_blanc/
## sac_papier, is_default) n'apparaît pas ici : il n'a jamais été "acheté" et
## n'a rien à proposer (déjà possédé, gratuit, illimité) — seules les
## alternatives achetables ont leur place au Marché.
## Repris du libellé de la carte Atelier correspondante (voir Atelier.tscn)
## plutôt que le nom de la famille d'accessoires elle-même : le joueur associe
## déjà "Bouquet de fleurs"/"Panier de légumes" à Sport/Activité depuis
## l'Atelier, pas besoin d'un deuxième vocabulaire ("rubans"/"paniers") pour
## la même distinction ici.
const ACCESSORY_GROUP_LABELS := {
	"sport": "Bouquet de fleurs",
	"activity": "Panier de légumes",
}

## Taille d'icône d'accessoire dans une ligne de boutique — plus petite que
## dans le carrousel de CompositionPopup (ACCESSORY_ICON_SIZE=44) : ici elle
## partage la ligne avec un nom et un bouton-prix plutôt que d'être seule au
## centre d'une page de carrousel.
const SHOP_ACCESSORY_ICON_SIZE := Vector2(32, 32)

func _build_accessories() -> void:
	var first_category := true
	for category_id in ACCESSORY_GROUP_LABELS.keys():
		if not first_category:
			content.add_child(HSeparator.new())
		first_category = false
		_add_row_label(ACCESSORY_GROUP_LABELS[category_id], true)
		for accessory: AccessoryDef in ContentDB.get_accessories_for_category(category_id):
			if accessory.is_default:
				continue
			var icon := _build_accessory_icon(accessory)
			if AccessoryService.is_owned(accessory.id):
				_add_owned_row(accessory.display_name, icon)
				continue
			var can_afford: bool = SaveManager.data["gold_currency"] >= accessory.cost_gold
			var button := _add_action_row(accessory.display_name, not can_afford, accessory.cost_gold, "", Color(0, 0, 0, 0), icon)
			button.pressed.connect(_on_buy_accessory.bind(accessory.id))

## Même AccessoryPlaceholder procédural que le carrousel de CompositionPopup
## (scenes/atelier/composition_popup.gd::_build_accessory_page) — pas de
## vrai sprite d'accessoire encore dessiné, voir Design_v5 pour le suivi.
func _build_accessory_icon(accessory: AccessoryDef) -> Control:
	var icon := AccessoryPlaceholder.new()
	icon.custom_minimum_size = SHOP_ACCESSORY_ICON_SIZE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_accessory(accessory)
	return icon

func _on_buy_accessory(accessory_id: String) -> void:
	if AccessoryService.buy_accessory(accessory_id):
		_refresh()

## --- Décorations ---

func _build_decorations() -> void:
	for decoration: DecorationDef in ContentDB.get_decorations():
		if DecorationService.is_owned(decoration.id):
			var equipped := DecorationService.get_equipped(decoration.slot) == decoration.id
			if equipped:
				_add_owned_row(decoration.display_name)
			else:
				var equip_button := _add_action_row(decoration.display_name, false, -1, "Équiper")
				equip_button.pressed.connect(_on_equip_decoration.bind(decoration.id))
			continue
		var can_afford: bool = SaveManager.data["gold_currency"] >= decoration.cost_gold
		var button := _add_action_row(decoration.display_name, not can_afford, decoration.cost_gold)
		button.pressed.connect(_on_buy_decoration.bind(decoration.id))

func _on_equip_decoration(decoration_id: String) -> void:
	DecorationService.equip(decoration_id)
	_refresh()

func _on_buy_decoration(decoration_id: String) -> void:
	if DecorationService.buy_decoration(decoration_id):
		_refresh()

## --- Aides UI ---

## `emphasized` distingue un vrai titre de section (ex. groupes d'accessoires,
## voir ACCESSORY_GROUP_LABELS) d'un simple message de statut (ex. "graine en
## attente de plantation") qui partage la même fonction utilitaire mais ne
## doit pas ressortir visuellement de la même façon.
func _add_row_label(text: String, emphasized: bool = false) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if emphasized:
		label.add_theme_color_override("font_color", Palette.PRIMARY)
		label.add_theme_font_size_override("font_size", 20)
	content.add_child(label)

var _price_button_width: float = -1.0

## Bouton d'action d'une ligne : affiche directement le prix (icône + nombre,
## voir Palette et GOLD_COIN_TEXTURE) plutôt qu'un texte générique "Acheter"
## quand `cost` est fourni — plus dense, on n'a plus besoin de répéter le prix
## dans le label à gauche. Tous les boutons-prix partagent la même largeur
## figée (Palette.price_button_min_width, calculée une fois sur "9999" et mise
## en cache) pour ne pas sauter d'une ligne à l'autre selon la valeur — voir
## SellButton dans composition_popup.gd pour le même traitement. Pour une
## action sans prix (ex. "Équiper"), passer cost = -1 et le texte voulu via
## `action_label` — pas de largeur figée dans ce cas, rien à aligner.
## `label_shadow_color` avec alpha > 0 ajoute une ombre de texte colorée sur
## le label (repère de rareté pour les graines, voir SEED_RARITY_SHADOW) —
## alpha 0 (défaut) = pas d'ombre. `icon`, si fourni (voir
## _build_accessory_icon), se place avant le label — seuls les accessoires en
## ont un pour l'instant.
func _add_action_row(text: String, disabled: bool, cost: int = -1, action_label: String = "", label_shadow_color: Color = Color(0, 0, 0, 0), icon: Control = null) -> Button:
	var row := HBoxContainer.new()
	content.add_child(row)
	if icon:
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# fit_content dimensionne le label sur SON texte, pas sur la hauteur du
	# bouton-prix (plus grand) — sans ce drapeau, HBoxContainer aligne les
	# enfants en haut de la ligne par défaut sur l'axe transverse, ce qui
	# décale visiblement le texte au-dessus du centre du bouton.
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if label_shadow_color.a > 0.0:
		label.add_theme_color_override("font_shadow_color", label_shadow_color)
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 1)
	row.add_child(label)
	var button := Button.new()
	button.theme_type_variation = &"OutlineButton"
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.disabled = disabled
	if cost >= 0:
		button.text = str(cost)
		button.icon = GOLD_COIN_TEXTURE
		button.add_theme_constant_override("icon_max_width", 18)
		if _price_button_width < 0.0:
			_price_button_width = Palette.price_button_min_width(self, GOLD_COIN_TEXTURE, 18)
		button.custom_minimum_size.x = _price_button_width
	else:
		button.text = action_label
	row.add_child(button)
	return button

## Ligne d'un article déjà possédé/équipé (donc plus rien à faire ici) : même
## label et même mise en page que les autres lignes plutôt que de le muter en
## "Nom — possédé", pour que l'œil reconnaisse tout de suite l'article dans la
## liste — seul le bouton passe en contour gris désactivé, valeur remplacée
## par "-" (pas de prix, pas d'icône) à la place du prix.
func _add_owned_row(text: String, icon: Control = null) -> void:
	var button := _add_action_row(text, true, -1, "-", Color(0, 0, 0, 0), icon)
	if _price_button_width < 0.0:
		_price_button_width = Palette.price_button_min_width(self, GOLD_COIN_TEXTURE, 18)
	button.custom_minimum_size.x = _price_button_width
