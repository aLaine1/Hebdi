class_name AccessoryDef
extends Resource

## Accessoire de personnalisation (ruban, panier, emballage...), design v3 §6.
## Achetable en boutique, rattaché à un bouquet/panier (Phase 3) pour un bonus
## de valeur de vente et pour répondre aux exigences des quêtes client (§7) —
## non revendable une fois acheté (règle anti-abus, design v3 §3).

@export var id: String = ""
@export var display_name: String = ""
@export var cost_gold: int = 0
## Bonus multiplicatif cumulé avec le multiplicateur de diversité (design v3
## §4/§6) — volontairement borné pour rester modéré, jamais la stratégie
## dominante face à la diversité de récolte.
@export_range(1.10, 1.30, 0.01) var bonus_multiplier: float = 1.10
## Tag libre (couleur/type) utilisé pour matcher les critères de quête client
## (ex. "ruban rouge") — pas d'enum fermé, les quêtes le comparent en texte.
@export var tag: String = ""
