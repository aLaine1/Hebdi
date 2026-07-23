extends Node

## Onboarding progressif multi-jours : verrouille Atelier/Marché/Journal et le
## marque-page de quête au tout premier lancement, révélés étape par étape à
## mesure que le joueur découvre l'arrosage, la vente, les accessoires puis
## les graines de rareté. Une save déjà existante saute directement au palier
## final (voir SaveManager._migrate_v8_to_v9) — ce système ne concerne que les
## nouveaux joueurs.
##
## Chaque palier n'est débloqué qu'une fois le précédent atteint (paliers
## strictement croissants, jamais de retour en arrière) : `stage` est un simple
## entier stocké dans SaveManager.data["tutorial"]["stage"].

enum {
	STAGE_GARDEN_ONLY,        # 0 : seul le Jardin est accessible
	STAGE_ATELIER_JOURNAL,    # 1 : + Atelier, Journal
	STAGE_MARKET_ACCESSORIES, # 2 : + Marché (carte Accessoires seulement)
	STAGE_SEEDS_UNLOCKED,     # 3 : + carte Graines du Marché
	STAGE_QUESTS_UNLOCKED,    # 4 : + marque-page de quête, tutoriel terminé
}

## Les décorations n'ont aucun impact sur le jeu pour l'instant : verrouillées
## en permanence, indépendamment du palier de tutoriel (pas un palier en soi).
const DECORATIONS_ENABLED := false

const _GOLD_THRESHOLD_MARKET := 20
const _GOLD_THRESHOLD_SEEDS := 50

func _ready() -> void:
	EventBus.week_rolled_over.connect(_on_week_rolled_over)

func stage() -> int:
	return int(SaveManager.data["tutorial"]["stage"])

func is_tab_unlocked(tab_id: String) -> bool:
	match tab_id:
		"garden":
			return true
		"atelier", "journal":
			return stage() >= STAGE_ATELIER_JOURNAL
		"market":
			return stage() >= STAGE_MARKET_ACCESSORIES
	return true

func is_market_card_unlocked(kind: String) -> bool:
	match kind:
		"accessories":
			return stage() >= STAGE_MARKET_ACCESSORIES
		"seeds":
			return stage() >= STAGE_SEEDS_UNLOCKED
		"decorations":
			return DECORATIONS_ENABLED
	return true

func is_quest_bookmark_unlocked() -> bool:
	return stage() >= STAGE_QUESTS_UNLOCKED

## Texte de bannière pour l'écran `tab_id`, vide si rien à montrer (palier non
## pertinent pour cet écran, ou tutoriel terminé). Centralisé ici pour que la
## formulation reste facile à ajuster sans toucher aux scènes qui l'affichent.
func get_banner_text(tab_id: String) -> String:
	match tab_id:
		"garden":
			if stage() != STAGE_GARDEN_ONLY:
				return ""
			if _any_category_gilded():
				return "Recouvrir le terrain d'engrais donne encore plus d'éclat à tes plantes !"
			return "Arrose chaque parcelle pour voir tes plantes grandir."
		"atelier":
			if stage() != STAGE_ATELIER_JOURNAL:
				return ""
			# Le premier message enseigne composer+vendre ; une fois la
			# première vente réalisée (seule source d'or possible à ce
			# palier, les quêtes/petits boulots restant verrouillés), il est
			# remplacé par le message sur le bonus de diversité.
			if int(SaveManager.data["stats"]["total_gold_earned"]) > 0:
				return "Un bouquet ou un panier composé de plusieurs variétés aura plus de valeur."
			return "Compose un bouquet de fleur ou un panier de légumes avec ta récolte."
		"market":
			match stage():
				STAGE_MARKET_ACCESSORIES:
					return "Achète du cordon de jute ou des sacs en tissu, ils augmenteront la valeur de tes compositions."
				STAGE_SEEDS_UNLOCKED:
					return "Achète une graine peu commune. Elle sera plantée automatiquement la semaine prochaine."
	return ""

func _any_category_gilded() -> bool:
	for category_id in ContentDB.categories.keys():
		if HabitService.is_gilded(category_id):
			return true
	return false

func _on_week_rolled_over(_category_id: String, _week_state: Dictionary) -> void:
	if stage() == STAGE_GARDEN_ONLY and int(SaveManager.data["stats"]["total_harvests"]) >= 1:
		_advance_to(STAGE_ATELIER_JOURNAL)

## Ré-évalue les paliers qui ne sont pas liés à un signal existant (or gagné,
## graine plantée) — appelé depuis main.gd à chaque changement d'onglet,
## idempotent et peu coûteux, pas besoin de nouveaux signaux dédiés pour l'or
## ou l'achat de graine.
func refresh() -> void:
	var current := stage()
	var total_earned := int(SaveManager.data["stats"]["total_gold_earned"])

	if current == STAGE_MARKET_ACCESSORIES and total_earned >= _GOLD_THRESHOLD_SEEDS:
		current = STAGE_SEEDS_UNLOCKED
		_advance_to(current)
	elif current == STAGE_ATELIER_JOURNAL and total_earned >= _GOLD_THRESHOLD_MARKET:
		current = STAGE_MARKET_ACCESSORIES
		_advance_to(current)

	if current == STAGE_SEEDS_UNLOCKED:
		var seed_category_id: String = SaveManager.data["tutorial"]["seed_category_id"]
		if not seed_category_id.is_empty() and not SeedShopService.is_locked(seed_category_id):
			QuestService.start_tutorial_intro_quest(seed_category_id)
			_advance_to(STAGE_QUESTS_UNLOCKED)

## Appelé par shop_popup.gd juste après un achat de graine réussi : mémorise
## la catégorie de la graine peu commune achetée pendant ce palier, pour
## détecter plus tard (refresh()) le moment où elle est effectivement plantée
## et démarrer la quête d'introduction dans la bonne catégorie.
func on_seed_purchased(category_id: String, rarity: PlantVarietyDef.Rarity) -> void:
	if stage() == STAGE_SEEDS_UNLOCKED and rarity == PlantVarietyDef.Rarity.UNCOMMON:
		SaveManager.data["tutorial"]["seed_category_id"] = category_id
		SaveManager.save_data()

func _advance_to(new_stage: int) -> void:
	SaveManager.data["tutorial"]["stage"] = new_stage
	SaveManager.save_data()
	EventBus.tutorial_stage_changed.emit(new_stage)

## Mode développeur (Réglages) : saute directement à la fin du tutoriel.
func dev_skip_tutorial() -> void:
	_advance_to(STAGE_QUESTS_UNLOCKED)

## Mode développeur (flèche sur TutorialBanner) : force le passage au palier
## suivant SANS attendre sa vraie condition (récolte, or, graine plantée).
## Un cran à la fois, contrairement à dev_skip_tutorial() qui saute
## directement à la fin. Si on force le dernier cran (3->4) sans qu'une
## graine peu commune ait réellement été achetée pendant ce test, retombe sur
## "sport" pour que la quête d'introduction ait quand même une catégorie
## valide à démontrer.
func dev_advance_stage() -> void:
	var next_stage: int = mini(stage() + 1, STAGE_QUESTS_UNLOCKED)
	if next_stage == STAGE_QUESTS_UNLOCKED:
		var seed_category_id: String = SaveManager.data["tutorial"]["seed_category_id"]
		if seed_category_id.is_empty():
			seed_category_id = "sport"
		QuestService.start_tutorial_intro_quest(seed_category_id)
	_advance_to(next_stage)
