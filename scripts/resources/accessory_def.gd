class_name AccessoryDef
extends Resource

## Accessoire de personnalisation (ruban/fil pour un bouquet, panier/cagette
## pour un panier — design v3 §6, révisé pour 2 familles scindées par
## catégorie plutôt qu'une liste plate). Rattaché à un bouquet/panier
## (Phase 3) pour un bonus de valeur de vente et pour répondre aux exigences
## des quêtes client (§7) — non revendable une fois acheté (règle anti-abus,
## design v3 §3).

@export var id: String = ""
@export var display_name: String = ""
@export var cost_gold: int = 0
## Bonus multiplicatif cumulé avec le multiplicateur de diversité (design v3
## §4/§6) — volontairement borné pour rester modéré, jamais la stratégie
## dominante face à la diversité de récolte. 1.0 (neutre) pour l'accessoire
## par défaut de chaque catégorie (voir is_default) — un export_range n'est
## qu'un indice éditeur, pas une contrainte au chargement d'un .tres.
@export_range(1.0, 1.30, 0.01) var bonus_multiplier: float = 1.10
## Tag libre (couleur/type) utilisé pour matcher les critères de quête client
## (ex. "ruban_rouge") — pas d'enum fermé, les quêtes le comparent en texte.
@export var tag: String = ""
## category_id de la composition à laquelle cet accessoire s'applique
## ("sport" -> bouquet, "activity" -> panier) — même convention que
## PlantVarietyDef.category_id, voir ContentDB.get_accessories_for_category.
@export var category_id: String = ""
## true pour l'unique accessoire "de base" de chaque catégorie (cordon blanc/
## sac en papier) : possédé sans achat, en quantité illimitée, et sélectionné
## par défaut à l'ouverture de CompositionPopup — voir
## AccessoryService.is_owned et ContentDB.get_default_accessory.
@export var is_default: bool = false
## Couleur du repli procédural (AccessoryPlaceholder) — choisie pour évoquer
## l'accessoire réel (blanc cassé, rouge, doré...) plutôt qu'une palette
## générique par catégorie. Reste utilisée tant que `sprite` est vide, pour
## qu'un accessoire ajouté sans sprite reste lisible plutôt qu'invisible.
@export var swatch_color: Color = Color.WHITE
## Vrai sprite (assets/sprites/Accessories/) : prioritaire sur le rendu
## procédural quand renseigné, voir AccessoryPlaceholder._draw().
@export var sprite: Texture2D = null
