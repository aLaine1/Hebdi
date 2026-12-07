extends Node

## Quêtes clients (design v3 §7, sans PNJ nommé pour cette itération — hors
## scope explicite). UNE SEULE quête active à la fois (pas une par catégorie) :
## un bouquet/panier composé (BouquetService) qui matche ses critères est remis
## au client : il est payé au prix de vente normal (exactement comme au
## marché, voir BouquetService.sell_bouquet) PLUS une prime fixe en Pièces
## d'or (`reward_gold`) + progression vers les succès liés aux quêtes
## (Phase 9). La quête est donc toujours un bonus, jamais une perte par
## rapport à une vente au marché d'un lot de grande valeur. Elle ne disparaît/n'expire jamais tant qu'elle n'est pas
## complétée (à l'opposé du petit boulot quotidien, voir OddJobService, qui lui
## tourne toutes les 24h que le joueur y touche ou non) : une seule fois
## renouvelée, immédiatement après complétion.
##
## Les 3 premières quêtes suivant la quête d'introduction (voir
## start_tutorial_intro_quest) sont scriptées comme un mini-tutoriel plutôt
## que tirées au hasard — chacune introduit une mécanique précise dans
## l'ordre où le joueur en a besoin (voir TUTORIAL_QUESTS). Au-delà, génération
## aléatoire comme avant.
##
## Une 1ʳᵉ étape "vendre un panier sans contrainte" existait ici à l'origine,
## mais l'onboarding progressif global (TutorialService) enseigne déjà
## composer+vendre AVANT même que le marque-page de quête ne se débloque (et
## la quête d'introduction elle-même exige déjà une vraie vente) — elle
## n'apprenait donc plus rien de neuf à ce stade et a été retirée.

## [POINT OUVERT] Contenu/barème non calibré (design v3 §13) — à ajuster
## librement. Chaque quête introduit UNE mécanique, portée par un court énoncé
## "client" ("flavor") affiché tel quel par quest_popup.gd plutôt qu'une liste
## de critères techniques — voir _describe_quest côté popup pour la génération
## aléatoire au-delà, qui n'a pas de texte fixe à afficher.
##  0. Vendre un bouquet avec le Ruban rouge -> les accessoires.
##  1. Vendre un panier avec 3 variétés distinctes -> le bonus de diversité.
##  2. Vendre un bouquet d'une valeur minimale -> viser une composition riche.
const TUTORIAL_QUESTS: Array[Dictionary] = [
	{"category_id": "sport", "min_distinct_varieties": 1, "required_accessory_tag": "ruban_rouge", "min_value_gold": 0.0, "reward_gold": 20,
		"flavor": "Une cliente cherche un bouquet à offrir, noué d'un ruban rouge — rien de plus élégant pour une occasion spéciale."},
	{"category_id": "activity", "min_distinct_varieties": 3, "required_accessory_tag": "", "min_value_gold": 0.0, "reward_gold": 30,
		"flavor": "Ce client-ci aime la diversité : il veut un panier composé d'au moins 3 légumes différents."},
	{"category_id": "sport", "min_distinct_varieties": 1, "required_accessory_tag": "", "min_value_gold": 80.0, "reward_gold": 40,
		"flavor": "Ta dernière cliente dépense sans compter. Elle se demande bien quel genre de bouquet elle pourrait obtenir pour 80 pièces d'or..."},
]

## Catégories éligibles à la génération aléatoire (au-delà du tutoriel) :
## jamais "lesson" (arbres) — l'Atelier ne propose de composition que pour
## Sport (bouquet) et Activité (panier), voir composition_popup.gd ; une quête
## d'arbres serait impossible à remplir depuis l'interface actuelle.
const _RANDOM_CATEGORY_IDS: Array[String] = ["sport", "activity"]

## [POINT OUVERT] Barème de récompense non calibré (design v3 §13) — valeurs
## ci-dessous à ajuster librement. Prime versée EN PLUS du prix de vente du
## lot (voir complete_quest), d'où des montants modestes.
const _BASE_REWARD_GOLD := 10
const _REWARD_GOLD_PER_DISTINCT_VARIETY := 8

func get_active_quest() -> Dictionary:
	return SaveManager.data["quests"]["active"]

## Garantit une quête active : renvoie celle en cours si elle existe déjà,
## sinon en génère et enregistre une nouvelle.
func ensure_active_quest() -> Dictionary:
	var existing := get_active_quest()
	if not existing.is_empty():
		return existing
	var quest := generate_quest()
	SaveManager.data["quests"]["active"] = quest
	SaveManager.save_data()
	return quest

## Mode développeur : remplace la quête active par une nouvelle, sans attendre
## une complétion réelle — utile pour tester différents critères générés sans
## passer par tout le flux de composition. Ne touche pas tutorial_index : rejoue
## la même étape du tutoriel (ou retire toujours au hasard, une fois dedans).
func dev_force_new_quest() -> void:
	SaveManager.data["quests"]["active"] = {}
	ensure_active_quest()

## Quête d'introduction de l'onboarding progressif (TutorialService, palier
## STAGE_QUESTS_UNLOCKED) : appelée une seule fois, quand la graine peu commune
## achetée pendant le tutoriel finit par pousser. Écrite à la main plutôt que
## tirée de TUTORIAL_QUESTS/generate_quest() — assignée directement à
## `active` SANS `is_tutorial_step` (voir generate_quest/complete_quest) : sa
## complétion ne fait donc jamais avancer `tutorial_index`, sans quoi elle
## "consommait" silencieusement la place de TUTORIAL_QUESTS[0] sans jamais
## l'avoir montrée.
func start_tutorial_intro_quest(category_id: String) -> void:
	SaveManager.data["quests"]["active"] = {
		"id": "quest_tutorial_intro_%d" % Time.get_ticks_usec(),
		"category_id": category_id,
		"min_distinct_varieties": 3,
		"required_accessory_tag": "",
		"min_value_gold": 0.0,
		"require_uncommon_variety": true,
		"reward_gold": 25,
		"flavor": "Tu trouveras ici les requêtes de tes clients. Le client d'aujourd'hui aimerait un bouquet ou un panier composé de 3 variétés différentes, dont au moins une peu commune.",
	}
	SaveManager.save_data()

## La prochaine quête du parcours : une des 3 étapes scriptées du tutoriel
## (dans l'ordre, une seule fois chacune) tant que tutorial_index n'a pas
## dépassé TUTORIAL_QUESTS, puis génération aléatoire indéfiniment.
## `is_tutorial_step` marque les quêtes qui viennent réellement de
## TUTORIAL_QUESTS — seul complete_quest() le lit, pour savoir si
## tutorial_index doit avancer (voir son commentaire).
func generate_quest() -> Dictionary:
	var index: int = int(SaveManager.data["quests"]["tutorial_index"])
	var quest: Dictionary
	if index < TUTORIAL_QUESTS.size():
		quest = TUTORIAL_QUESTS[index].duplicate()
		quest["is_tutorial_step"] = true
	else:
		quest = _generate_random_quest()
	quest["id"] = "quest_%d" % Time.get_ticks_usec()
	return quest

## Génère une demande aléatoire : catégorie (sport/activité seulement, voir
## _RANDOM_CATEGORY_IDS), nombre de variétés distinctes exigées (borné par le
## nombre de variétés réellement disponibles dans la catégorie, jamais un
## objectif impossible à atteindre) et, une chance sur deux, un tag d'accessoire
## requis parmi les accessoires achetables DE CETTE CATÉGORIE (voir
## ContentDB.get_accessories_for_category, filtré sur is_default — jamais
## ContentDB.get_purchasable_accessories() toutes catégories confondues : une
## quête "panier" exigeant un accessoire de bouquet serait tout simplement
## impossible à satisfaire, ce carrousel n'apparaît jamais dans CompositionPopup
## pour cette catégorie) — pas forcément déjà acheté, pour donner une raison
## d'aller l'acheter (design v3 §6). Pas de critère de valeur minimale
## au-delà du tutoriel (réservé à la quête scriptée #3) : le hasard porte
## uniquement sur diversité/accessoire.
func _generate_random_quest() -> Dictionary:
	var category_id: String = _RANDOM_CATEGORY_IDS[randi() % _RANDOM_CATEGORY_IDS.size()]
	var variety_count: int = ContentDB.variety_database.get_by_category(category_id).size()
	var max_distinct: int = clampi(variety_count, 1, BouquetService.MAX_ITEMS)
	var min_distinct_varieties: int = randi_range(1, max_distinct)

	var required_accessory_tag := ""
	var accessories: Array = ContentDB.get_accessories_for_category(category_id).filter(
		func(a: AccessoryDef) -> bool: return not a.is_default
	)
	if not accessories.is_empty() and randi() % 2 == 0:
		var accessory: AccessoryDef = accessories[randi() % accessories.size()]
		required_accessory_tag = accessory.tag

	return {
		"category_id": category_id,
		"min_distinct_varieties": min_distinct_varieties,
		"required_accessory_tag": required_accessory_tag,
		"min_value_gold": 0.0,
		"reward_gold": _BASE_REWARD_GOLD + _REWARD_GOLD_PER_DISTINCT_VARIETY * min_distinct_varieties,
	}

## true si la composition (+ accessoire optionnel) satisfait les critères de
## quest : même catégorie, assez de variétés distinctes, valeur de vente
## minimale si exigée, et — si exigé — un accessoire du bon tag effectivement
## possédé (pas seulement connu de ContentDB, sans quoi on pourrait "tricher"
## avec un id jamais acheté).
func matches(quest: Dictionary, variety_ids: Array, accessory_id: String = "") -> bool:
	if quest.is_empty() or not BouquetService.is_valid_composition(variety_ids):
		return false
	var variety: PlantVarietyDef = ContentDB.get_variety(variety_ids[0])
	if variety.category_id != quest["category_id"]:
		return false

	var distinct: Dictionary = {}
	for variety_id in variety_ids:
		distinct[variety_id] = true
	if distinct.size() < int(quest["min_distinct_varieties"]):
		return false

	var required_tag: String = quest["required_accessory_tag"]
	if not required_tag.is_empty():
		if not AccessoryService.is_owned(accessory_id):
			return false
		var accessory: AccessoryDef = ContentDB.get_accessory(accessory_id)
		if accessory == null or accessory.tag != required_tag:
			return false

	var min_value: float = float(quest.get("min_value_gold", 0.0))
	if min_value > 0.0:
		var bonus := AccessoryService.bonus_multiplier_for(accessory_id)
		if BouquetService.compute_value(variety_ids, bonus) < min_value:
			return false

	# Quête d'introduction du tutoriel (voir start_tutorial_intro_quest) :
	# au moins une des variétés composées doit être de rareté peu commune.
	if quest.get("require_uncommon_variety", false):
		var has_uncommon := false
		for variety_id in distinct.keys():
			var v: PlantVarietyDef = ContentDB.get_variety(variety_id)
			if v != null and v.rarity == PlantVarietyDef.Rarity.UNCOMMON:
				has_uncommon = true
				break
		if not has_uncommon:
			return false

	return true

## Remet la composition au client si elle matche la quête active : la vend
## exactement comme au marché via BouquetService.sell_bouquet (retrait tout ou
## rien de l'InventoryService, prix de vente normal × diversité × accessoire,
## décompte d'une utilisation de l'accessoire porté — design v4 §7 — et stats
## de vente), PUIS crédite en plus la prime fixe de la quête (`reward_gold`),
## archive la quête dans "completed" (historique complet, jamais purgé — sert
## à AchievementService.QUESTS_COMPLETED), avance tutorial_index UNIQUEMENT si
## la quête complétée vient réellement de TUTORIAL_QUESTS (voir
## is_tutorial_step sur generate_quest — la quête d'introduction du tutoriel
## global, start_tutorial_intro_quest, n'en fait jamais partie), puis génère
## aussitôt une nouvelle quête.
func complete_quest(variety_ids: Array, accessory_id: String = "") -> bool:
	if not BouquetService.is_valid_composition(variety_ids):
		return false
	var quest := get_active_quest()
	if not matches(quest, variety_ids, accessory_id):
		return false
	var bonus := AccessoryService.bonus_multiplier_for(accessory_id)
	if not BouquetService.sell_bouquet(variety_ids, bonus, accessory_id):
		return false

	SaveManager.add_gold(int(quest["reward_gold"]))
	SaveManager.data["quests"]["completed"].append(quest)
	if quest.get("is_tutorial_step", false):
		SaveManager.data["quests"]["tutorial_index"] = int(SaveManager.data["quests"]["tutorial_index"]) + 1
	SaveManager.data["quests"]["active"] = {}
	SaveManager.save_data()
	AchievementService.check_all()
	ensure_active_quest()
	return true
