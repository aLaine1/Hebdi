class_name CategoryDef
extends Resource

enum PlantKind { FLOWER, TREE, VEGETABLE }
enum CyclePeriod { WEEK, MONTH }

@export var id: String = ""
@export var display_name: String = ""
## Phrase courte affichée en haut du Jardin, au-dessus de la parcelle : rappelle
## quelle habitude fait grandir CETTE plante précisément (aucune parcelle ne
## dit sinon explicitement à quelle catégorie elle correspond).
@export var garden_prompt: String = ""
@export var plant_kind: PlantKind = PlantKind.FLOWER
## Durée d'un cycle de plante : une semaine pour fleurs/légumes, un mois pour
## les arbres (doc 4.1 : "1 par mois, plus lent... 1 session par semaine").
## L'unité d'arrosage suit : jour pour un cycle WEEK, semaine pour un cycle MONTH.
@export var cycle_period: CyclePeriod = CyclePeriod.WEEK
## Rythme hebdo attendu — sert uniquement au heatmap (doc section 5), pas à
## la pousse de la plante.
@export var target_frequency: int = 1
## Nombre de stades de pousse pour CETTE catégorie (3 pour les fleurs, 2 pour les
## fruits, 4 pour les arbres — 1 stade par semaine pour l'arbre). Les arrosages
## au-delà de ce cap donnent de l'engrais, qui dore les pastilles de pousse.
@export var max_stage: int = 3
@export var icon: Texture2D

## Préfixe de dossier sous assets/sprites/ pour ce plant_kind (voir
## SpriteLibrary.discover_variety_ids) — un seul PlantKind par catégorie dans
## Hebdi (Sport→fleurs, Activité→fruits/légumes, Leçon→arbres), donc la
## correspondance est fixe plutôt qu'un champ de plus à remplir par catégorie.
func sprite_prefix() -> String:
	match plant_kind:
		PlantKind.FLOWER:
			return "flower"
		PlantKind.TREE:
			return "tree"
		PlantKind.VEGETABLE:
			return "vegetable"
	return ""
