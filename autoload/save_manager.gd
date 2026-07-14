extends Node

## Sauvegarde en JSON brut (pas une Resource typée) : un renommage de champ
## dans un script ne doit jamais rendre une sauvegarde existante illisible.

const SAVE_PATH := "user://save.json"
const SCHEMA_VERSION := 5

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
		# Économie du revamp récompenses (design_v3_reward_system.md) — voir
		# docs/reward_revamp_phase0_inspection.md.
		"gold_currency": 0,
		"inventory": {},               # variety_id -> quantité récoltée en stock
		"seed_shop": {},                # category_id -> {"locked": bool, "pending_rarity": int}
		"market": {"week_id": "", "prices": {}},  # prix figés pour la semaine ISO courante
		"quests": {"active": [], "completed": []},
		"achievements": {},             # achievement_id -> date de déblocage (String)
		"owned_accessories": [],        # accessory_id[] — jamais consommé, jamais vendable
		"odd_jobs": {"day": "", "job_id": "", "completed": false},  # petit boulot du jour (design v3 §8)
		"owned_decorations": [],        # decoration_id[] — jamais vendable, sink cosmétique pur
		"equipped_decorations": {},      # slot (int) -> decoration_id équipé
	}

## Étape par incrément de SCHEMA_VERSION, jamais rétroactive : une save migrée
## une fois ne repasse pas par une étape déjà appliquée à un run précédent.
func _migrate(raw: Dictionary) -> Dictionary:
	var version: int = int(raw.get("schema_version", 1))

	if version < 2:
		_migrate_v1_to_v2(raw)
		version = 2

	if version < 3:
		_migrate_v2_to_v3(raw)
		version = 3

	if version < 4:
		_migrate_v3_to_v4(raw)
		version = 4

	if version < 5:
		_migrate_v4_to_v5(raw)
		version = 5

	raw["schema_version"] = version

	# Filet de sécurité, pas un substitut à la migration versionnée ci-dessus :
	# une clé top-level manquante même à la version courante (save corrompue,
	# édition manuelle) ne doit jamais faire planter le jeu.
	for key in _default_data():
		if not raw.has(key):
			raw[key] = _default_data()[key]
	return raw

## V1 -> V2 : ajout de l'économie du revamp récompenses (Pièces d'or,
## inventaire, marché, graines boutique, quêtes, succès). Une save V1 n'a
## aucun de ces champs ; l'herbier et les badges V1 restent intacts tels
## quels (migrés en succès à la Phase 9, pas ici).
func _migrate_v1_to_v2(raw: Dictionary) -> void:
	raw["gold_currency"] = 0
	raw["inventory"] = {}
	raw["seed_shop"] = {}
	raw["market"] = {"week_id": "", "prices": {}}
	raw["quests"] = {"active": [], "completed": []}
	raw["achievements"] = {}

## V2 -> V3 : ajout de l'inventaire d'accessoires (design v3 §6), séparé de
## l'inventaire de plantes (jamais vendable, voir AccessoryService).
func _migrate_v2_to_v3(raw: Dictionary) -> void:
	raw["owned_accessories"] = []

## V3 -> V4 : ajout du petit boulot quotidien (design v3 §8), indépendant des
## 3 catégories principales.
func _migrate_v3_to_v4(raw: Dictionary) -> void:
	raw["odd_jobs"] = {"day": "", "job_id": "", "completed": false}

## V4 -> V5 : ajout des décorations de jardin (design v3 §9), sink cosmétique
## sans impact gameplay.
func _migrate_v4_to_v5(raw: Dictionary) -> void:
	raw["owned_decorations"] = []
	raw["equipped_decorations"] = {}
