class_name QuestDef
extends Resource

## Demande ponctuelle d'un client (design v3 §7, sans PNJ nommé pour cette
## itération) : un bouquet/panier composé (Phase 3) qui matche ces critères
## rapporte la récompense. Peut être une Resource authored ou générée à la
## volée par QuestService (Phase 6) — les deux usages partagent ces champs.

@export var id: String = ""
@export var category_id: String = ""
## Nombre minimum de variétés distinctes dans le bouquet/panier proposé.
@export var min_distinct_varieties: int = 1
## Tag d'accessoire requis (voir AccessoryDef.tag) — "" = aucune exigence d'accessoire.
@export var required_accessory_tag: String = ""
@export var reward_gold: int = 0
