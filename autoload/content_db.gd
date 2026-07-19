extends Node

## Charge le contenu "authored" (catégories, variétés, badges, accessoires,
## petits boulots, décorations, succès) une fois au démarrage et l'expose en
## lecture au reste du jeu.
##
## Catégories/récompenses/badges : chemins listés en dur plutôt que scannés via
## DirAccess.list_dir_begin() — le scan de dossier ne fonctionne pas de façon
## fiable sur un build exporté (testé sur Android : renvoie une liste vide,
## `categories` reste vide et tout ce qui en dépend plante silencieusement).
##
## Variétés : pas de manifeste à jour à la main, voir _discover_varieties()
## (sondage par ResourceLoader.exists, fiable sur Android lui — cf. SpriteLibrary).

## Ordre d'affichage voulu partout (parcelles, onglets Herbier, colonnes Suivi) :
## Sport, Activité, Leçon. Les parcelles du Jardin suivent le même ordre dans
## Garden.tscn.
const CATEGORY_PATHS: Array[String] = [
	"res://data/categories/sport.tres",
	"res://data/categories/activity.tres",
	"res://data/categories/lesson.tres",
]
const BADGE_PATHS: Array[String] = [
	"res://data/badges/bouquet.tres",
	"res://data/badges/panier.tres",
	"res://data/badges/verger.tres",
]
## Accessoires de personnalisation (design v3 §6), 2 familles par category_id
## (sport -> rubans/fils de bouquet, activity -> paniers/cagettes) — chacune
## avec un accessoire par défaut (is_default, x1.0 neutre, cordon_blanc/
## sac_papier) en tête de liste, puis les alternatives achetables. Coûts/bonus
## indicatifs, [POINT OUVERT] à calibrer (design v3 §13).
const ACCESSORY_PATHS: Array[String] = [
	"res://data/accessories/cordon_blanc.tres",
	"res://data/accessories/cordon_jute.tres",
	"res://data/accessories/ruban_rose.tres",
	"res://data/accessories/ruban_rouge.tres",
	"res://data/accessories/ruban_bleu.tres",
	"res://data/accessories/cordon_dore.tres",
	"res://data/accessories/ruban_dore.tres",
	"res://data/accessories/sac_papier.tres",
	"res://data/accessories/sac_tissu.tres",
	"res://data/accessories/cagette_plastique.tres",
	"res://data/accessories/cagette_bois.tres",
	"res://data/accessories/panier_osier.tres",
]
## Petits boulots quotidiens (design v3 §8) — indépendants des 3 catégories
## principales, aucun bonus/coût à calibrer ici (juste une petite récompense
## fixe, voir OddJobService).
const ODD_JOB_PATHS: Array[String] = [
	"res://data/odd_jobs/lecture.tres",
	"res://data/odd_jobs/hydratation.tres",
	"res://data/odd_jobs/meditation.tres",
	"res://data/odd_jobs/etirement.tres",
	"res://data/odd_jobs/marche.tres",
]
## Décorations de jardin (design v3 §9) — sink cosmétique pur, sans impact
## gameplay. Coûts indicatifs, [POINT OUVERT] à calibrer (design v3 §13).
const DECORATION_PATHS: Array[String] = [
	"res://data/decorations/cloture_bois.tres",
	"res://data/decorations/cloture_pierre.tres",
	"res://data/decorations/chemin_gravier.tres",
	"res://data/decorations/chemin_dalles.tres",
	"res://data/decorations/theme_printemps.tres",
	"res://data/decorations/theme_automne.tres",
]
## Succès/titres (design v3 §10) — 2-3 paliers par type de déclencheur, voir
## AchievementService pour l'évaluation. Les 3 anciens badges (bouquet/
## panier/verger) ne sont PAS ici : ils sont repris tels quels comme succès
## déjà débloqués lors de la migration de save (SaveManager._migrate_v5_to_v6),
## pas comme du contenu réévalué en continu.
const ACHIEVEMENT_PATHS: Array[String] = [
	"res://data/achievements/recolte_1.tres",
	"res://data/achievements/recolte_10.tres",
	"res://data/achievements/recolte_50.tres",
	"res://data/achievements/anciennete_7j.tres",
	"res://data/achievements/anciennete_30j.tres",
	"res://data/achievements/pecule_100.tres",
	"res://data/achievements/pecule_1000.tres",
	"res://data/achievements/bouquet_complet.tres",
	"res://data/achievements/herbier_50pct.tres",
	"res://data/achievements/herbier_100pct.tres",
	"res://data/achievements/client_1.tres",
	"res://data/achievements/client_20.tres",
]

var categories: Dictionary = {}   # id -> CategoryDef
var variety_database: VarietyDatabase
var badges: Dictionary = {}       # id -> BadgeDef
var accessories: Dictionary = {}  # id -> AccessoryDef
var odd_jobs: Dictionary = {}     # id -> OddJobDef
var decorations: Dictionary = {}  # id -> DecorationDef
var achievements: Dictionary = {} # id -> AchievementDef

func _ready() -> void:
	for path in CATEGORY_PATHS:
		var def: CategoryDef = load(path)
		categories[def.id] = def

	variety_database = _discover_varieties()

	for path in BADGE_PATHS:
		var def: BadgeDef = load(path)
		badges[def.id] = def

	for path in ACCESSORY_PATHS:
		var def: AccessoryDef = load(path)
		accessories[def.id] = def

	for path in ODD_JOB_PATHS:
		var def: OddJobDef = load(path)
		odd_jobs[def.id] = def

	for path in DECORATION_PATHS:
		var def: DecorationDef = load(path)
		decorations[def.id] = def

	for path in ACHIEVEMENT_PATHS:
		var def: AchievementDef = load(path)
		achievements[def.id] = def

## Construit le catalogue de variétés en sondant assets/sprites/ (voir
## SpriteLibrary.discover_variety_ids) plutôt qu'en chargeant un manifeste
## .tres entretenu à la main : déposer un nouveau dossier de sprites (+
## name.txt) suffit à faire apparaître la variété dans le jeu.
func _discover_varieties() -> VarietyDatabase:
	var db := VarietyDatabase.new()
	for category_def: CategoryDef in categories.values():
		var prefix: String = category_def.sprite_prefix()
		if prefix.is_empty():
			continue
		for variety_id in SpriteLibrary.discover_variety_ids(prefix):
			var variety := PlantVarietyDef.new()
			variety.id = variety_id
			variety.category_id = category_def.id
			variety.rarity = PlantVarietyDef.rarity_from_string(SpriteLibrary.get_rarity_string(variety_id))
			db.varieties.append(variety)
	return db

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

func get_badge(id: String) -> BadgeDef:
	return badges.get(id)

func get_badge_for_category(category_id: String) -> BadgeDef:
	for badge in badges.values():
		if badge.category_id == category_id:
			return badge
	return null

func get_accessories() -> Array:
	return accessories.values()

## Accessoires achetables uniquement (hors accessoire par défaut de chaque
## catégorie, is_default) — utilisé là où un id "gratuit et déjà possédé"
## n'a pas de sens (ex. tirage de tag de quête aléatoire, voir
## QuestService._generate_random_quest : exiger un accessoire que le joueur
## a déjà par défaut donnerait une quête triviale).
func get_purchasable_accessories() -> Array:
	return accessories.values().filter(func(a: AccessoryDef) -> bool: return not a.is_default)

func get_accessories_for_category(category_id: String) -> Array:
	return accessories.values().filter(func(a: AccessoryDef) -> bool: return a.category_id == category_id)

## L'unique accessoire is_default de la catégorie (cordon_blanc/sac_papier),
## ou null si aucun n'est authored pour cette catégorie — voir
## CompositionPopup.open() pour la présélection.
func get_default_accessory(category_id: String) -> AccessoryDef:
	for a: AccessoryDef in get_accessories_for_category(category_id):
		if a.is_default:
			return a
	return null

func get_accessory(id: String) -> AccessoryDef:
	return accessories.get(id)

func get_odd_jobs() -> Array:
	return odd_jobs.values()

func get_odd_job(id: String) -> OddJobDef:
	return odd_jobs.get(id)

func get_decorations() -> Array:
	return decorations.values()

func get_decorations_for_slot(slot: DecorationDef.Slot) -> Array:
	return decorations.values().filter(func(d: DecorationDef) -> bool: return d.slot == slot)

func get_decoration(id: String) -> DecorationDef:
	return decorations.get(id)

func get_achievements() -> Array:
	return achievements.values()

func get_achievement(id: String) -> AchievementDef:
	return achievements.get(id)
