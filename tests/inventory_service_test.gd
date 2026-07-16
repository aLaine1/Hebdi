extends TestCase

## Tests d'InventoryService (autoload/inventory_service.gd) : stock isolé, et
## non-régression du hook de complétion ajouté dans HabitService._apply_watering
## — l'ajout à l'inventaire se fait EN PARALLÈLE de l'Herbier, jamais à sa
## place (voir docs/reward_revamp_phase0_inspection.md).

func _fresh(year: int, month: int, day: int) -> void:
	IsoWeek._set_fixed_now(year, month, day)
	SaveManager.reset()
	HabitService.dev_mode = false

func test_add_and_get_quantity() -> void:
	SaveManager.reset()
	InventoryService.add_item("flower_001")
	InventoryService.add_item("flower_001", 2)
	eq(InventoryService.get_quantity("flower_001"), 3, "quantités cumulées")

func test_remove_item_insufficient_stock_fails_without_mutating() -> void:
	SaveManager.reset()
	InventoryService.add_item("flower_001", 1)
	is_true(not InventoryService.remove_item("flower_001", 2), "stock insuffisant -> false")
	eq(InventoryService.get_quantity("flower_001"), 1, "stock inchangé après un retrait refusé")

func test_remove_last_item_clears_entry() -> void:
	SaveManager.reset()
	InventoryService.add_item("flower_001", 1)
	is_true(InventoryService.remove_item("flower_001", 1), "retrait du dernier exemplaire -> true")
	eq(InventoryService.get_quantity("flower_001"), 0, "stock à 0 après retrait du dernier exemplaire")

func test_get_all_returns_a_copy() -> void:
	SaveManager.reset()
	InventoryService.add_item("flower_001", 1)
	var snapshot := InventoryService.get_all()
	snapshot["flower_001"] = 999
	eq(InventoryService.get_quantity("flower_001"), 1, "get_all() renvoie une copie, pas la référence interne")

func test_flower_completion_adds_to_inventory_without_touching_herbarium() -> void:
	_fresh(2026, 1, 5)
	HabitService.check_week_rollover()
	var cd: CategoryDef = ContentDB.get_category("sport")  # max_stage 3
	var variety_id: String = SaveManager.data["categories"]["sport"]["variety_id"]
	for i in cd.max_stage:
		HabitService.dev_force_water("sport")

	eq(InventoryService.get_quantity(variety_id), 2, "2 exemplaires en inventaire à la complétion")

	var herb: Array = SaveManager.data["herbarium"].filter(
		func(entry: Dictionary) -> bool: return entry["variety_id"] == variety_id
	)
	eq(herb.size(), 1, "toujours une seule entrée Herbier (non-régression)")
	eq(herb[0]["status"], "complete", "Herbier marque bien la complétion, comme avant l'ajout de l'inventaire")

func test_selling_last_inventory_item_does_not_remove_herbarium_entry() -> void:
	_fresh(2026, 1, 5)
	HabitService.check_week_rollover()
	var cd: CategoryDef = ContentDB.get_category("sport")
	var variety_id: String = SaveManager.data["categories"]["sport"]["variety_id"]
	for i in cd.max_stage:
		HabitService.dev_force_water("sport")

	InventoryService.remove_item(variety_id, 2)  # vente/consommation des 2 exemplaires obtenus à la complétion
	eq(InventoryService.get_quantity(variety_id), 0, "inventaire vidé")
	var herb: Array = SaveManager.data["herbarium"].filter(
		func(entry: Dictionary) -> bool: return entry["variety_id"] == variety_id
	)
	eq(herb.size(), 1, "l'Herbier garde la découverte même sans stock (jamais punitif)")
	eq(herb[0]["status"], "complete", "statut Herbier inchangé par la vente")
