class_name SpriteLibrary
extends RefCounted

## Chargement des sprites de plantes PAR CONVENTION de chemin (pas de scan de
## dossier — fiable sur export Android, cf. ContentDB) :
##   res://assets/sprites/<variety_id>/stage_<n>.png
##   res://assets/sprites/<variety_id>/name.txt
##
## Retourne null/"" si le fichier n'existe pas → le rendu retombe sur le dessin
## procédural (voir plant_placeholder.gd) et PlantVarietyDef retombe sur l'id
## technique. Ainsi l'app reste fonctionnelle sans aucun asset déposé, et
## chaque sprite/nom déposé apparaît automatiquement sans toucher au code.
##
## Cahier des charges des images : docs/sprite_spec.md.

## Convention principale : "stage_<n>.png". On tolère aussi "stage<n>.png" (sans
## underscore), variante fréquente à la génération — pour éviter que des images
## bien déposées ne s'affichent pas à cause d'un simple souci de nommage.
const _PATH_FORMATS: Array[String] = [
	"res://assets/sprites/%s/stage_%d.png",
	"res://assets/sprites/%s/stage%d.png",
]
const _NAME_PATH := "res://assets/sprites/%s/name.txt"
const _RARITY_PATH := "res://assets/sprites/%s/rarity.txt"

## Caches par clé (y compris les absences, mémorisées comme null/"") pour
## éviter de refaire des accès disque à chaque redraw.
static var _cache: Dictionary = {}
static var _name_cache: Dictionary = {}
static var _rarity_cache: Dictionary = {}

static func get_stage_texture(variety_id: String, stage: int) -> Texture2D:
	if variety_id.is_empty() or stage < 1:
		return null
	var key := "%s/%d" % [variety_id, stage]
	if _cache.has(key):
		return _cache[key]
	var texture: Texture2D = null
	for fmt in _PATH_FORMATS:
		var path: String = fmt % [variety_id, stage]
		if ResourceLoader.exists(path):
			texture = load(path)
			break
	_cache[key] = texture
	return texture

## Vrai si au moins un sprite existe pour cette variété (stade 1) — utile pour
## décider silhouette réelle vs générique, si besoin plus tard.
static func has_sprites(variety_id: String) -> bool:
	return get_stage_texture(variety_id, 1) != null

## Large marge sur le catalogue prévu (~50 fleurs/fruits-légumes, ~12 arbres —
## voir docs/sprite_spec.md) : sonder jusqu'à 200 id par préfixe coûte quelques
## ResourceLoader.exists() de plus au démarrage, largement absorbé par le cache.
const _MAX_VARIETIES_PROBED := 200

## Découvre les variety_id existants pour un préfixe ("flower", "vegetable",
## "tree") en sondant assets/sprites/<prefix>_001, _002, ... par
## ResourceLoader.exists (pas de scan de dossier, cf. note en tête de fichier —
## DirAccess.list_dir_begin() ne fonctionne pas de façon fiable sur Android).
## Permet d'ajouter une variété en déposant simplement son dossier de sprites,
## sans .tres à créer ni manifeste à mettre à jour — voir ContentDB.
static func discover_variety_ids(prefix: String) -> Array[String]:
	var ids: Array[String] = []
	for i in range(1, _MAX_VARIETIES_PROBED + 1):
		var id := "%s_%03d" % [prefix, i]
		if has_sprites(id):
			ids.append(id)
	return ids

## Nom affiché de la variété, lu par convention dans
## assets/sprites/<variety_id>/name.txt (une ligne de texte). Évite de retaper
## le nom à la main dans chaque PlantVarietyDef.tres : il vit au même endroit
## que les sprites, déposé en même temps qu'eux. Retourne "" si le fichier est
## absent (variété pas encore nommée/illustrée) — voir
## PlantVarietyDef.get_display_name() pour le repli sur l'id technique.
static func get_display_name(variety_id: String) -> String:
	if variety_id.is_empty():
		return ""
	if _name_cache.has(variety_id):
		return _name_cache[variety_id]
	var display_name := ""
	var path: String = _NAME_PATH % variety_id
	# FileAccess.file_exists (pas ResourceLoader.exists) : name.txt n'est pas un
	# type de Resource Godot, juste un fichier brut embarqué dans le PCK.
	if FileAccess.file_exists(path):
		var file := FileAccess.open(path, FileAccess.READ)
		if file:
			display_name = file.get_as_text().strip_edges()
	_name_cache[variety_id] = display_name
	return display_name

## Contenu brut de rarity.txt ("commune", "peu_commune", "rare", "epique"),
## déposé au même endroit que name.txt/stage_N.png. Retourne "" si absent —
## voir PlantVarietyDef.rarity_from_string() pour le repli sur COMMON.
static func get_rarity_string(variety_id: String) -> String:
	if variety_id.is_empty():
		return ""
	if _rarity_cache.has(variety_id):
		return _rarity_cache[variety_id]
	var rarity := ""
	var path: String = _RARITY_PATH % variety_id
	if FileAccess.file_exists(path):
		var file := FileAccess.open(path, FileAccess.READ)
		if file:
			rarity = file.get_as_text().strip_edges()
	_rarity_cache[variety_id] = rarity
	return rarity
