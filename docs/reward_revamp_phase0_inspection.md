# Revamp récompenses/progression — Inspection préalable (avant Phase 0)

> Fait suite à la passation `claude_code_handoff_reward_revamp.md` et à
> `design_v3_reward_system.md` (non versionnés dans ce repo, fournis en dehors).
> Ce document répond au point "Avant de commencer, inspecter et documenter"
> de la passation : contenu réel de `content_db.gd`, du service de rollover,
> de `PlantVarietyDef`, du format de sauvegarde/migration, et de la structure
> de test — avant toute modification.

## 1. `content_db.gd`, service de rollover, `PlantVarietyDef`

**[autoload/content_db.gd](../autoload/content_db.gd)** charge le contenu
"authored" une fois au démarrage :
- Catégories/récompenses/badges : chemins **en dur** (`CATEGORY_PATHS`,
  `REWARD_PATHS`, `BADGE_PATHS`) — le scan de dossier est explicitement évité
  (cassé sur build Android exporté).
- Variétés : **pas de manifeste** — sondées dynamiquement via
  `SpriteLibrary.discover_variety_ids(prefix)`, qui teste
  `assets/sprites/<prefix>_001, _002, ...` par `ResourceLoader.exists`.
  Ajouter une variété = déposer un dossier de sprites, aucun `.tres` à créer.
  → Pour la **rareté** (Phase 0), rester sur une convention fichier (ex. un
  `rarity.txt` à côté de `name.txt`) plutôt qu'introduire un manifeste séparé,
  pour ne pas casser ce point fort.

**Rollover : [autoload/habit_service.gd](../autoload/habit_service.gd)** —
pas de classe séparée, c'est le moteur de règles complet (croissance, badges,
herbier, heatmap).
- **Point d'accroche Inventaire (Phase 1)** : `_apply_watering()` (l.133-164)
  — le stade final est détecté l.144 (`state["stage"] == category_def.max_stage`)
  et l'entrée Herbier est écrite l.159-161 (`_record_herbarium_entry`).
  L'ajout à l'inventaire doit se brancher **au même endroit, en parallèle**,
  sans toucher à la logique Herbier existante.
- **Point d'accroche graines rares (Phase 4)** : `_new_cycle_state()`
  (l.355-383) est la fonction de tirage — l.377 :
  `pool[randi() % pool.size()].id`. C'est ici qu'il faudra brancher "si une
  graine a été achetée en attente, la planter à la place du tirage".
  Le tirage exclut déjà les variétés complètes de l'Herbier du pool
  (l.360-367) — logique de collection déjà en place, à ne pas dupliquer.
- Badge actuel (`_check_badge`, l.328-337) : crédité dès
  `state["complete_cycles_count"] >= badge.threshold`, incrémente
  `SaveManager.data["badges"]` et `badge_currency`. C'est ce mécanisme à
  migrer en Succès (Phase 9).

**[scripts/resources/plant_variety_def.gd](../scripts/resources/plant_variety_def.gd)**
: minimal — `id`, `category_id`, `season` (vide en V1, prévu V2). **Aucun
champ rareté actuellement** → à ajouter en Phase 0.

## 2. Format JSON de sauvegarde + migration

**[autoload/save_manager.gd](../autoload/save_manager.gd)** : JSON brut (pas
de Resource typée), volontairement — un renommage de champ ne doit jamais
rendre une save illisible.

Schéma actuel (`_default_data()`, l.39-49) :
```
schema_version, categories{}, herbarium[], weekly_history{},
badges{}, badge_currency, rewards_redeemed[], settings{}
```

**Migration actuelle très simple** (`_migrate()`, l.51-58) : pas de vraies
étapes versionnées, juste un remplissage des clés manquantes avec les valeurs
par défaut. `SCHEMA_VERSION = 1`, jamais bumpé depuis.

**Point d'attention pour la Phase 0** : ce pattern suffit pour ajouter des
champs simples (monnaie, inventaire vide, etc.) mais il faut bumper
`SCHEMA_VERSION` et ajouter une vraie branche `if raw["schema_version"] < 2: ...`
plutôt que de continuer à ne compter que sur le remplissage par défaut —
sinon impossible de distinguer une save V1 jamais migrée d'une save V2 avec
un champ effacé par erreur.

Champ à reverser sans perte (Phase 9) : `badges{}` + `badge_currency`
(monnaie unique fongible actuelle) → `achievements{}` équivalents.

## 3. `tests/RunTests.tscn` et structure de test

- Scène triviale : un seul `Node` avec script
  [tests/run_tests.gd](../tests/run_tests.gd).
- Suites déclarées **en dur** dans `SUITES: Array` (l.8-12) — brancher un
  nouveau test = ajouter un `preload()` à ce tableau.
- Chaque suite hérite de [tests/test_case.gd](../tests/test_case.gd)
  (`RefCounted`), méthodes `test_*`, assertions `eq()`/`is_true()`.
- Pattern déterministe réutilisable tel quel pour la Phase 2 (marché) :
  `IsoWeek._set_fixed_now(y, m, d)` + `SaveManager.reset()` +
  `SaveManager._persistence_enabled = false` (déjà désactivé globalement par
  le runner — aucun test n'écrit le vrai save).
- `HabitService.dev_force_water()` contourne la limite d'1 arrosage/jour pour
  les tests — pattern à réutiliser pour tout nouveau flux à limite similaire.

## Mode développeur existant

[scenes/settings/settings.gd](../scenes/settings/settings.gd) : toggle
`dev_mode` + 4 boutons (avancer semaine/mois/cycle, reset), cachés hors mode
dev via `_dev_buttons: Array[Button]`. Gabarit à copier pour les futurs
outils inventaire/monnaie/marché/quêtes (Phase 10).

## Boutique actuelle (à remplacer, Phase 5/10)

[scenes/shop/shop.gd](../scenes/shop/shop.gd) : échange `badge_currency`
contre `RewardDef` (tier petit/moyen/grand, `badge_cost`). Écran simple,
réutilisable comme gabarit pour la boutique accessoires/graines.

## Conclusion

Aucune surprise bloquante par rapport aux hypothèses de la passation. Le
point le plus notable est la migration de save trop simpliste (pas de vraies
étapes versionnées), à muscler dès la Phase 0.
