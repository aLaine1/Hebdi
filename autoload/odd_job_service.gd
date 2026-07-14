extends Node

## Petit boulot quotidien (design v3 §8) : une tâche courte proposée par
## jour, indépendante des 3 catégories principales (Sport/Activité/Leçon),
## sans mécanique de croissance associée. Optionnelle, petite récompense en
## Pièces d'or, AUCUNE pénalité si ignorée (principe "jamais punitif") —
## contrairement au Jardin, ignorer un jour n'empêche jamais d'en refaire un
## le lendemain.
##
## [POINT OUVERT] Emplacement UI (écran d'accueil ? onglet dédié ?) non
## tranché par la passation — à clarifier avec le porteur du projet.

## État courant du petit boulot du jour (garantit la fraîcheur d'abord, voir
## _ensure_today) : id, nom affiché, récompense, et si déjà complété.
func get_todays_job() -> Dictionary:
	_ensure_today(IsoWeek.today_date_string())
	var state: Dictionary = SaveManager.data["odd_jobs"]
	var job: OddJobDef = ContentDB.get_odd_job(state["job_id"])
	return {
		"id": state["job_id"],
		"display_name": job.display_name if job else "",
		"reward_gold": job.reward_gold if job else 0,
		"completed": state["completed"],
	}

func is_completed_today() -> bool:
	_ensure_today(IsoWeek.today_date_string())
	return SaveManager.data["odd_jobs"]["completed"]

## Complète le petit boulot du jour : crédite sa récompense une seule fois
## par jour. Refuse (sans rien modifier) si déjà fait aujourd'hui, ou si
## aucun petit boulot n'est configuré (ODD_JOB_PATHS vide).
func complete_today() -> bool:
	_ensure_today(IsoWeek.today_date_string())
	var state: Dictionary = SaveManager.data["odd_jobs"]
	if state["completed"] or state["job_id"].is_empty():
		return false
	var job: OddJobDef = ContentDB.get_odd_job(state["job_id"])
	if job == null:
		return false

	SaveManager.add_gold(job.reward_gold)
	state["completed"] = true
	SaveManager.save_data()
	AchievementService.check_all()
	return true

## Renouvelle le tirage si le jour a changé depuis la dernière visite —
## comparaison paresseuse comme MarketService._ensure_current_week_prices :
## ne retire jamais rien en cours de journée, ne recalcule jamais plus d'une
## fois par jour même si l'app est rouverte plusieurs fois.
func _ensure_today(today: String) -> void:
	var state: Dictionary = SaveManager.data["odd_jobs"]
	if state["day"] == today:
		return
	state["day"] = today
	state["job_id"] = _draw_job(today)
	state["completed"] = false
	SaveManager.save_data()

## Tirage déterministe pour LE jour donné, seedé par la date plutôt que par
## un état persistant au-delà du jour même : le même jour propose toujours la
## même tâche, y compris après un redémarrage de l'app (même principe que
## MarketService._price_factor).
func _draw_job(today: String) -> String:
	var jobs := ContentDB.get_odd_jobs()
	if jobs.is_empty():
		return ""
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("odd_job:%s" % today)
	return jobs[rng.randi() % jobs.size()].id
