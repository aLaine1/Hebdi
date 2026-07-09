class_name CategoryDef
extends Resource

enum PlantKind { FLOWER, TREE, VEGETABLE }
enum CyclePeriod { WEEK, MONTH }

@export var id: String = ""
@export var display_name: String = ""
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
## au-delà de ce cap donnent de l'engrais.
@export var max_stage: int = 3
## Affiche l'engrais comme un "stade secret" : une pastille dédiée, EN PLUS des
## pastilles de croissance, qui ne s'illumine (en doré) qu'une fois la plante
## fertilisée. Ex : les fruits (2 stades de pousse + 1 secret 3/2). Les autres
## catégories dorent simplement leurs pastilles de croissance existantes.
@export var show_fertilizer_dot: bool = false
@export var icon: Texture2D
