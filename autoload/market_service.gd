extends Node

## Marché simulé "météo" (design v3 §3) : chaque variété a un prix de base
## selon sa rareté (PlantVarietyDef.rarity, Phase 0), qui fluctue chaque
## semaine ISO de ±20 % — tiré indépendamment de tout historique ou action du
## joueur, pour éviter l'anxiété du "je dois vendre avant que ça baisse" et
## les stratégies d'achat/revente en boucle.
##
## [POINT OUVERT] Prix de base par rareté non calibrés côté contenu (design v3
## §13) — valeurs ci-dessous à ajuster librement, seul le barème de variation
## (±20 %) est validé.
const _BASE_PRICE_BY_RARITY := {
	PlantVarietyDef.Rarity.COMMON: 10.0,
	PlantVarietyDef.Rarity.UNCOMMON: 20.0,
	PlantVarietyDef.Rarity.RARE: 40.0,
	PlantVarietyDef.Rarity.LEGENDARY: 80.0,
}

## Prix de base pour une variété, avant fluctuation hebdomadaire.
func base_price(variety_id: String) -> float:
	var variety: PlantVarietyDef = ContentDB.get_variety(variety_id)
	var rarity: PlantVarietyDef.Rarity = variety.rarity if variety else PlantVarietyDef.Rarity.COMMON
	return _BASE_PRICE_BY_RARITY.get(rarity, _BASE_PRICE_BY_RARITY[PlantVarietyDef.Rarity.COMMON])

## Prix courant, figé pour la semaine ISO en cours (voir _ensure_current_week_prices).
## Vérifie/recalcule paresseusement au lieu de s'accrocher à un rollover actif :
## le marché est global (pas par catégorie comme HabitService), une simple
## comparaison de week_id à chaque lecture suffit à ne recalculer qu'une fois
## par semaine, jamais à chaque ouverture d'app.
func get_current_price(variety_id: String) -> float:
	_ensure_current_week_prices()
	var market: Dictionary = SaveManager.data["market"]
	if market["prices"].has(variety_id):
		return market["prices"][variety_id]
	# Variété apparue après le calcul hebdo (nouveau dossier de sprites déposé
	# en cours de semaine, cf. SpriteLibrary) : on la fige immédiatement pour
	# le reste de la semaine plutôt que de la laisser hors marché.
	var price := _compute_price(market["week_id"], variety_id)
	market["prices"][variety_id] = price
	SaveManager.save_data()
	return price

## Vend quantity exemplaires au prix courant : retire de l'InventoryService,
## crédite l'or. Ne vend jamais rien acheté en boutique (accessoires, déco) —
## règle anti-abus (design v3 §3) appliquée structurellement : ces items ne
## transitent jamais par InventoryService (stock des plantes récoltées), donc
## rien à filtrer ici.
func sell(variety_id: String, quantity: int = 1) -> bool:
	if quantity <= 0:
		return false
	if not InventoryService.remove_item(variety_id, quantity):
		return false
	var total: int = int(round(get_current_price(variety_id) * quantity))
	SaveManager.add_gold(total)
	SaveManager.save_data()
	AchievementService.check_all()
	return true

## Mode développeur : force un nouveau tirage de prix sans attendre un vrai
## changement de semaine réel — bumpe le sel de seed (voir _price_factor) et
## force le recalcul, plutôt que de dépendre d'AdvanceWeekButton (Settings)
## qui avancerait aussi tout le reste (cycles, quêtes, graines).
var _dev_seed_salt: int = 0

func dev_force_new_prices() -> void:
	_dev_seed_salt += 1
	SaveManager.data["market"]["prices"] = {}
	_ensure_current_week_prices()

func _ensure_current_week_prices() -> void:
	var market: Dictionary = SaveManager.data["market"]
	var current_week := IsoWeek.current_week_id()
	if market["week_id"] == current_week and not market["prices"].is_empty():
		return
	market["week_id"] = current_week
	market["prices"] = {}
	for variety: PlantVarietyDef in ContentDB.variety_database.varieties:
		market["prices"][variety.id] = _compute_price(current_week, variety.id)
	SaveManager.save_data()

func _compute_price(week_id: String, variety_id: String) -> float:
	return base_price(variety_id) * _price_factor(week_id, variety_id)

## Facteur borné [0.8, 1.2], déterministe pour un couple (semaine, variété) :
## seedé par un hash du couple plutôt que par un RNG partagé, pour ne dépendre
## d'aucun ordre de tirage ni d'état persistant au-delà du week_id déjà
## sauvegardé (voir doc de tête : "tiré indépendamment de tout historique").
## _dev_seed_salt reste à 0 hors mode développeur (voir dev_force_new_prices) :
## le comportement normal (déterministe par semaine) est inchangé.
func _price_factor(week_id: String, variety_id: String) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%s:%d" % [week_id, variety_id, _dev_seed_salt])
	return rng.randf_range(0.8, 1.2)
