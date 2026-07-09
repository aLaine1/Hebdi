extends Node

## Rappel doux quotidien (doc section 8). Godot core n'a pas d'API de
## notification locale : ce service isole le plugin Android
## (cengiz-pz « Notification Scheduler ») du reste du jeu.
##
## AUCUNE référence directe aux classes du plugin ici : tout ce qui touche au
## plugin vit dans reminder_backend_android.gd, chargé par chemin UNIQUEMENT sur
## Android (et seulement si le plugin est installé). Résultat : en éditeur, sur
## desktop, ou tant que le plugin n'est pas installé, ce service reste
## parfaitement fonctionnel — le réglage de l'heure se sauvegarde toujours, seule
## l'émission réelle de la notification est absente (no-op propre).

const BACKEND_PATH := "res://autoload/reminder_backend_android.gd"
const DAY_SECONDS := 86400

## Un identifiant fixe : replanifier écrase toujours le même rappel plutôt que
## d'en empiler un nouveau (voir _reschedule).
const REMINDER_ID := 1
const CHANNEL_ID := "daily_reminder"
const CHANNEL_NAME := "Rappel quotidien"
const CHANNEL_DESCRIPTION := "Un petit rappel pour prendre soin de ton jardin."
const ICON_NAME := "ic_stat_reminder"

## Ton volontairement non culpabilisant (doc section 8 : « Ta parcelle t'attend »
## plutôt que « Tu n'as encore rien fait »).
const TITLE := "Ton jardin t'attend 🌱"
const CONTENT := "Un petit geste aujourd'hui fait pousser ta plante de la semaine."

var reminder_hour: int = 19
var reminder_minute: int = 0

var _backend: Node = null

func _ready() -> void:
	var settings: Dictionary = SaveManager.data.get("settings", {})
	reminder_hour = settings.get("reminder_hour", reminder_hour)
	reminder_minute = settings.get("reminder_minute", reminder_minute)

	_backend = _make_backend()
	if _backend:
		# Le backend rappelle _reschedule quand le plugin est initialisé ET la
		# permission accordée (demandée au premier lancement) : on ne planifie
		# jamais avant d'avoir le droit d'émettre.
		_backend.setup(_reschedule)

func set_reminder_time(hour: int, minute: int) -> void:
	reminder_hour = hour
	reminder_minute = minute
	SaveManager.data["settings"]["reminder_hour"] = hour
	SaveManager.data["settings"]["reminder_minute"] = minute
	SaveManager.save_data()
	_reschedule()

## Annule le rappel précédent et en (re)planifie un à la prochaine occurrence de
## l'heure choisie, répété chaque jour. Sans backend (desktop, plugin absent, ou
## permission refusée), c'est un no-op : le réglage reste seulement enregistré.
func _reschedule() -> void:
	if _backend == null:
		return
	_backend.cancel(REMINDER_ID)
	_backend.schedule(
		REMINDER_ID, CHANNEL_ID, TITLE, CONTENT, ICON_NAME,
		_seconds_until_next(reminder_hour, reminder_minute), DAY_SECONDS
	)

## Délai en secondes jusqu'à la prochaine occurrence de hh:mm, calculé sur
## l'HORLOGE MURALE locale (Time.get_datetime_dict_from_system) — surtout pas
## get_ticks_msec, qui compte depuis le démarrage de l'appareil et n'a aucun
## rapport avec l'heure du jour. Si l'heure visée est déjà passée aujourd'hui,
## on vise le lendemain.
func _seconds_until_next(hour: int, minute: int) -> int:
	var now := Time.get_datetime_dict_from_system()
	var now_sod: int = now["hour"] * 3600 + now["minute"] * 60 + now["second"]
	var target_sod: int = hour * 3600 + minute * 60
	var delay: int = target_sod - now_sod
	if delay <= 0:
		delay += DAY_SECONDS
	return delay

## Instancie le backend plugin uniquement sur Android et seulement si le script
## existe (donc si le plugin a été installé). Ailleurs -> null -> mode no-op.
func _make_backend() -> Node:
	if OS.get_name() != "Android":
		return null
	if not ResourceLoader.exists(BACKEND_PATH):
		return null
	var backend: Node = load(BACKEND_PATH).new()
	add_child(backend)
	return backend
