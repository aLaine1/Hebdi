extends Node

## Sauvegarde en JSON brut (pas une Resource typée) : un renommage de champ
## dans un script ne doit jamais rendre une sauvegarde existante illisible.

const SAVE_PATH := "user://save.json"
const SCHEMA_VERSION := 1

var data: Dictionary = {}

## Désactivé par les tests (voir tests/) pour rester hermétique : ils manipulent
## `data` en mémoire sans jamais écrire ni écraser le vrai user://save.json.
var _persistence_enabled: bool = true

func _ready() -> void:
	load_data()

func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		data = _default_data()
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	data = _migrate(parsed) if typeof(parsed) == TYPE_DICTIONARY else _default_data()

func save_data() -> void:
	if not _persistence_enabled:
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "\t"))
	file.close()

## Mode développeur : repart d'une sauvegarde vierge.
func reset() -> void:
	data = _default_data()
	save_data()

func _default_data() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"categories": {},
		"herbarium": [],
		"weekly_history": {},
		"badges": {},
		"badge_currency": 0,
		"rewards_redeemed": [],
		"settings": {"reminder_hour": 19, "reminder_minute": 0},
	}

func _migrate(raw: Dictionary) -> Dictionary:
	# TODO: ajouter une étape par incrément de SCHEMA_VERSION quand le schéma évolue.
	if not raw.has("schema_version"):
		raw["schema_version"] = SCHEMA_VERSION
	for key in _default_data():
		if not raw.has(key):
			raw[key] = _default_data()[key]
	return raw
