extends Node

## Charge le contenu "authored" (catégories, variétés, récompenses, badges)
## une fois au démarrage et l'expose en lecture au reste du jeu.
##
## Chemins listés en dur plutôt que scannés via DirAccess.list_dir_begin() :
## le scan de dossier ne fonctionne pas de façon fiable sur un build exporté
## (testé sur Android : renvoie une liste vide, `categories` reste vide et
## tout ce qui en dépend plante silencieusement).

## Ordre d'affichage voulu partout (parcelles, onglets Herbier, colonnes Suivi) :
## Sport, Activité, Leçon. Les parcelles du Jardin suivent le même ordre dans
## Garden.tscn.
const CATEGORY_PATHS: Array[String] = [
	"res://data/categories/sport.tres",
	"res://data/categories/activity.tres",
	"res://data/categories/lesson.tres",
]
const VARIETY_DATABASE_PATH := "res://data/varieties_database.tres"
const REWARD_PATHS: Array[String] = [
	"res://data/rewards/petit_plaisir.tres",
	"res://data/rewards/moyen_plaisir.tres",
	"res://data/rewards/grand_plaisir.tres",
]
const BADGE_PATHS: Array[String] = [
	"res://data/badges/bouquet.tres",
	"res://data/badges/panier.tres",
	"res://data/badges/verger.tres",
]

var categories: Dictionary = {}   # id -> CategoryDef
var variety_database: VarietyDatabase
var rewards: Dictionary = {}      # id -> RewardDef
var badges: Dictionary = {}       # id -> BadgeDef

func _ready() -> void:
	for path in CATEGORY_PATHS:
		var def: CategoryDef = load(path)
		categories[def.id] = def

	variety_database = load(VARIETY_DATABASE_PATH) if ResourceLoader.exists(VARIETY_DATABASE_PATH) else VarietyDatabase.new()

	for path in REWARD_PATHS:
		var def: RewardDef = load(path)
		rewards[def.id] = def

	for path in BADGE_PATHS:
		var def: BadgeDef = load(path)
		badges[def.id] = def

func get_category(id: String) -> CategoryDef:
	return categories.get(id)

func get_variety(id: String) -> PlantVarietyDef:
	return variety_database.get_by_id(id) if variety_database else null

func get_uncompleted_varieties(category_id: String, obtained_ids: Array) -> Array[PlantVarietyDef]:
	if variety_database == null:
		return []
	return variety_database.get_by_category(category_id).filter(
		func(v: PlantVarietyDef) -> bool: return not obtained_ids.has(v.id)
	)

func get_rewards() -> Array:
	return rewards.values()

func get_badge(id: String) -> BadgeDef:
	return badges.get(id)

func get_badge_for_category(category_id: String) -> BadgeDef:
	for badge in badges.values():
		if badge.category_id == category_id:
			return badge
	return null
