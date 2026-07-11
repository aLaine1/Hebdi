class_name SpriteLibrary
extends RefCounted

## Chargement des sprites de plantes PAR CONVENTION de chemin (pas de scan de
## dossier — fiable sur export Android, cf. ContentDB) :
##   res://assets/sprites/<variety_id>/stage_<n>.png
##
## Retourne null si le sprite n'existe pas → le rendu retombe sur le dessin
## procédural (voir plant_placeholder.gd). Ainsi l'app reste jolie sans aucun
## sprite, et chaque image déposée apparaît automatiquement.
##
## Cahier des charges des images : docs/sprite_spec.md.

const _PATH_FORMAT := "res://assets/sprites/%s/stage_%d.png"

## Cache par chemin (y compris les absences, mémorisées comme null) pour éviter
## de refaire un ResourceLoader.exists à chaque redraw.
static var _cache: Dictionary = {}

static func get_stage_texture(variety_id: String, stage: int) -> Texture2D:
	if variety_id.is_empty() or stage < 1:
		return null
	var path := _PATH_FORMAT % [variety_id, stage]
	if _cache.has(path):
		return _cache[path]
	var texture: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_cache[path] = texture
	return texture

## Vrai si au moins un sprite existe pour cette variété (stade 1) — utile pour
## décider silhouette réelle vs générique, si besoin plus tard.
static func has_sprites(variety_id: String) -> bool:
	return get_stage_texture(variety_id, 1) != null
