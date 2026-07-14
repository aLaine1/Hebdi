extends TestCase

## Tests de MarketService (autoload/market_service.gd) : prix bornés à ±20 %
## du prix de base, stabilité au sein d'une semaine, tirage déterministe
## (semaine, variété), recalcul au changement de semaine, et vente
## (transfert Inventaire -> Or).

func _fresh(year: int, month: int, day: int) -> void:
	IsoWeek._set_fixed_now(year, month, day)
	SaveManager.reset()

func test_price_within_bounds_for_rarity() -> void:
	_fresh(2026, 1, 5)
	var base := MarketService.base_price("flower_001")
	var price := MarketService.get_current_price("flower_001")
	is_true(price >= base * 0.8 - 0.001 and price <= base * 1.2 + 0.001, "prix dans [0.8x, 1.2x] du prix de base")

func test_price_stable_within_same_week() -> void:
	_fresh(2026, 1, 5)
	var first := MarketService.get_current_price("flower_001")
	var second := MarketService.get_current_price("flower_001")
	eq(second, first, "même semaine -> même prix")

func test_price_deterministic_even_if_recomputed() -> void:
	_fresh(2026, 1, 5)
	var first := MarketService.get_current_price("flower_001")
	# Simule un état marché effacé (ex. save corrompue) sur la même semaine :
	# le tirage seedé par (semaine, variété) doit reproduire EXACTEMENT le
	# même prix, pas un nouveau tirage aléatoire.
	SaveManager.data["market"]["prices"].clear()
	var recomputed := MarketService.get_current_price("flower_001")
	eq(recomputed, first, "tirage déterministe : même semaine + même variété -> même prix même recalculé")

func test_price_recomputed_on_week_change() -> void:
	_fresh(2026, 1, 5)
	MarketService.get_current_price("flower_001")
	var week_a: String = SaveManager.data["market"]["week_id"]
	IsoWeek._set_fixed_now(2026, 1, 12)
	MarketService.get_current_price("flower_001")
	var week_b: String = SaveManager.data["market"]["week_id"]
	is_true(week_a != week_b, "changement de semaine -> week_id du marché mis à jour")

func test_sell_moves_inventory_to_gold() -> void:
	_fresh(2026, 1, 5)
	InventoryService.add_item("flower_001", 2)
	var price := MarketService.get_current_price("flower_001")
	is_true(MarketService.sell("flower_001", 2), "vente réussie avec stock suffisant")
	eq(InventoryService.get_quantity("flower_001"), 0, "inventaire vidé après vente")
	eq(SaveManager.data["gold_currency"], int(round(price * 2)), "or crédité au prix courant")

func test_sell_insufficient_stock_fails() -> void:
	_fresh(2026, 1, 5)
	is_true(not MarketService.sell("flower_001", 1), "pas de stock -> vente refusée")
	eq(SaveManager.data["gold_currency"], 0, "aucun or crédité si la vente échoue")
