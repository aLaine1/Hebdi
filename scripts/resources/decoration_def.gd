class_name DecorationDef
extends Resource

## Décoration de personnalisation du jardin (design v3 §9) : sink cosmétique
## sans AUCUN impact gameplay, achat plus onéreux que les accessoires. Un
## "slot" regroupe les options mutuellement exclusives (une seule clôture
## équipée à la fois, par exemple) — voir DecorationService.equip.
enum Slot { FENCE, PATH, THEME }

const _SLOT_KEYS := ["fence", "path", "theme"]

@export var id: String = ""
@export var display_name: String = ""
@export var cost_gold: int = 0
@export var slot: Slot = Slot.FENCE

## Clé STRING pour un slot (jamais l'enum int directement) : les clés de
## Dictionary sauvegardées en JSON doivent être des chaînes — JSON.stringify
## convertirait silencieusement une clé int en string au premier
## enregistrement, ce qui casserait une comparaison faite avec l'enum après
## un rechargement (int 0 != string "0"). Voir DecorationService.
static func slot_key(for_slot: Slot) -> String:
	return _SLOT_KEYS[for_slot]
