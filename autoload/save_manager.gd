extends Node

## Sauvegarde en JSON brut (pas une Resource typée) : un renommage de champ
## dans un script ne doit jamais rendre une sauvegarde existante illisible.

const SAVE_PATH := "user://save.json"
const SCHEMA_VERSION := 9

var data: Dictionary = {}

## Désactivé par les tests (voir tests/) pour rester hermétique : ils manipulent
## `data` en mémoire sans jamais écrire ni écraser le vrai user://save.json.
var _persistence_enabled: bool = true

func _ready() -> void:
	load_data()

func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		data = _default_data()
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	data = _migrate(parsed) if typeof(parsed) == TYPE_DICTIONARY else _default_data()

func save_data() -> void:
	if not _persistence_enabled:
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "\t"))
	file.close()

## Mode développeur : repart d'une sauvegarde vierge.
func reset() -> void:
	data = _default_data()
	save_data()

func _default_data() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"categories": {},
		"herbarium": [],
		"weekly_history": {},
		"badges": {},
		"badge_currency": 0,
		"rewards_redeemed": [],
		"settings": {"reminder_hour": 19, "reminder_minute": 0},
		# Économie du revamp récompenses (design_v3_reward_system.md) — voir
		# docs/reward_revamp_phase0_inspection.md.
		"gold_currency": 0,
		"inventory": {},               # variety_id -> quantité récoltée en stock
		"seed_shop": {},                # category_id -> {"locked": bool, "pending_rarity": int}
		"market": {"week_id": "", "prices": {}},  # prix figés pour la semaine ISO courante
		"quests": {"active": {}, "completed": [], "tutorial_index": 0},
		"achievements": {},             # achievement_id -> date de déblocage (String)
		"owned_accessories": {},        # accessory_id -> utilisations restantes (lot de 5 à l'achat, design v4)
		"odd_jobs": {"day": "", "job_id": "", "completed": false},  # petit boulot du jour (design v3 §8)
		"owned_decorations": [],        # decoration_id[] — jamais vendable, sink cosmétique pur
		"equipped_decorations": {},      # slot (int) -> decoration_id équipé
		"stats": {                       # compteurs vie entière pour AchievementService (design v3 §10)
			"total_harvests": 0,
			"first_launch_date": IsoWeek.today_date_string(),
			"total_gold_earned": 0,
			"max_bouquet_diversity_sold": 0,
		},
		"tutorial": {                    # onboarding progressif (voir TutorialService) — palier 0 = Jardin seul
			"stage": 0,
			"seed_category_id": "",
		},
	}

## Étape par incrément de SCHEMA_VERSION, jamais rétroactive : une save migrée
## une fois ne repasse pas par une étape déjà appliquée à un run précédent.
func _migrate(raw: Dictionary) -> Dictionary:
	var version: int = int(raw.get("schema_version", 1))

	if version < 2:
		_migrate_v1_to_v2(raw)
		version = 2

	if version < 3:
		_migrate_v2_to_v3(raw)
		version = 3

	if version < 4:
		_migrate_v3_to_v4(raw)
		version = 4

	if version < 5:
		_migrate_v4_to_v5(raw)
		version = 5

	if version < 6:
		_migrate_v5_to_v6(raw)
		version = 6

	if version < 7:
		_migrate_v6_to_v7(raw)
		version = 7

	if version < 8:
		_migrate_v7_to_v8(raw)
		version = 8

	if version < 9:
		_migrate_v8_to_v9(raw)
		version = 9

	raw["schema_version"] = version

	# Filet de sécurité, pas un substitut à la migration versionnée ci-dessus :
	# une clé top-level manquante même à la version courante (save corrompue,
	# édition manuelle) ne doit jamais faire planter le jeu.
	for key in _default_data():
		if not raw.has(key):
			raw[key] = _default_data()[key]
	return raw

## V1 -> V2 : ajout de l'économie du revamp récompenses (Pièces d'or,
## inventaire, marché, graines boutique, quêtes, succès). Une save V1 n'a
## aucun de ces champs ; l'herbier et les badges V1 restent intacts tels
## quels (migrés en succès à la Phase 9, pas ici).
func _migrate_v1_to_v2(raw: Dictionary) -> void:
	raw["gold_currency"] = 0
	raw["inventory"] = {}
	raw["seed_shop"] = {}
	raw["market"] = {"week_id": "", "prices": {}}
	raw["quests"] = {"active": [], "completed": []}
	raw["achievements"] = {}

## V2 -> V3 : ajout de l'inventaire d'accessoires (design v3 §6), séparé de
## l'inventaire de plantes (jamais vendable, voir AccessoryService).
func _migrate_v2_to_v3(raw: Dictionary) -> void:
	raw["owned_accessories"] = []

## V3 -> V4 : ajout du petit boulot quotidien (design v3 §8), indépendant des
## 3 catégories principales.
func _migrate_v3_to_v4(raw: Dictionary) -> void:
	raw["odd_jobs"] = {"day": "", "job_id": "", "completed": false}

## V4 -> V5 : ajout des décorations de jardin (design v3 §9), sink cosmétique
## sans impact gameplay.
func _migrate_v4_to_v5(raw: Dictionary) -> void:
	raw["owned_decorations"] = []
	raw["equipped_decorations"] = {}

## V5 -> V6 : ajout des compteurs de succès (design v3 §10) et reversement
## des 3 anciens badges (Bouquet/Panier/Verger, design v2 §7.1) en succès
## équivalents DÉJÀ débloqués, pour ne pas perdre la progression des joueurs
## existants — un badge obtenu au moins une fois (peu importe le nombre de
## fois, les succès ne comptent pas les répétitions) devient un succès
## débloqué du même id. `badges`/`badge_currency` restent en base tels quels,
## en lecture seule côté ancien système, non repris comme monnaie active.
## `total_gold_earned` part du solde actuel comme plancher raisonnable (au
## minimum ce qu'il reste a été gagné) ; `first_launch_date` ne peut pas être
## reconstitué pour une save déjà ancienne, on retient la date de migration
## plutôt que d'inventer une ancienneté.
func _migrate_v5_to_v6(raw: Dictionary) -> void:
	var today := IsoWeek.today_date_string()
	var achievements: Dictionary = raw.get("achievements", {})
	var badges: Dictionary = raw.get("badges", {})
	for badge_id in ["bouquet", "panier", "verger"]:
		if int(badges.get(badge_id, 0)) >= 1 and not achievements.has(badge_id):
			achievements[badge_id] = today
	raw["achievements"] = achievements

	raw["stats"] = {
		"total_harvests": 0,
		"first_launch_date": today,
		"total_gold_earned": int(raw.get("gold_currency", 0)),
		"max_bouquet_diversity_sold": 0,
	}

## V6 -> V7 : les quêtes passent de "une par catégorie, générées aléatoirement"
## à "une seule active à la fois, les 4 premières scriptées comme un
## mini-tutoriel" (voir QuestService.TUTORIAL_QUESTS) — `active` change de
## forme (Array -> Dictionary unique). Les quêtes en cours d'une save existante
## ne correspondent à aucune des deux formes du nouveau système (catégorie
## différente à chaque fois) ; elles sont abandonnées plutôt que traduites —
## perte mineure et non punitive (design v3 : "jamais punitif"), une nouvelle
## quête est immédiatement disponible. `tutorial_index` part à la fin du
## tutoriel (4) pour ces joueurs déjà expérimentés : ils ont déjà appris ces
## mécaniques via l'ancien système, pas besoin de repasser par le tutoriel.
func _migrate_v6_to_v7(raw: Dictionary) -> void:
	raw["quests"] = {
		"active": {},
		"completed": raw.get("quests", {}).get("completed", []),
		"tutorial_index": 4,
	}

## V7 -> V8 : les accessoires passent d'un achat unique permanent à un lot de
## 5 utilisations (design_v4_economy_rebalance.md §1-2) — `owned_accessories`
## change de forme (Array[String] "possédé ou non" -> Dictionary
## accessory_id -> utilisations restantes). Un accessoire déjà possédé sur une
## save existante reçoit un lot neuf de 5 utilisations plutôt que d'être perdu
## ou laissé à 0 (principe "jamais punitif", cohérent avec le reste du
## projet) — le nombre 5 correspond à AccessoryService.LOT_SIZE au moment de
## cette migration, dupliqué ici en dur comme les migrations précédentes
## (ex. _migrate_v5_to_v6) plutôt que référencé depuis un autre autoload.
func _migrate_v7_to_v8(raw: Dictionary) -> void:
	var owned: Array = raw.get("owned_accessories", [])
	var uses: Dictionary = {}
	for accessory_id in owned:
		uses[accessory_id] = 5
	raw["owned_accessories"] = uses

## V8 -> V9 : ajout de l'onboarding progressif (TutorialService) — verrouille
## Atelier/Marché/Journal et le marque-page de quête au tout premier
## lancement, révélés étape par étape (arrosage -> vente -> accessoires ->
## graines -> quêtes). Une save déjà existante a par définition déjà appris
## toutes ces mécaniques : elle reçoit directement le palier final
## (STAGE_QUESTS_UNLOCKED = 4, dupliqué en dur ici comme les migrations
## précédentes plutôt que référencé depuis TutorialService) plutôt que d'être
## re-verrouillée — jamais punitif, même logique que `_migrate_v6_to_v7` pour
## `tutorial_index`.
func _migrate_v8_to_v9(raw: Dictionary) -> void:
	raw["tutorial"] = {"stage": 4, "seed_category_id": ""}

## Crédite amount Pièces d'or ET le compteur vie entière (design v3 §10,
## GOLD_MILESTONE se base sur le cumulé, pas le solde courant) — point de
## passage unique pour tout gain d'or, à utiliser à la place d'une mutation
## directe de gold_currency partout où de l'or est GAGNÉ (pas dépensé : les
## achats continuent de décrémenter gold_currency directement, la dépense ne
## réduit jamais ce qui a été gagné).
func add_gold(amount: int) -> void:
	data["gold_currency"] += amount
	data["stats"]["total_gold_earned"] += amount
