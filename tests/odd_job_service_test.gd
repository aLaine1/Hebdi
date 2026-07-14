extends TestCase

## Tests d'OddJobService (autoload/odd_job_service.gd) : tirage déterministe
## stable au sein d'une même journée, renouvelé au changement de jour,
## complétion unique par jour, et aucune pénalité si ignoré (design v3 §8).

func _fresh(year: int, month: int, day: int) -> void:
	IsoWeek._set_fixed_now(year, month, day)
	SaveManager.reset()

func test_todays_job_is_stable_within_the_same_day() -> void:
	_fresh(2026, 1, 5)
	var first := OddJobService.get_todays_job()
	var second := OddJobService.get_todays_job()
	eq(second["id"], first["id"], "même jour -> même petit boulot")
	is_true(not first["id"].is_empty(), "un petit boulot est bien proposé")

func test_job_day_updates_on_day_change() -> void:
	_fresh(2026, 1, 5)
	OddJobService.get_todays_job()
	var day_a: String = SaveManager.data["odd_jobs"]["day"]
	IsoWeek._set_fixed_now(2026, 1, 6)
	OddJobService.get_todays_job()
	var day_b: String = SaveManager.data["odd_jobs"]["day"]
	is_true(day_a != day_b, "jour suivant -> jour enregistré mis à jour")

func test_new_day_resets_completion() -> void:
	_fresh(2026, 1, 5)
	is_true(OddJobService.complete_today(), "complétion du jour 1 réussie")
	IsoWeek._set_fixed_now(2026, 1, 6)
	is_true(not OddJobService.is_completed_today(), "nouveau jour -> plus complété")

func test_complete_today_credits_reward_once() -> void:
	_fresh(2026, 1, 5)
	var job := OddJobService.get_todays_job()
	is_true(OddJobService.complete_today(), "première complétion réussie")
	eq(SaveManager.data["gold_currency"], job["reward_gold"], "récompense créditée")
	is_true(not OddJobService.complete_today(), "deuxième complétion le même jour -> refusée")
	eq(SaveManager.data["gold_currency"], job["reward_gold"], "pas de récompense en double")

func test_ignoring_job_has_no_penalty() -> void:
	_fresh(2026, 1, 5)
	OddJobService.get_todays_job()  # le joueur regarde la tâche sans la faire
	IsoWeek._set_fixed_now(2026, 1, 6)
	eq(SaveManager.data["gold_currency"], 0, "ignorer un petit boulot ne coûte rien")
	is_true(not OddJobService.is_completed_today(), "nouveau jour toujours disponible normalement")
