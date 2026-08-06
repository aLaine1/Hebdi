extends Node

## Moteur de règles (doc sections 3, 4, 7). Première passe fonctionnelle :
## le tirage de couleur pondéré (doc 4.2) n'est pas implémenté — tirage
## 100% uniforme, conforme au scope V1 (doc section 9).
##
## Une "période" de cycle dure une semaine (fleurs/légumes) ou un mois
## (arbres, doc 4.1). Dans les deux cas, la pousse suit la même règle :
## `category_def.max_stage` arrosages = stade final (3 pour fleurs/légumes,
## 4 pour les arbres — 1 stade par semaine), le arrosage suivant donne de
## l'engrais. Seule change l'unité d'un "arrosage" : un jour pour un cycle
## hebdo, une semaine pour un cycle mensuel (doc : "1 session
## d'apprentissage par semaine").
##
## target_frequency (CategoryDef) ne sert qu'au heatmap hebdomadaire (doc
## section 5) : indépendant de la pousse, recalculé chaque semaine ISO même
## pour les catégories à cycle mensuel (voir _sync_heatmap_weeks).
##
## La dorure (cadre/particules) n'a pas la même origine partout : pour un
## cycle hebdo c'est l'engrais (arrosage au-delà du cap, doc 3.2) ; pour un
## arbre c'est un bonus secret distinct — les 4 semaines qui l'ont fait
## grandir se sont suivies sans interruption (voir _is_gilded).

## Mode développeur (pas de persistance : désactivé à chaque relance) —
## contourne la limite d'arrosage pour tester la pousse sans attendre un
## vrai jour/semaine/mois. Ne touche jamais complete_today ni ses règles.
var dev_mode: bool = false

## Contrôle uniquement la VISIBILITÉ du toggle dev_mode dans les Réglages
## (voir settings.gd::reveal_dev_mode_toggle), pas dev_mode lui-même : masqué
## par défaut pour qu'il n'apparaisse jamais à l'unique utilisatrice/
## utilisateur de la version publiée, révélé en prod pour la développeuse/le
## développeur via un geste caché (voir main.gd, 7 taps sur le titre
## "Réglages"). Pas persistant non plus, mais survit à un
## reload_current_scene (déclenché par les boutons dev) puisque c'est un
## autoload : pas besoin de refaire le geste après chaque action dev.
var dev_tools_unlocked: bool = false

## Rempli par check_week_rollover() : une entrée par catégorie dont le cycle
## vient tout juste de se terminer AVEC la plante à son stade final (voir
## _finalize_cycle) — sert uniquement au récapitulatif hebdomadaire affiché
## une fois au lancement de l'app (voir main.gd). Pas persisté dans
## SaveManager : recalculé/vidé à chaque check_week_rollover(), jamais
## rejoué après consultation.
var pending_harvest_recap: Array = []

func complete_today(category_id: String) -> void:
	var category_def: CategoryDef = ContentDB.get_category(category_id)
	_ensure_current_cycle(category_id, category_def)
	var state: Dictionary = SaveManager.data["categories"][category_id]

	var period_id := _current_sub_period_id(category_def)
	if state["periods_watered"].has(period_id):
		return  # 1 arrosage max / jour ou / semaine selon le cycle (doc 3.1)

	_apply_watering(category_id, state, category_def, period_id)

## Identique à complete_today, mais avec un identifiant d'arrosage unique à
## chaque appel : contourne volontairement le "1 arrosage max" pour pouvoir
## enchaîner les stades et l'engrais depuis l'écran des réglages.
func dev_force_water(category_id: String) -> void:
	var category_def: CategoryDef = ContentDB.get_category(category_id)
	_ensure_current_cycle(category_id, category_def)
	var state: Dictionary = SaveManager.data["categories"][category_id]
	_apply_watering(category_id, state, category_def, _dev_next_period_id(state, category_def))

## Pour un cycle hebdo, n'importe quel identifiant unique suffit (seul le
## compte importe). Pour un cycle mensuel, periods_watered doit contenir de
## VRAIS identifiants de semaine (utilisés par _completed_in_consecutive_weeks
## et _sync_heatmap_weeks) — on simule donc des semaines consécutives à
## chaque appel plutôt qu'un identifiant arbitraire, ce qui teste au passage
## le bonus "4 semaines sans interruption" en mitraillant le bouton.
func _dev_next_period_id(state: Dictionary, category_def: CategoryDef) -> String:
	if category_def.cycle_period != CategoryDef.CyclePeriod.MONTH:
		return "dev_%d" % Time.get_ticks_usec()
	var watered: Array = state["periods_watered"]
	if watered.is_empty():
		return IsoWeek.current_week_id()
	return IsoWeek.next_week_id(watered[-1])

## Efface toute la progression et retire de nouvelles graines pour repartir
## de zéro (mode développeur).
func dev_reset_all() -> void:
	SaveManager.reset()
	check_week_rollover()

## Force la fin du cycle en cours (semaine ou mois) sans attendre le vrai
## temps qui passe : ajoute une entrée d'herbier avec la progression
## actuelle, compte les badges, écrit le heatmap, puis retire une nouvelle
## graine. En temps normal, l'herbier/le suivi ne se remplissent QUE via ce
## chemin (déclenché par la vraie date), donc dev_force_water seul ne suffit
## pas à les tester. Peut créer plusieurs entrées sur la même semaine/mois
## réel si appelé plusieurs fois d'affilée — sans conséquence en mode
## développeur, le vrai jeu ne passe jamais par cette fonction.
func dev_advance_cycle(category_id: String) -> void:
	var category_def: CategoryDef = ContentDB.get_category(category_id)
	_ensure_current_cycle(category_id, category_def)
	var state: Dictionary = SaveManager.data["categories"][category_id]

	if category_def.cycle_period == CategoryDef.CyclePeriod.MONTH:
		# _finalize_cycle n'écrit le heatmap que pour les cycles hebdo (le
		# mensuel passe par _sync_heatmap_weeks, qui ne voit que les vraies
		# semaines écoulées) : on comble ici la semaine réelle en cours.
		var completed: bool = state["periods_watered"].has(IsoWeek.current_week_id())
		_record_week_history(category_id, IsoWeek.current_week_id(), 1 if completed else 0, category_def.target_frequency)

	_finalize_cycle(category_id, state, category_def)
	SaveManager.data["categories"][category_id] = _new_cycle_state(category_id, category_def, state["cycle_id"], state)
	SaveManager.save_data()

func dev_advance_all_cycles() -> void:
	for category_id in ContentDB.categories.keys():
		dev_advance_cycle(category_id)

## Mode développeur : complète immédiatement le cycle en cours puis en démarre un
## nouveau. Arrose jusqu'au stade final en contournant la limite d'arrosage, puis
## passe par dev_advance_cycle (donc par le VRAI _finalize_cycle) : un appel =
## exactement un cycle complet crédité vers le badge. Enchaîner les appels sur une
## catégorie permet de vérifier l'obtention du badge (threshold cycles = 1 badge)
## sans attendre de vraies semaines. Ne fait rien hors mode développeur.
func dev_complete_cycle(category_id: String) -> void:
	if not dev_mode:
		return
	var category_def: CategoryDef = ContentDB.get_category(category_id)
	_ensure_current_cycle(category_id, category_def)
	var state: Dictionary = SaveManager.data["categories"][category_id]
	while state["stage"] < category_def.max_stage:
		_apply_watering(category_id, state, category_def, _dev_next_period_id(state, category_def))
	dev_advance_cycle(category_id)

## Vrai si la plante en cours de pousse (ou déjà complétée ce cycle-ci)
## affiche le bonus doré — sert au Jardin (particules/pastilles) en plus de
## l'herbier. Voir _is_gilded pour la règle exacte selon le type de cycle.
func is_gilded(category_id: String) -> bool:
	var state: Dictionary = SaveManager.data["categories"].get(category_id, {})
	if state.is_empty():
		return false
	return _is_gilded(state, ContentDB.get_category(category_id))

## Vrai si la période courante (aujourd'hui pour un cycle hebdo, cette semaine
## pour un cycle mensuel) a déjà reçu son arrosage — un complete_today() serait
## un no-op silencieux. Sert à l'UI (parcelle.gd) pour désactiver visuellement
## le bouton "Arroser" plutôt que de laisser un clic sans aucun effet visible.
func has_watered_current_period(category_id: String) -> bool:
	var state: Dictionary = SaveManager.data["categories"].get(category_id, {})
	if state.is_empty():
		return false
	var category_def: CategoryDef = ContentDB.get_category(category_id)
	return state["periods_watered"].has(_current_sub_period_id(category_def))

func _apply_watering(category_id: String, state: Dictionary, category_def: CategoryDef, period_id: String) -> void:
	state["periods_watered"].append(period_id)

	if state["periods_watered"].size() <= category_def.max_stage:
		state["stage"] = min(state["stage"] + 1, category_def.max_stage)
		EventBus.plant_stage_changed.emit(category_id, state["stage"])
		# Le cycle est crédité vers le badge DÈS que la plante atteint son stade
		# final, pas à la fin de la semaine/mois : un bouquet/panier terminé
		# compte tout de suite, et un arbre terminé donne directement son badge
		# (threshold 1). La complétion ne se produit qu'une fois par cycle : les
		# arrosages suivants passent dans la branche else (engrais).
		if state["stage"] == category_def.max_stage:
			state["complete_cycles_count"] += 1
			_check_badge(category_id, state)
			# Inventaire (design v3 §2) : en parallèle de l'Herbier, jamais à sa
			# place — 2 exemplaires d'un coup à la complétion (au lieu d'1), un
			# 3e suit si l'engrais est ajouté ensuite (voir la branche else plus
			# bas), sans toucher à l'Herbier.
			InventoryService.add_item(state["variety_id"], 2)
			# Succès "récolte cumulée" (design v3 §10) : vie entière, jamais
			# décrémenté (contrairement à complete_cycles_count, remis à 0 au
			# franchissement d'un badge).
			SaveManager.data["stats"]["total_harvests"] += 1
	else:
		# 1 bonus d'engrais MAXIMUM (la dorure est binaire) : impossible d'en
		# cumuler plusieurs. Le bouton "Ajouter de l'engrais" se désactive aussi
		# après ce bonus (voir parcelle.gd), mais on plafonne ici pour garantir
		# la règle même en mode dev — le garde-fou sert aussi à n'accorder le
		# 3e exemplaire d'inventaire qu'une seule fois (pas à chaque arrosage
		# ultérieur si le mode dev repasse par cette branche).
		var already_fertilized: bool = state["fertilizer"] > 0
		state["fertilizer"] = 1
		if not already_fertilized:
			InventoryService.add_item(state["variety_id"])

	# L'herbier se met à jour à chaque stade débloqué sans attendre la fin du
	# cycle (une plante jamais arrosée, stade 0, ne compte pas comme
	# "rencontrée" : elle reste verrouillée). Un arbre déjà à son stade max
	# reste affiché complet jusqu'au prochain passage réel dans une nouvelle
	# semaine (voir _ensure_current_cycle) — pas de redémarrage instantané.
	if state["stage"] > 0:
		var herbarium_entry := _record_herbarium_entry(category_id, state, category_def)
		EventBus.variety_obtained.emit(herbarium_entry)

	SaveManager.save_data()
	EventBus.habit_completed.emit(category_id)
	AchievementService.check_all()

## À appeler au lancement/reprise de l'app pour chaque catégorie : détecte un
## changement de cycle (semaine ou mois), finalise le précédent, comble le
## heatmap hebdomadaire (doc : "l'historique affichera 0/3 pour les semaines
## loupées" — jamais punitif, juste un fait), quel que soit le cycle. Appelle
## aussi AchievementService (ancienneté notamment, qui change chaque jour
## même sans autre action du joueur).
func check_week_rollover() -> void:
	pending_harvest_recap = []
	for category_id in ContentDB.categories.keys():
		_ensure_current_cycle(category_id, ContentDB.get_category(category_id))
	AchievementService.check_all()
	if not pending_harvest_recap.is_empty():
		EventBus.harvest_recap_ready.emit(pending_harvest_recap)

## Mode développeur (Réglages) : prévisualise l'animation de WeeklyRecapPopup
## à la demande avec les variétés actuellement plantées dans chaque catégorie,
## sans toucher au cycle en cours ni à la vraie progression — le déclenchement
## normal (check_week_rollover au lancement) ne se reproduit qu'une fois par
## semaine réelle, ce qui ne laisse aucune façon de le tester manuellement
## autrement. N'utilise volontairement PAS un reload_current_scene() comme les
## autres outils dev : ça détruirait Main avant que sa propre
## check_week_rollover() (dans _ready) n'écrase pending_harvest_recap, donc le
## récap ne s'afficherait jamais — voir EventBus.harvest_recap_ready, déjà
## écouté par Main sans reload.
func dev_show_harvest_recap() -> void:
	var entries: Array = []
	for category_id in ContentDB.categories.keys():
		var state: Dictionary = SaveManager.data["categories"].get(category_id, {})
		if not state.is_empty():
			entries.append({"category_id": category_id, "variety_id": state["variety_id"]})
	if not entries.is_empty():
		EventBus.harvest_recap_ready.emit(entries)

func _current_sub_period_id(category_def: CategoryDef) -> String:
	if category_def.cycle_period == CategoryDef.CyclePeriod.MONTH:
		return IsoWeek.current_week_id()
	return IsoWeek.today_date_string()

func _current_cycle_id(category_def: CategoryDef) -> String:
	if category_def.cycle_period == CategoryDef.CyclePeriod.MONTH:
		return IsoWeek.current_month_id()
	return IsoWeek.current_week_id()

func _ensure_current_cycle(category_id: String, category_def: CategoryDef) -> void:
	var categories: Dictionary = SaveManager.data["categories"]
	var current_cycle_id := _current_cycle_id(category_def)

	if not categories.has(category_id):
		categories[category_id] = _new_cycle_state(category_id, category_def, current_cycle_id)
		SaveManager.save_data()
		return

	var state: Dictionary = categories[category_id]
	_sync_heatmap_weeks(category_id, state, category_def)

	if category_def.cycle_period == CategoryDef.CyclePeriod.MONTH and _tree_ready_to_restart(state, category_def):
		# Un arbre déjà complet reste affiché tel quel jusqu'à la semaine
		# suivante — il ne redémarre pas au même instant que sa complétion,
		# mais dès qu'une nouvelle semaine réelle commence.
		_finalize_cycle(category_id, state, category_def)
		categories[category_id] = _new_cycle_state(category_id, category_def, current_cycle_id, state)
		SaveManager.save_data()
		return

	if state["cycle_id"] == current_cycle_id:
		SaveManager.save_data()
		return

	_finalize_cycle(category_id, state, category_def)
	if category_def.cycle_period == CategoryDef.CyclePeriod.WEEK:
		_backfill_skipped_weeks(category_id, category_def, state["cycle_id"], current_cycle_id)
	categories[category_id] = _new_cycle_state(category_id, category_def, current_cycle_id, state)
	SaveManager.save_data()

## Un arbre déjà à son stade max (doc utilisateur : "laisser l'arbre dans sa
## forme complète jusqu'au prochain reset hebdomadaire") ne redémarre pas
## tant que la semaine réelle où il a fini de pousser n'est pas terminée.
func _tree_ready_to_restart(state: Dictionary, category_def: CategoryDef) -> bool:
	if state["stage"] < category_def.max_stage:
		return false
	var watered: Array = state["periods_watered"]
	if watered.is_empty():
		return false
	return IsoWeek.current_week_id() != watered[-1]

## Pour un cycle hebdo, le cycle EST la semaine : rien à faire ici, le
## heatmap est déjà écrit par _finalize_cycle. Pour un cycle mensuel, il faut
## quand même une entrée de heatmap CHAQUE semaine ISO écoulée, indépendamment
## de la fin du mois — on avance donc semaine par semaine depuis la dernière
## semaine déjà enregistrée.
func _sync_heatmap_weeks(category_id: String, state: Dictionary, category_def: CategoryDef) -> void:
	if category_def.cycle_period != CategoryDef.CyclePeriod.MONTH:
		return
	var current_week := IsoWeek.current_week_id()
	var cursor: String = state.get("last_heatmap_week_id", state["cycle_id"])
	var guard := 0
	while cursor != current_week and guard < 520:  # ~10 ans de garde-fou
		var completed: bool = state["periods_watered"].has(cursor)
		_record_week_history(category_id, cursor, 1 if completed else 0, category_def.target_frequency)
		cursor = IsoWeek.next_week_id(cursor)
		guard += 1
	state["last_heatmap_week_id"] = current_week

func _finalize_cycle(category_id: String, state: Dictionary, category_def: CategoryDef) -> void:
	if category_def.cycle_period == CategoryDef.CyclePeriod.WEEK:
		_record_week_history(category_id, state["cycle_id"], state["periods_watered"].size(), category_def.target_frequency)

	# Une plante jamais arrosée (stade 0) n'a jamais été "rencontrée" : elle
	# reste verrouillée dans l'herbier plutôt que d'y apparaître incomplète.
	if state["stage"] > 0:
		var herbarium_entry := _record_herbarium_entry(category_id, state, category_def)
		EventBus.variety_obtained.emit(herbarium_entry)

	# Alimente le récapitulatif hebdomadaire (voir pending_harvest_recap) :
	# seules les plantes VRAIMENT récoltées (stade final atteint) y figurent,
	# pas un cycle incomplet.
	if state["stage"] >= category_def.max_stage:
		pending_harvest_recap.append({
			"category_id": category_id,
			"variety_id": state["variety_id"],
		})

	# Le crédit du badge se fait désormais à la complétion de la plante (voir
	# _apply_watering), plus à la fin du cycle — rien à créditer ici. Jamais de
	# "mort" de plante (doc principe directeur) : un cycle incomplet ne retire
	# rien (les cycles du badge n'ont pas à se suivre).
	EventBus.week_rolled_over.emit(category_id, state)

## Une variété garde une seule entrée dans l'herbier : redécouvrir une
## variété déjà présente met à jour le meilleur stade atteint (et le statut/
## la dorure qui vont avec) au lieu de dupliquer, sans jamais régresser
## (doc principe directeur : jamais punitif).
func _record_herbarium_entry(category_id: String, state: Dictionary, category_def: CategoryDef) -> Dictionary:
	var herbarium: Array = SaveManager.data["herbarium"]
	var variety_id: String = state["variety_id"]
	var is_complete: bool = state["stage"] >= category_def.max_stage
	var gilded: bool = _is_gilded(state, category_def)

	for entry in herbarium:
		if entry["variety_id"] != variety_id:
			continue
		if state["stage"] > entry["stage"]:
			entry["stage"] = state["stage"]
			entry["status"] = "complete" if is_complete else "incomplete"
			entry["week_obtained"] = state["cycle_id"]
		entry["gilded"] = entry["gilded"] or gilded
		return entry

	var new_entry := {
		"variety_id": variety_id,
		"category_id": category_id,
		"week_obtained": state["cycle_id"],
		"status": "complete" if is_complete else "incomplete",
		"stage": state["stage"],
		"gilded": gilded,
	}
	herbarium.append(new_entry)
	return new_entry

## Cycle hebdo (fleurs/légumes) : dorure = engrais, un arrosage au-delà du
## cap de stade (doc 3.2). Cycle mensuel (arbres) : l'engrais ne représente
## pas grand-chose sur un rythme d'1x/semaine — le bonus doré devient plutôt
## "les 4 semaines qui ont fait grandir l'arbre se sont suivies sans trou".
func _is_gilded(state: Dictionary, category_def: CategoryDef) -> bool:
	if category_def.cycle_period == CategoryDef.CyclePeriod.MONTH:
		return _completed_in_consecutive_weeks(state, category_def)
	return state["fertilizer"] > 0

func _completed_in_consecutive_weeks(state: Dictionary, category_def: CategoryDef) -> bool:
	var watered: Array = state["periods_watered"]
	if watered.size() < category_def.max_stage:
		return false
	for i in category_def.max_stage - 1:
		if IsoWeek.next_week_id(watered[i]) != watered[i + 1]:
			return false
	return true

func _check_badge(category_id: String, state: Dictionary) -> void:
	var badge: BadgeDef = ContentDB.get_badge_for_category(category_id)
	if badge == null:
		return
	while state["complete_cycles_count"] >= badge.threshold:
		state["complete_cycles_count"] -= badge.threshold
		var badges: Dictionary = SaveManager.data["badges"]
		badges[badge.id] = badges.get(badge.id, 0) + 1
		SaveManager.data["badge_currency"] += 1
		EventBus.badge_earned.emit(badge.id, badges[badge.id])

func _backfill_skipped_weeks(category_id: String, category_def: CategoryDef, from_week_id: String, to_week_id: String) -> void:
	for skipped_week_id in IsoWeek.weeks_between_exclusive(from_week_id, to_week_id):
		_record_week_history(category_id, skipped_week_id, 0, category_def.target_frequency)

## Garde le compte brut (pas juste le taux) pour pouvoir afficher "X/Y" dans
## le tableau de suivi (doc section 5/9), pas seulement une couleur.
func _record_week_history(category_id: String, week_id: String, completions: int, target: int) -> void:
	if not SaveManager.data["weekly_history"].has(category_id):
		SaveManager.data["weekly_history"][category_id] = []
	SaveManager.data["weekly_history"][category_id].append({
		"week_id": week_id,
		"completions": completions,
		"target": target,
		"completion_rate": (min(float(completions) / float(target), 1.0) if target > 0 else 0.0),
	})

func _new_cycle_state(category_id: String, category_def: CategoryDef, cycle_id: String, previous_state: Dictionary = {}) -> Dictionary:
	# Graine achetée en boutique (design v3 §5) : remplace le tirage commun
	# pour CE cycle si un achat est en attente pour cette catégorie, et
	# réactive au passage l'onglet boutique (voir SeedShopService.consume_pending_seed).
	# Sinon, comportement inchangé : tirage uniforme dans le pool commun.
	var variety_id := SeedShopService.consume_pending_seed(category_id)
	if variety_id.is_empty():
		variety_id = _draw_common_variety(category_id)

	var previous_count := 0
	var last_heatmap_week_id := IsoWeek.current_week_id() if category_def.cycle_period == CategoryDef.CyclePeriod.MONTH else cycle_id
	if not previous_state.is_empty():
		previous_count = previous_state.get("complete_cycles_count", 0)
		last_heatmap_week_id = previous_state.get("last_heatmap_week_id", last_heatmap_week_id)

	return {
		"cycle_id": cycle_id,
		"variety_id": variety_id,
		"stage": 0,
		"periods_watered": [],
		"fertilizer": 0,
		"complete_cycles_count": previous_count,
		"last_heatmap_week_id": last_heatmap_week_id,
	}

## Variety_id déjà marqués "complete" dans l'Herbier — pool partagé par le
## tirage commun ci-dessous et par SeedShopService (tirage au sein d'un
## palier de rareté acheté) : les deux excluent les variétés déjà obtenues
## pour laisser une chance aux incomplètes (doc 3.3).
func completed_variety_ids() -> Array:
	return SaveManager.data["herbarium"].filter(
		func(entry: Dictionary) -> bool: return entry["status"] == "complete"
	).map(func(entry: Dictionary) -> String: return entry["variety_id"])

## Pool commun (doc 4.2, design v3 §5) : tirage uniforme parmi les variétés de
## rareté "commune" de la catégorie pas encore complétées — les paliers de
## rareté supérieure ne sont obtenables que via une graine achetée en
## boutique (voir SeedShopService), jamais par ce tirage gratuit. Seules les
## variétés déjà COMPLÈTES sortent du tirage — une incomplète doit pouvoir
## retomber au hasard pour laisser une chance de la finir (doc 3.3 : "elle
## pourra être complétée si l'utilisateur retombe sur sa graine aléatoirement
## une semaine suivante"). Collection complète (doc 4.3) : en attendant les
## saisons V2, on retire simplement du pool de variétés communes déjà
## obtenues plutôt que de bloquer le tirage.
func _draw_common_variety(category_id: String) -> String:
	var completed_ids := completed_variety_ids()
	var common_pool: Array = ContentDB.variety_database.get_by_category(category_id).filter(
		func(v: PlantVarietyDef) -> bool: return v.rarity == PlantVarietyDef.Rarity.COMMON
	)
	var candidates: Array = common_pool.filter(func(v: PlantVarietyDef) -> bool: return not completed_ids.has(v.id))
	var pool: Array = candidates if not candidates.is_empty() else common_pool
	return pool[randi() % pool.size()].id if not pool.is_empty() else ""
