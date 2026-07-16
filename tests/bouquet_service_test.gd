extends TestCase

## Tests de BouquetService (autoload/bouquet_service.gd) : composition valide
## (catégorie unique, 1 à 4 plantes), barème de diversité (design v3 §4),
## bonus accessoire cumulatif, et vente (tout ou rien sur le stock agrégé).

func _fresh(year: int, month: int, day: int) -> void:
	IsoWeek._set_fixed_now(year, month, day)
	SaveManager.reset()

func test_is_valid_composition_rejects_empty_and_oversized() -> void:
	is_true(not BouquetService.is_valid_composition([]), "vide -> invalide")
	is_true(not BouquetService.is_valid_composition(["flower_001", "flower_001", "flower_001", "flower_001", "flower_002"]), "5 plantes -> invalide (max 4)")

func test_is_valid_composition_rejects_single_item() -> void:
	is_true(not BouquetService.is_valid_composition(["flower_001"]), "1 seule plante -> invalide (min 2)")

func test_is_valid_composition_rejects_mixed_categories() -> void:
	is_true(not BouquetService.is_valid_composition(["flower_001", "vegetable_001"]), "catégories mélangées (sport/activité) -> invalide")

func test_is_valid_composition_rejects_unknown_variety() -> void:
	is_true(not BouquetService.is_valid_composition(["variete_inexistante_xyz"]), "variété inconnue -> invalide")

func test_is_valid_composition_accepts_same_category_up_to_four() -> void:
	is_true(BouquetService.is_valid_composition(["flower_001", "flower_002", "flower_003"]), "3 fleurs distinctes -> valide")
	is_true(BouquetService.is_valid_composition(["flower_001", "flower_001", "flower_001", "flower_001"]), "4x la même fleur -> valide (composition libre)")

func test_compute_value_invalid_composition_returns_zero() -> void:
	eq(BouquetService.compute_value(["flower_001", "vegetable_001"]), 0.0, "composition invalide -> valeur 0")

func test_compute_value_applies_diversity_scale() -> void:
	_fresh(2026, 1, 5)
	var p1 := MarketService.get_current_price("flower_001")
	var p2 := MarketService.get_current_price("flower_002")
	var p3 := MarketService.get_current_price("flower_003")
	var p4 := MarketService.get_current_price("flower_004")

	eq(BouquetService.compute_value(["flower_001", "flower_001", "flower_001", "flower_001"]), p1 * 4 * 1.05, "1 variété -> x1.05")
	eq(BouquetService.compute_value(["flower_001", "flower_001", "flower_002", "flower_002"]), (p1 * 2 + p2 * 2) * 1.15, "2 variétés -> x1.15")
	eq(BouquetService.compute_value(["flower_001", "flower_002", "flower_003"]), (p1 + p2 + p3) * 1.30, "3 variétés -> x1.30")
	eq(BouquetService.compute_value(["flower_001", "flower_002", "flower_003", "flower_004"]), (p1 + p2 + p3 + p4) * 1.50, "4 variétés -> x1.50")

func test_compute_value_applies_accessory_bonus_cumulatively() -> void:
	_fresh(2026, 1, 5)
	var without := BouquetService.compute_value(["flower_001", "flower_002"])
	var with_accessory := BouquetService.compute_value(["flower_001", "flower_002"], 1.20)
	eq(with_accessory, without * 1.20, "bonus accessoire cumulé au multiplicateur de diversité")

func test_sell_bouquet_removes_inventory_and_credits_gold() -> void:
	_fresh(2026, 1, 5)
	InventoryService.add_item("flower_001", 2)
	InventoryService.add_item("flower_002", 1)
	var expected := BouquetService.compute_value(["flower_001", "flower_001", "flower_002"])
	is_true(BouquetService.sell_bouquet(["flower_001", "flower_001", "flower_002"]), "vente réussie")
	eq(InventoryService.get_quantity("flower_001"), 0, "2 flower_001 retirés")
	eq(InventoryService.get_quantity("flower_002"), 0, "1 flower_002 retiré")
	eq(SaveManager.data["gold_currency"], int(round(expected)), "or crédité à la valeur calculée")

func test_sell_bouquet_insufficient_stock_removes_nothing() -> void:
	_fresh(2026, 1, 5)
	InventoryService.add_item("flower_001", 1)  # il en faut 2
	InventoryService.add_item("flower_002", 5)  # suffisant, mais ne doit pas être touché
	is_true(not BouquetService.sell_bouquet(["flower_001", "flower_001", "flower_002"]), "stock insuffisant pour flower_001 -> vente refusée")
	eq(InventoryService.get_quantity("flower_001"), 1, "flower_001 inchangé")
	eq(InventoryService.get_quantity("flower_002"), 5, "flower_002 inchangé (tout ou rien)")
	eq(SaveManager.data["gold_currency"], 0, "aucun or crédité")
