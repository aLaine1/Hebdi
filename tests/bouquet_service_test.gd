extends TestCase

## Tests de BouquetService (autoload/bouquet_service.gd) : composition valide
## (catégorie unique, 1 à 4 plantes), barème de valeur design v4 (pénalité de
## répétition + bonus de diversité, voir design_v4_economy_rebalance.md §6),
## bonus accessoire cumulatif, décompte d'une utilisation d'accessoire à la
## vente, et vente (tout ou rien sur le stock agrégé).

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

## Barème design v4 (design_v4_economy_rebalance.md §6, corrigé §8) : la
## répétition d'une même variété est désormais PÉNALISÉE, plutôt que
## légèrement bonifiée comme dans l'ancien barème design v3 — d'une pénalité
## PLATE (×0.8 dès qu'une variété est répétée, peu importe le nombre de
## doublons), pas dégressive par exemplaire en trop : une pénalité qui
## empire avec la quantité inciterait à fractionner la vente en plusieurs
## compositions plus petites (voir §8 et test_..._never_rewards_fragmenting
## ci-dessous), ce que la version plate élimine.
func test_compute_value_penalizes_same_variety_repetition_flatly() -> void:
	_fresh(2026, 1, 5)
	var p1 := MarketService.get_current_price("flower_001")
	eq(BouquetService.compute_value(["flower_001", "flower_001"]), p1 * 2 * 0.8, "2x la même variété -> pénalité x0.8")
	eq(BouquetService.compute_value(["flower_001", "flower_001", "flower_001"]), p1 * 3 * 0.8, "3x la même variété -> toujours x0.8 (pas dégressif)")
	eq(BouquetService.compute_value(["flower_001", "flower_001", "flower_001", "flower_001"]), p1 * 4 * 0.8, "4x la même variété -> toujours x0.8 (pas dégressif)")

## Le cœur du correctif §8 : fractionner une vente ne doit rapporter ni plus
## ni moins que la vendre en une seule composition — sans quoi le joueur est
## incité à multiplier les petites ventes plutôt qu'à composer normalement.
func test_compute_value_never_rewards_fragmenting_a_sale() -> void:
	_fresh(2026, 1, 5)
	var p1 := MarketService.get_current_price("flower_001")
	var combined := BouquetService.compute_value(["flower_001", "flower_001", "flower_001", "flower_001"])
	var fragmented := BouquetService.compute_value(["flower_001", "flower_001"]) * 2.0
	eq(combined, p1 * 4 * 0.8, "1 composition de 4 identiques -> x0.8")
	eq(fragmented, p1 * 2 * 0.8 * 2.0, "2 compositions de 2 identiques -> x0.8 chacune")
	eq(combined, fragmented, "combiner et fractionner rapportent exactement la même chose")

func test_compute_value_neutral_for_two_distinct_varieties_without_repetition() -> void:
	_fresh(2026, 1, 5)
	var p1 := MarketService.get_current_price("flower_001")
	var p2 := MarketService.get_current_price("flower_002")
	eq(BouquetService.compute_value(["flower_001", "flower_002"]), p1 + p2, "2 variétés distinctes, aucun doublon -> aucun multiplicateur (x1.0)")

func test_compute_value_repetition_penalty_stays_flat_across_multiple_repeated_varieties() -> void:
	_fresh(2026, 1, 5)
	var p1 := MarketService.get_current_price("flower_001")
	var p2 := MarketService.get_current_price("flower_002")
	# 2 distinctes, chacune doublée : la pénalité reste x0.8 (une seule fois), pas x0.8x0.8 —
	# peu importe COMBIEN de variétés sont répétées, seul "au moins une répétition" compte.
	eq(BouquetService.compute_value(["flower_001", "flower_001", "flower_002", "flower_002"]), (p1 + p1 + p2 + p2) * 0.8, "2 variétés doublées chacune -> toujours x0.8, pas cumulé")

func test_compute_value_applies_diversity_bonus_from_three_distinct() -> void:
	_fresh(2026, 1, 5)
	var p1 := MarketService.get_current_price("flower_001")
	var p2 := MarketService.get_current_price("flower_002")
	var p3 := MarketService.get_current_price("flower_003")
	var p4 := MarketService.get_current_price("flower_004")
	eq(BouquetService.compute_value(["flower_001", "flower_002", "flower_003"]), (p1 + p2 + p3) * 1.15, "3 variétés distinctes, aucun doublon -> x1.15")
	eq(BouquetService.compute_value(["flower_001", "flower_002", "flower_003", "flower_004"]), (p1 + p2 + p3 + p4) * 1.30, "4 variétés distinctes -> x1.30")

func test_compute_value_repetition_penalty_reduces_distinct_bonus() -> void:
	_fresh(2026, 1, 5)
	var p1 := MarketService.get_current_price("flower_001")
	var p2 := MarketService.get_current_price("flower_002")
	var p3 := MarketService.get_current_price("flower_003")
	# 3 distinctes (bonus x1.15) mais flower_001 doublée (pénalité x0.8) : les deux se cumulent.
	eq(BouquetService.compute_value(["flower_001", "flower_001", "flower_002", "flower_003"]), (p1 * 2 + p2 + p3) * 0.8 * 1.15, "doublon au sein d'une composition à 3 distinctes -> pénalité et bonus cumulés")

func test_compute_value_applies_accessory_bonus_cumulatively() -> void:
	_fresh(2026, 1, 5)
	var without := BouquetService.compute_value(["flower_001", "flower_002"])
	var with_accessory := BouquetService.compute_value(["flower_001", "flower_002"], 1.20)
	eq(with_accessory, without * 1.20, "bonus accessoire cumulé aux multiplicateurs de valeur")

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

## design v4 §1-2 : sell_bouquet accepte un accessory_id optionnel, utilisé
## UNIQUEMENT pour décompter une utilisation du lot (jamais pour le calcul de
## la valeur, qui ne dépend que d'accessory_bonus) — voir AccessoryService.
func test_sell_bouquet_consumes_one_use_of_the_given_accessory() -> void:
	_fresh(2026, 1, 5)
	SaveManager.data["gold_currency"] = 999
	AccessoryService.buy_accessory("ruban_rouge")
	InventoryService.add_item("flower_001", 2)
	var bonus := AccessoryService.bonus_multiplier_for("ruban_rouge")
	is_true(BouquetService.sell_bouquet(["flower_001", "flower_001"], bonus, "ruban_rouge"), "vente réussie avec accessoire")
	eq(AccessoryService.remaining_uses("ruban_rouge"), AccessoryService.LOT_SIZE - 1, "une utilisation décomptée")

func test_sell_bouquet_without_accessory_id_consumes_nothing() -> void:
	_fresh(2026, 1, 5)
	InventoryService.add_item("flower_001", 2)
	is_true(BouquetService.sell_bouquet(["flower_001", "flower_001"]), "vente réussie sans accessoire")
	is_true(not AccessoryService.is_owned("ruban_rouge"), "rien à décompter, aucun effet de bord")
