extends Node

## Backend Android du rappel quotidien. SEUL fichier du projet qui référence le
## plugin cengiz-pz « Notification Scheduler » (classes globales NotificationScheduler,
## NotificationData, NotificationChannel). Il n'est JAMAIS chargé hors Android :
## ReminderService l'instancie par chemin via load() uniquement si OS == "Android"
## et si ce script existe. Les annotations de type sur les classes du plugin ne
## posent donc pas de problème sur desktop, où ce fichier n'est jamais compilé.
##
## Prérequis : le plugin doit être installé (addons/) et le template d'export
## Android reconstruit. Voir design_v2.md section 8.
##
## À CONFIRMER après installation du plugin (noms exacts) : le constructeur du
## nœud (NotificationScheduler.new()), les méthodes du builder (set_id, set_title,
## set_content, set_small_icon_name, set_delay, set_interval / set_id, set_name,
## set_description, set_importance) et les signaux (initialization_completed,
## permission_granted, permission_denied). Un écart éventuel se corrige ici, sans
## toucher au reste du jeu.

var _plugin: NotificationScheduler
var _on_ready: Callable
var _initialized: bool = false
var _has_permission: bool = false

## Appelé une fois par ReminderService. `on_ready` est rappelé dès que le plugin
## est initialisé ET la permission accordée : c'est le feu vert pour planifier.
func setup(on_ready: Callable) -> void:
	_on_ready = on_ready
	_plugin = NotificationScheduler.new()
	add_child(_plugin)
	_plugin.initialization_completed.connect(_on_initialized)
	_plugin.permission_granted.connect(_on_permission_granted)
	# Refus : on ne fait rien (principe directeur : jamais culpabilisant). Le
	# réglage de l'heure reste enregistré ; l'utilisateur pourra réautoriser plus
	# tard depuis les réglages système.
	_plugin.permission_denied.connect(func() -> void: pass)
	_plugin.initialize()

func _on_initialized() -> void:
	_initialized = true
	_plugin.create_notification_channel(
		NotificationChannel.new() \
			.set_id(ReminderService.CHANNEL_ID) \
			.set_name(ReminderService.CHANNEL_NAME) \
			.set_description(ReminderService.CHANNEL_DESCRIPTION) \
			.set_importance(NotificationChannel.Importance.DEFAULT)
	)
	# Permission demandée au premier lancement (Android 13+). Si déjà accordée
	# (lancements suivants), on enchaîne directement.
	if _plugin.has_post_notifications_permission():
		_has_permission = true
		_notify_ready()
	else:
		_plugin.request_post_notifications_permission()

func _on_permission_granted() -> void:
	_has_permission = true
	_notify_ready()

func _notify_ready() -> void:
	if _initialized and _has_permission and _on_ready.is_valid():
		_on_ready.call()

## Planifie une notification répétée. No-op tant que le plugin n'est pas prêt et
## la permission accordée — ReminderService peut donc appeler schedule() à tout
## moment (ex. changement d'heure) sans se soucier de l'ordre d'initialisation.
func schedule(id: int, channel_id: String, title: String, content: String, icon: String, delay: int, interval: int) -> void:
	if not (_initialized and _has_permission):
		return
	var data := NotificationData.new()
	data.set_id(id) \
		.set_channel_id(channel_id) \
		.set_title(title) \
		.set_content(content) \
		.set_small_icon_name(icon) \
		.set_delay(delay) \
		.set_interval(interval)
	_plugin.schedule(data)

func cancel(id: int) -> void:
	if _initialized:
		_plugin.cancel(id)
