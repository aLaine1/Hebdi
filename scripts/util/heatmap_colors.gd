extends RefCounted

## Pas de class_name : référencé via preload() dans ses deux consommateurs
## pour éviter le cache de classes globales qui traîne à réagir sur un
## script tout juste créé (déjà vu avec PlantPlaceholder).

## Dégradé rouge → orange/jaune → vert selon le taux de complétion
## (doc section 5 : 100% vert, X% dégradé jaune-orange, 0% rouge).

const COLOR_EMPTY := Color(1, 1, 1, 0.08)  # semaine future / sans donnée
const COLOR_RED := Color(0.82, 0.28, 0.28)
const COLOR_ORANGE := Color(0.9, 0.65, 0.2)
const COLOR_GREEN := Color(0.35, 0.75, 0.35)

static func for_rate(rate: float) -> Color:
	if rate <= 0.5:
		return COLOR_RED.lerp(COLOR_ORANGE, rate / 0.5)
	return COLOR_ORANGE.lerp(COLOR_GREEN, (rate - 0.5) / 0.5)
