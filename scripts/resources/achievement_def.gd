class_name AchievementDef
extends Resource

## Succès/titre (design v3 §10) — remplace la notion de badge (ex-monnaie).
## Purement vitrine : s'accumule, jamais dépensé, jamais perdu (principe
## "jamais punitif"). AchievementService (Phase 9) évalue le déclencheur
## correspondant à chaque événement pertinent et compare au seuil.

## Un type par famille d'accomplissement (design v3 §10) : récolte cumulée,
## ancienneté, monnaie possédée (paliers cumulés, pas le solde courant),
## vente spécifique, complétion Herbier (paliers de %), quêtes complétées.
enum Trigger { HARVEST_COUNT, SENIORITY_DAYS, GOLD_MILESTONE, SPECIFIC_SALE, HERBARIUM_COMPLETION, QUESTS_COMPLETED }

@export var id: String = ""
@export var display_name: String = ""
@export var trigger: Trigger = Trigger.HARVEST_COUNT
@export var threshold: int = 1
@export var icon: Texture2D
