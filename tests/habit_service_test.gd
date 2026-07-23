extends TestCase

## Tests du moteur de règles (autoload/habit_service.gd) contre des dates simulées :
## crédit de cycle à la complétion, seuils de badge, backfill du heatmap, herbier.
## Utilise dev_force_water pour remplir les stades sans la limite journalière, et
## check_week_rollover pour exercer le VRAI chemin de rollover (dates figées).

func _fresh(year: int, month: int, day: int) -> void:
	IsoWeek._set_fixed_now(year, month, day)
	SaveManager.reset()
	HabitService.dev_mode = false

func _state(category_id: String) -> Dictionary:
	return SaveManager.data["categories"][category_id]

func test_flower_credited_on_completion() -> void:
	_fresh(2026, 1, 5)
	HabitService.check_week_rollover()
	var cd: CategoryDef = ContentDB.get_category("sport")  # max_stage 3
	for i in cd.max_stage:
		HabitService.dev_force_water("sport")
	eq(_state("sport")["stage"], 3, "fleur au stade final")
	eq(_state("sport")["complete_cycles_count"], 1, "1 cycle crédité dès la complétion")

func test_completion_credits_2_inventory_items() -> void:
	_fresh(2026, 1, 5)
	HabitService.check_week_rollover()
	var cd: CategoryDef = ContentDB.get_category("sport")
	var variety_id: String = _state("sport")["variety_id"]
	for i in cd.max_stage:
		HabitService.dev_force_water("sport")
	eq(InventoryService.get_quantity(variety_id), 2, "2 exemplaires d'un coup à la complétion (au lieu d'1)")

func test_fertilizer_credits_a_3rd_inventory_item_once() -> void:
	_fresh(2026, 1, 5)
	HabitService.check_week_rollover()
	var cd: CategoryDef = ContentDB.get_category("sport")
	var variety_id: String = _state("sport")["variety_id"]
	for i in cd.max_stage:
		HabitService.dev_force_water("sport")
	eq(InventoryService.get_quantity(variety_id), 2, "2 avant l'engrais")

	HabitService.dev_force_water("sport")  # 1er arrosage au-delà du cap -> engrais
	eq(_state("sport")["fertilizer"], 1, "engrais accordé")
	eq(InventoryService.get_quantity(variety_id), 3, "un 3e exemplaire avec l'engrais")

	HabitService.dev_force_water("sport")  # mode dev : rearrosage possible malgré l'engrais déjà acquis
	eq(InventoryService.get_quantity(variety_id), 3, "l'engrais déjà acquis n'accorde plus d'exemplaire supplémentaire")

func test_bouquet_badge_after_4_complete_weeks() -> void:
	_fresh(2026, 1, 5)
	var mondays := [[2026, 1, 5], [2026, 1, 12], [2026, 1, 19], [2026, 1, 26]]
	var cd: CategoryDef = ContentDB.get_category("sport")
	for m in mondays:
		IsoWeek._set_fixed_now(m[0], m[1], m[2])
		HabitService.check_week_rollover()
		for i in cd.max_stage:
			HabitService.dev_force_water("sport")
	eq(SaveManager.data["badges"].get("bouquet", 0), 1, "1 badge Bouquet après 4 semaines complètes")
	eq(SaveManager.data["badge_currency"], 1, "monnaie de badge = 1")
	eq(_state("sport")["complete_cycles_count"], 0, "compteur remis à 0 après le badge (reste 0)")

func test_tree_badge_on_single_completion() -> void:
	_fresh(2026, 1, 5)
	HabitService.check_week_rollover()
	var cd: CategoryDef = ContentDB.get_category("lesson")  # max_stage 4, seuil badge 1
	for i in cd.max_stage:
		HabitService.dev_force_water("lesson")
	eq(_state("lesson")["stage"], 4, "arbre au stade final")
	eq(SaveManager.data["badges"].get("verger", 0), 1, "1 badge Arbre pour 1 arbre complété (seuil 1)")
	eq(_state("lesson")["complete_cycles_count"], 0, "compteur remis à 0 après le badge")

func test_backfill_records_skipped_weeks() -> void:
	_fresh(2026, 1, 5)              # 2026-W02
	HabitService.check_week_rollover()   # crée le cycle sport W02 (sans arrosage)
	IsoWeek._set_fixed_now(2026, 1, 26)  # 2026-W05, 3 semaines plus tard
	HabitService.check_week_rollover()   # finalise W02, comble W03/W04, ouvre W05
	var history: Array = SaveManager.data["weekly_history"].get("sport", [])
	eq(history.size(), 3, "W02 + W03 + W04 enregistrées (W05 en cours)")
	var all_zero := true
	for entry in history:
		if entry["completions"] != 0 or entry["target"] != 3:
			all_zero = false
	is_true(all_zero, "semaines non complétées -> 0/3")

func test_has_watered_current_period() -> void:
	_fresh(2026, 1, 5)
	HabitService.check_week_rollover()
	is_true(not HabitService.has_watered_current_period("sport"), "pas encore arrosé -> false")
	HabitService.complete_today("sport")
	is_true(HabitService.has_watered_current_period("sport"), "arrosé aujourd'hui -> true")
	is_true(_state("sport")["stage"] == 1, "un seul arrosage compté malgré un 2e appel silencieux")
	HabitService.complete_today("sport")  # no-op : période déjà arrosée aujourd'hui
	is_true(_state("sport")["stage"] == 1, "complete_today() re-appelé le même jour -> no-op")
	IsoWeek._set_fixed_now(2026, 1, 6)  # jour suivant -> nouvelle sous-période (cycle hebdo = quotidien)
	is_true(not HabitService.has_watered_current_period("sport"), "nouveau jour -> de nouveau arrosable")

func test_incomplete_cycle_not_credited() -> void:
	_fresh(2026, 1, 5)
	HabitService.check_week_rollover()
	HabitService.dev_force_water("sport")   # stade 1 seulement (< 3)
	IsoWeek._set_fixed_now(2026, 1, 12)     # semaine suivante
	HabitService.check_week_rollover()      # finalise le cycle incomplet
	eq(_state("sport")["complete_cycles_count"], 0, "cycle incomplet -> aucun crédit")
	var herb: Array = SaveManager.data["herbarium"].filter(
		func(e: Dictionary) -> bool: return e["category_id"] == "sport"
	)
	eq(herb.size(), 1, "1 entrée d'herbier (plante rencontrée au stade 1)")
	eq(herb[0]["status"], "incomplete", "statut incomplet")

func _mark_complete(variety_id: String, category_id: String) -> void:
	SaveManager.data["herbarium"].append({
		"variety_id": variety_id, "category_id": category_id,
		"week_obtained": "x", "status": "complete", "stage": 3, "gilded": false,
	})

## Vérifie le principe doc 3.3 côté tirage gratuit (_draw_common_variety) :
## une variété commune déjà "complete" dans l'herbier ne doit plus jamais
## sortir du tirage tant qu'il reste au moins une variété commune incomplète.
## Rend le test déterministe (pas de assertion statistique sur un tirage
## uniforme) en ne laissant qu'UNE seule variété commune incomplète : tout
## tirage qui ressort autre chose que celle-ci prouverait que les complètes
## ne sont pas exclues.
func test_common_draw_excludes_completed_varieties() -> void:
	_fresh(2026, 1, 5)
	HabitService.check_week_rollover()
	var common_pool: Array = ContentDB.variety_database.get_by_category("sport").filter(
		func(v: PlantVarietyDef) -> bool: return v.rarity == PlantVarietyDef.Rarity.COMMON
	)
	is_true(common_pool.size() >= 2, "au moins 2 variétés communes dans sport pour un test déterministe")
	var remaining_id: String = common_pool[-1].id
	for v in common_pool.slice(0, common_pool.size() - 1):
		_mark_complete(v.id, "sport")

	var mondays := [[2026, 1, 12], [2026, 1, 19], [2026, 1, 26], [2026, 2, 2], [2026, 2, 9]]
	for m in mondays:
		IsoWeek._set_fixed_now(m[0], m[1], m[2])
		HabitService.dev_advance_cycle("sport")
		eq(_state("sport")["variety_id"], remaining_id, "tirage restreint à la seule variété commune encore incomplète")

## Repli doc 3.3 : une fois TOUTES les variétés communes de la catégorie
## complétées, le tirage ne doit pas se bloquer (chaîne vide) mais retomber
## sur le pool commun complet.
func test_common_draw_falls_back_to_full_pool_once_all_completed() -> void:
	_fresh(2026, 1, 5)
	HabitService.check_week_rollover()
	var common_pool: Array = ContentDB.variety_database.get_by_category("sport").filter(
		func(v: PlantVarietyDef) -> bool: return v.rarity == PlantVarietyDef.Rarity.COMMON
	)
	for v in common_pool:
		_mark_complete(v.id, "sport")

	IsoWeek._set_fixed_now(2026, 1, 12)
	HabitService.dev_advance_cycle("sport")
	var variety: PlantVarietyDef = ContentDB.get_variety(_state("sport")["variety_id"])
	is_true(variety != null and variety.rarity == PlantVarietyDef.Rarity.COMMON, "repli sur le pool commun complet plutôt qu'un tirage vide")
