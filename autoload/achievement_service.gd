extends Node

## Succès/titres (design v3 §10, remplace la notion de badge) : purement
## vitrine, jamais dépensés, jamais perdus — s'accumulent au fil des
## accomplissements plutôt que de circuler comme une monnaie. check_all()
## évalue chaque AchievementDef authored contre l'état courant et débloque
## ceux dont le seuil est franchi ; appelé après chaque événement pertinent
## (récolte, vente, quête, petit boulot, rollover de cycle...).

func is_unlocked(achievement_id: String) -> bool:
	return SaveManager.data["achievements"].has(achievement_id)

func get_unlocked() -> Dictionary:
	return SaveManager.data["achievements"].duplicate()

## Idempotent : ne redéverrouille jamais un succès déjà acquis, ne retire
## jamais rien. Peu coûteux (une douzaine d'entrées authored) — appelable
## librement après toute mutation qui pourrait faire franchir un seuil plutôt
## que d'essayer de cibler précisément quel type a bougé.
func check_all() -> void:
	var unlocked_any := false
	for achievement: AchievementDef in ContentDB.get_achievements():
		if is_unlocked(achievement.id):
			continue
		if _progress(achievement) >= achievement.threshold:
			SaveManager.data["achievements"][achievement.id] = IsoWeek.today_date_string()
			unlocked_any = true
			EventBus.achievement_unlocked.emit(achievement.id)
	if unlocked_any:
		SaveManager.save_data()

func _progress(achievement: AchievementDef) -> int:
	match achievement.trigger:
		AchievementDef.Trigger.HARVEST_COUNT:
			return int(SaveManager.data["stats"]["total_harvests"])
		AchievementDef.Trigger.SENIORITY_DAYS:
			return _days_since_first_launch()
		AchievementDef.Trigger.GOLD_MILESTONE:
			return int(SaveManager.data["stats"]["total_gold_earned"])
		AchievementDef.Trigger.SPECIFIC_SALE:
			return int(SaveManager.data["stats"]["max_bouquet_diversity_sold"])
		AchievementDef.Trigger.HERBARIUM_COMPLETION:
			return _herbarium_completion_percent()
		AchievementDef.Trigger.QUESTS_COMPLETED:
			return SaveManager.data["quests"]["completed"].size()
	return 0

func _days_since_first_launch() -> int:
	var first_launch: String = SaveManager.data["stats"]["first_launch_date"]
	if first_launch.is_empty():
		return 0
	return IsoWeek.days_between(first_launch, IsoWeek.today_date_string())

## Pourcentage entier de l'Herbier complété, toutes catégories confondues
## (design v3 §10 : "complétion de l'Herbier (paliers de %)", pas de
## distinction par catégorie).
func _herbarium_completion_percent() -> int:
	var total: int = ContentDB.variety_database.varieties.size() if ContentDB.variety_database else 0
	if total == 0:
		return 0
	var completed: int = SaveManager.data["herbarium"].filter(
		func(entry: Dictionary) -> bool: return entry["status"] == "complete"
	).size()
	return int(floor(float(completed) * 100.0 / float(total)))
