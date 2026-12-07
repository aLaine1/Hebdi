extends Control

## Réglage de l'heure du rappel quotidien (doc section 8), + outils de
## mode développeur pour tester la pousse et l'économie du revamp
## récompenses (design v3) sans attendre un vrai jour/semaine/mois (arrosage
## sans limite, avance de cycle, monnaie/inventaire de test, fluctuation de
## marché et quête forcées, réinitialisation complète).
##
## Le toggle mode développeur est caché par défaut (voir
## HabitService.dev_tools_unlocked) : invisible pour l'unique utilisatrice/
## utilisateur de la version publiée, révélé via un geste caché sur le titre
## "Réglages" (voir main.gd::_on_settings_title_gui_input ->
## reveal_dev_mode_toggle ci-dessous).

@onready var hour_spin: SpinBox = $ReminderTimePicker/HourSpin
@onready var minute_spin: SpinBox = $ReminderTimePicker/MinuteSpin
@onready var dev_mode_toggle: CheckButton = $DevTools/DevModeToggle
@onready var advance_week_button: Button = $DevTools/AdvanceWeekButton
@onready var advance_month_button: Button = $DevTools/AdvanceMonthButton
@onready var advance_cycle_button: Button = $DevTools/AdvanceCycleButton
@onready var add_gold_button: Button = $DevTools/AddGoldButton
@onready var add_inventory_button: Button = $DevTools/AddInventoryButton
@onready var force_market_button: Button = $DevTools/ForceMarketButton
@onready var force_quest_button: Button = $DevTools/ForceQuestButton
@onready var show_harvest_recap_button: Button = $DevTools/ShowHarvestRecapButton
@onready var skip_tutorial_button: Button = $DevTools/SkipTutorialButton
@onready var simulate_update_button: Button = $DevTools/SimulateUpdateButton
@onready var reset_button: Button = $DevTools/ResetButton
## Version installée, lue depuis project.godot (voir AppVersion) — jamais en dur ici.
@onready var version_label: Label = $VersionLabel

## Les boutons dev n'apparaissent qu'en mode développeur.
@onready var _dev_buttons: Array[Button] = [
	advance_week_button, advance_month_button, advance_cycle_button,
	add_gold_button, add_inventory_button, force_market_button, force_quest_button,
	show_harvest_recap_button, skip_tutorial_button, simulate_update_button, reset_button,
]

func _ready() -> void:
	version_label.text = AppVersion.display_label()
	hour_spin.set_value_no_signal(ReminderService.reminder_hour)
	minute_spin.set_value_no_signal(ReminderService.reminder_minute)
	dev_mode_toggle.visible = HabitService.dev_tools_unlocked
	dev_mode_toggle.button_pressed = HabitService.dev_mode
	_set_dev_buttons_visible(HabitService.dev_mode)
	_let_buttons_pass_drags_to_scroll()

func _set_dev_buttons_visible(shown: bool) -> void:
	for button in _dev_buttons:
		button.visible = shown

## Appelé par main.gd une fois le geste caché reconnu (7 taps sur le titre
## "Réglages") : ne fait qu'afficher le toggle, jamais activer dev_mode tout
## seul — la développeuse/le développeur doit encore le cocher explicitement.
func reveal_dev_mode_toggle() -> void:
	HabitService.dev_tools_unlocked = true
	dev_mode_toggle.visible = true

func _on_hour_spin_value_changed(value: float) -> void:
	ReminderService.set_reminder_time(int(value), int(minute_spin.value))

func _on_minute_spin_value_changed(value: float) -> void:
	ReminderService.set_reminder_time(int(hour_spin.value), int(value))

func _on_dev_mode_toggled(enabled: bool) -> void:
	HabitService.dev_mode = enabled
	_set_dev_buttons_visible(enabled)

func _on_advance_week_button_pressed() -> void:
	IsoWeek.dev_offset_seconds += 7.0 * 86400.0
	HabitService.check_week_rollover()
	get_tree().reload_current_scene()

func _on_advance_month_button_pressed() -> void:
	IsoWeek.dev_offset_seconds += 30.0 * 86400.0
	HabitService.check_week_rollover()
	get_tree().reload_current_scene()

func _on_advance_cycle_button_pressed() -> void:
	HabitService.dev_advance_all_cycles()
	get_tree().reload_current_scene()

## +500 Pièces d'or de test, pour essayer la boutique/le marché sans devoir
## d'abord passer par une vraie boucle récolte -> vente.
func _on_add_gold_button_pressed() -> void:
	SaveManager.add_gold(500)
	SaveManager.save_data()
	get_tree().reload_current_scene()

## 4 exemplaires de la première variété de chaque catégorie, pour tester
## composition/vente/quêtes sans attendre de vraies récoltes.
func _on_add_inventory_button_pressed() -> void:
	for category_id in ContentDB.categories.keys():
		var varieties := ContentDB.variety_database.get_by_category(category_id)
		if not varieties.is_empty():
			InventoryService.add_item(varieties[0].id, 4)
	SaveManager.save_data()
	get_tree().reload_current_scene()

## Nouveau tirage de prix marché (voir MarketService.dev_force_new_prices) —
## indépendant d'AdvanceWeekButton pour ne pas avoir à avancer tout le reste
## (cycles, quêtes, graines) juste pour voir une nouvelle fluctuation.
func _on_force_market_button_pressed() -> void:
	MarketService.dev_force_new_prices()
	get_tree().reload_current_scene()

## Remplace la quête active par une nouvelle (voir
## QuestService.dev_force_new_quest), pour tester différents critères générés
## sans attendre une vraie complétion.
func _on_force_quest_button_pressed() -> void:
	QuestService.dev_force_new_quest()
	get_tree().reload_current_scene()

## Prévisualise le bilan hebdomadaire (voir HabitService.dev_show_harvest_recap)
## avec les variétés actuellement plantées — jamais reload_current_scene() ici
## (voir le commentaire sur dev_show_harvest_recap pour pourquoi ça casserait
## l'affichage) ; main.gd ferme lui-même les Réglages en réaction au signal
## pour laisser voir le récap tout de suite.
func _on_show_harvest_recap_button_pressed() -> void:
	HabitService.dev_show_harvest_recap()

## Saute directement à la fin de l'onboarding progressif (voir
## TutorialService) — tous les onglets/le marque-page de quête se
## débloquent d'un coup, sans repasser par chaque palier.
func _on_skip_tutorial_button_pressed() -> void:
	TutorialService.dev_skip_tutorial()
	get_tree().reload_current_scene()

## Injecte une fausse release plus récente (voir
## UpdateService.dev_simulate_update) : la bannière apparaît au-dessus de la
## NavBar dès la fermeture des Réglages. Sur l'émulateur, servir un APK de
## test sur le port 8765 de l'hôte + `adb reverse tcp:8765 tcp:8765` pour que
## « Mettre à jour » télécharge et ouvre vraiment l'installeur.
func _on_simulate_update_button_pressed() -> void:
	UpdateService.dev_simulate_update()

func _on_reset_button_pressed() -> void:
	IsoWeek.dev_offset_seconds = 0.0  # repart aussi de la date réelle
	HabitService.dev_reset_all()
	get_tree().reload_current_scene()

## Défilement tactile de la liste (SettingsOverlay/Card/VBox/Scroll dans
## Main.tscn) : même cause que le scroll de l'Herbier/des Succès (commit
## 1c3a911) — des Control en mouse_filter=STOP par défaut absorbaient le drag
## avant le ScrollContainer. Mais ici ce sont des boutons qu'il faut garder
## tapables, donc PASS plutôt qu'IGNORE : le bouton reçoit toujours l'appui,
## et le mouvement remonte ensuite jusqu'au ScrollContainer, qui défile.
## (Côté Main.tscn, l'instance Settings est aussi en size_flags_horizontal =
## EXPAND|FILL : un ScrollContainer n'étire un enfant qu'avec EXPAND, sinon
## Settings restait à sa largeur minimale et VersionLabel, centré, était
## décalé. DevModeToggle passe en autowrap pour ne pas dépasser la carte.)
func _let_buttons_pass_drags_to_scroll() -> void:
	for button: BaseButton in find_children("*", "BaseButton", true, false):
		button.mouse_filter = Control.MOUSE_FILTER_PASS

## Contrepartie de PASS : le bouton sous le doigt au début du glissement
## reste "appuyé", et comme il défile avec le contenu, le doigt est encore
## dessus au relâchement — il se déclencherait (dangereux pour « Réinitialiser
## toute la progression »). Le ScrollContainer propage
## NOTIFICATION_SCROLL_BEGIN à tous ses descendants dès que le drag dépasse
## son scroll_deadzone ; on y annule l'appui en cours. BaseButton n'expose
## pas d'annulation directe, mais set_disabled(true) remet press_attempt à
## false (sans toucher à l'état coché d'un CheckButton) ; on réactive aussitôt.
func _notification(what: int) -> void:
	if what != NOTIFICATION_SCROLL_BEGIN:
		return
	for button: BaseButton in find_children("*", "BaseButton", true, false):
		if not button.disabled:
			button.disabled = true
			button.disabled = false
