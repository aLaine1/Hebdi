# Document de design v5 — Hebdi

> **À propos de cette version.** Ce document remplace intégralement
> `design_v2.md`, `design_v3_reward_system.md`, `design_v4_economy_audit.md`
> et `design_v4_economy_rebalance.md`. Il décrit **l'application telle qu'elle
> est réellement implémentée aujourd'hui**, en partant du principe que tout ce
> qui est codé et testé est une décision actée — les documents précédents
> retracent *comment* on y est arrivé (utile pour l'historique), Design_v5
> décrit *où on en est*. Ce qui reste à faire est marqué **[À FAIRE]**, ce qui
> est délibérément non calibré est marqué **[POINT OUVERT]**.

---

## 1. Vision

Une application mobile simple et légèrement ludique pour aider à accomplir des
tâches quotidiennes (sport, apprentissage, loisirs), en particulier le soir en
rentrant du travail. Le cœur de l'expérience : chaque habitude tenue fait
grandir une plante dans une **petite ferme/jardin**, que l'on collectionne
dans un **herbier**. Les récoltes alimentent une **économie interne à
plusieurs couches** — inventaire, marché, ateliers de composition, boutique —
et les accomplissements notables se vitrinisent en **succès**, purement
collectionnables.

Positionnement inchangé : plus simple qu'Habitica (pas de configuration
lourde, pas de RPG complexe), plus riche qu'un tracker minimaliste (Streaks,
Loop), dans l'esprit de Habits Garden / Finch mais avec une collection à
plusieurs dimensions et un petit commerce à gérer en toile de fond.

**Principe directeur : jamais punitif.** Aucune mécanique ne fait perdre
quelque chose d'acquis. La motivation vient de la progression et de la
collection, pas de la peur de perdre. Ce principe est respecté partout : pas
de « mort » de plante, une semaine ratée n'annule aucun progrès et s'affiche
simplement `0/3` dans le suivi (un fait, pas une punition), un petit boulot
ignoré ne coûte rien, une vente n'est jamais désavantageuse par rapport à une
autre décomposition de la même récolte (voir §9.3).

> **Historique.** La v2 faisait des « vraies récompenses » (échanger des
> badges contre un café, une sortie, un achat) un pilier central de la
> vision. Design v3 a mis ce mécanisme de côté au profit de l'économie à
> pièces d'or décrite ici, en le qualifiant de temporaire. Plusieurs
> itérations plus tard, le sujet n'a jamais été repris et l'économie interne
> (marché/atelier/boutique/succès) s'est développée sans lui : **ce pilier
> est retiré de la vision** à partir de Design_v5 (voir §17 pour ce qu'il
> reste en code).

---

## 2. Catégories et mapping

Trois catégories indépendantes, affichées comme trois **parcelles** en
parallèle, chacune avec sa propre plante en cours. **Ordre d'affichage fixe
partout** (parcelles, onglets Herbier, colonnes Suivi) : Sport → Activité →
Leçon — défini par `CATEGORY_PATHS` ([content_db.gd](autoload/content_db.gd))
et l'ordre des parcelles dans [Garden.tscn](scenes/garden/Garden.tscn).

| Catégorie (`id`) | Élément cultivé | Type de cycle | Fréquence cible (suivi) |
|---|---|---|---|
| Sport (`sport`) | Fleurs 🌸 | Hebdomadaire | 3× / semaine |
| Activité (`activity`) | Fruits & légumes 🥕 | Hebdomadaire | 2× / semaine |
| Leçon (`lesson`) | Arbres 🌳 | **Mensuel** | 1× / semaine |

La *fréquence cible* ne sert qu'au tableau de suivi (heatmap couleur) : elle
est indépendante de la mécanique de pousse.

**[V2]** 4e catégorie bien-être/sommeil (élevage d'animaux) : toujours non
prévue à court terme, les 3 catégories restent en dur dans le chargement du
contenu. Les **petits boulots** (§14) couvrent partiellement ce besoin sans
être une vraie catégorie de croissance.

---

## 3. Mécanique de croissance

### 3.1 Cycles, stades et unité d'arrosage

Une règle unique gouverne la pousse pour les deux échelles de cycle : **1
arrosage = +1 stade**, jusqu'au cap de la catégorie (`category_def.max_stage`) ;
l'arrosage suivant donne de l'engrais.

| | Fleurs (Sport) | Fruits (Activité) | Arbre (Leçon) |
|---|---|---|---|
| Type de cycle | Hebdo | Hebdo | **Mensuel** |
| Durée d'un cycle | 1 semaine ISO | 1 semaine ISO | 1 mois calendaire (suivi par semaines ISO écoulées) |
| Unité d'un « arrosage » | 1 jour | 1 jour | 1 semaine |
| Nombre de stades (`max_stage`) | **3** | **2** | **4** |
| Arrosage max | 1 / jour | 1 / jour | 1 / semaine |

Implémenté dans [`habit_service.gd`](autoload/habit_service.gd) :
`complete_today(category_id)` refuse tout second arrosage sur la même
période (`periods_watered.has(period_id)`), `_apply_watering` incrémente le
stade jusqu'au cap puis bascule en branche « engrais ».

### 3.2 Gestion du surplus et « dorure »

Pour éviter l'impression d'effort perdu au-delà du cap de stades, l'arrosage
excédentaire donne un **bonus doré** (cadre doré dans l'herbier, particules
dorées et pastilles de progression dorées dans le jardin). L'origine du bonus
**dépend du type de cycle** (`_is_gilded`) :

- **Fleurs & fruits (Sport, Activité)** : chaque arrosage au-delà du stade
  final donne un **engrais** (`state["fertilizer"] = 1`, plafonné à 1 — la
  dorure est binaire, jamais cumulable). Un fruit se complète à **2/2**, puis
  un 3ᵉ arrosage bonus dore ses 2 pastilles.
- **Arbre (Leçon)** : le bonus doré devient un **objectif secret de
  régularité** (`_completed_in_consecutive_weeks`) : les 4 semaines qui ont
  fait grandir l'arbre se sont **suivies sans interruption** (semaine ISO
  consécutive à chaque arrosage).

### 3.3 Approvisionnement de l'inventaire à la complétion

Une plante qui atteint son **stade final** crédite l'inventaire (§7),
indépendamment de l'Herbier :

- **2 exemplaires** d'un coup à la complétion du cycle.
- **+1 exemplaire supplémentaire** (3 au total) si l'arrosage bonus
  (engrais) est ajouté ensuite — une seule fois par cycle, jamais recrédité
  à un arrosage dev répété.

Le badge/succès de récolte (`total_harvests`, voir §15) est incrémenté au même
moment, à vie, jamais décrémenté.

### 3.4 Semaine/cycle raté ou incomplet

- Aucune perte, aucune « mort » de plante.
- En dessous du cap, la plante reste bloquée à son stade atteint.
- Une plante **au moins au stade 1** rejoint l'herbier en fin de cycle,
  marquée « incomplète » si elle n'a pas atteint son stade final. Une plante
  **jamais arrosée (stade 0)** n'est pas considérée comme « rencontrée » :
  elle reste verrouillée dans l'herbier.
- Une variété incomplète peut être **complétée plus tard** si l'utilisateur
  retombe dessus par tirage aléatoire (les incomplètes restent dans le pool).
- Les semaines manquées sont comblées automatiquement dans le tableau de
  suivi à `0/cible` (`_backfill_skipped_weeks`, `_sync_heatmap_weeks` pour le
  cas mensuel) — jamais punitif, juste un fait affiché.

---

## 4. Système de collection — l'Herbier

- Une grille **par catégorie** (onglets façon tab-bar, boutons stylés avec
  les styleboxes `tab_selected`/`tab_unselected` du thème — jamais de gros
  boutons pleins), affichant **toutes** les variétés de la collection.
- Compteur `X / Total` par catégorie (ne compte que les variétés révélées).
- Chaque case part **verrouillée** (silhouette générique, nom masqué « ??? »).
  Le **sprite** et le **nom** se révèlent séparément :
  - dès qu'une variété est **rencontrée** (stade > 0), le **sprite réel**
	suit la progression en direct (mis à jour à chaque nouveau stade) ;
  - le **nom** reste masqué « ??? » (façon Pokédex) tant que la variété n'a
    pas atteint son **stade final**.
- Une case complétée affiche le nom, le meilleur stade atteint, et un
  **cadre** : argent (`complete_frame.tres`, complet) ou **or**
  (`complete_frame_gold.tres`, complet + doré). Redécouvrir une variété met
  à jour son meilleur stade sans jamais régresser ni dupliquer l'entrée.

### 4.1 Contenu actuel vs cible

- **Cible long terme (inchangée) : ~50 variétés de fleurs, ~50 de fruits &
  légumes, ~12 arbres** (1 par mois → collection annuelle). À raison d'1
  nouvelle graine par cycle, la collection complète d'une catégorie prend
  ~1 an.
- **État actuel [À FAIRE — production de contenu en cours]** :

  | Catégorie | Variétés live | Communes | Peu commune | Rare | Légendaire |
  |---|---|---|---|---|---|
  | Fleurs (sport) | 10 | 7 | 1 | 1 | 1 |
  | Légumes (activity) | 8 | 5 | 1 | 1 | 1 |
  | Arbres (lesson) | 4 | 4 | 0 | 0 | 0 |

- **Pipeline de sprites terminé et en production** : les variétés ne sont
  plus authored en `.tres` une par une — `ContentDB._discover_varieties()`
  découvre automatiquement toute variété par convention de dossier
  (`assets/sprites/<flower|vegetable|tree>_NNN/stage_N.png`, `name.txt`,
  `rarity.txt` optionnel → défaut Commune). Ajouter une variété = déposer un
  dossier de sprites, aucun code à toucher. Repli procédural (formes
  dessinées au runtime, `PlantPlaceholder`) tant qu'un sprite manque.

### 4.2 Tirage de la graine

- **Aléatoire uniforme** parmi les variétés **communes** non encore
  complétées de la catégorie (`_draw_common_variety`). Une variété commune
  déjà complète sort du pool ; une incomplète peut retomber. Si toutes sont
  complètes, le tirage repioche dans l'ensemble des communes.
- Les raretés supérieures (peu commune/rare/légendaire) ne sortent **jamais**
  de ce tirage gratuit — uniquement via une graine achetée en boutique (§10).

### 4.3 Collections saisonnières **[V2]**

Toujours non implémenté. Le champ `season` n'existe plus explicitement dans
le nouveau pipeline de découverte automatique — à réintroduire si le sujet
revient (probablement via un sous-dossier ou un tag dans `name.txt`/dossier
dédié).

---

## 5. Tableau de suivi (Tracker)

Vue permanente façon « raid tracker » ([Tracker.tscn](scenes/tracker/Tracker.tscn)) :
un **tableau** avec **une ligne par semaine ISO** de l'année en cours et
**une colonne par catégorie**. Chaque cellule est colorée selon le taux de
complétion et affiche le compte brut `X/Y`.

| Complétions / semaine | Couleur |
|---|---|
| 100 % | Vert |
| Intermédiaire | Dégradé jaune → orange |
| 0 % | Rouge |
| Semaine future / sans donnée | Case grisée (`Palette.SURFACE` + bordure) |

Les lignes de toute l'année sont générées à l'avance et grisées tant
qu'aucune donnée n'existe ; la vue se cale automatiquement sur la semaine
courante à l'ouverture. L'historique se remplit tout seul, y compris pour les
semaines où l'app est restée fermée et pour les catégories à cycle mensuel
(une entrée par semaine ISO écoulée, indépendamment de la fin du mois).

---

## 6. Économie — vue d'ensemble

Depuis design v3, la monnaie unique de badge a été remplacée par une
**économie à plusieurs couches**, payée en **Pièces d'or** :

```
Jardin (récolte) ──► Inventaire ──► Marché (vente à l'unité)
						  │                    ▲
						  └──► Atelier (bouquet/panier) ──┘
									   │
								Quêtes client (récompense fixe)

Pièces d'or ──► Boutique : Graines de rareté / Accessoires / Décorations
Petits boulots (quotidien) ──► Pièces d'or (fixe)
Succès ──► aucune Pièce d'or, vitrine pure (lit l'économie, n'y contribue pas)
```

**Règle anti-abus (inchangée depuis v3)** : tout ce qui est **acheté** en
boutique (graines, accessoires, décorations) n'est **jamais revendable** —
seul ce qui est **récolté** dans le jardin peut être vendu. Les
accessoires/décorations n'entrent jamais dans `InventoryService`.

`gold_currency` démarre à **0** pour une nouvelle sauvegarde. Aucun plafond
haut ou bas n'est codé — seuls les points de dépense vérifient
`gold_currency >= coût` avant de décrémenter. `SaveManager.add_gold()` est le
seul point d'entrée des **gains** et incrémente en parallèle
`stats.total_gold_earned` (cumul à vie, jamais affecté par une dépense — sert
de condition de succès, §15).

---

## 7. Inventaire

- Chaque plante qui atteint son **stade final** rejoint l'inventaire comme
  item consommable (en plus de mettre à jour l'Herbier, jamais affecté par
  ce qui suit) — voir §3.3 pour le détail de crédit (2, puis +1 à l'engrais).
- Consommé par la vente au marché (§8), la composition d'un bouquet/panier
  (§9) ou la remise à un client (§13).
- Vendre ou utiliser la dernière copie d'une variété **ne retire rien** de
  l'Herbier.

---

## 8. Marché (vente à l'unité)

[`market_service.gd`](autoload/market_service.gd) — le Marché ne sert
**qu'à l'achat de graines/accessoires/décorations** ; la vente à l'unité de
récolte a été retirée de l'écran Marché et n'existe plus que via l'Atelier
(bouquet/panier, §9). Le prix par variété reste néanmoins calculé ici et
consommé par `BouquetService`/l'Atelier :

- **Prix de base par rareté** [POINT OUVERT — jamais recalibré depuis
  l'audit v4] : Commune 10, Peu commune 20, Rare 40, Légendaire 80.
- **Fluctuation hebdomadaire ±20 %** : tirage déterministe par (semaine ISO,
  variété) — `RandomNumberGenerator` seedé par `hash("week_id:variety_id")`,
  `randf_range(0.8, 1.2)`. Aucune mémoire, aucune réaction aux ventes du
  joueur (volontairement simple : pas d'anxiété « je dois vendre avant que ça
  baisse », pas de stratégie d'abus achat/revente).
- Recalculée une fois par semaine ISO à la première lecture (pas de timer).

---

## 9. Atelier — bouquets et paniers

Écran [Atelier.tscn](scenes/atelier/Atelier.tscn) : deux cartes d'entrée,
**Bouquet** (Sport/fleurs) et **Panier** (Activité/légumes) — pas de
composition pour les arbres (Leçon), qui ne se vendent qu'à l'unité au
Marché.

### 9.1 Composition

- 2 à 4 plantes (`BouquetService.MIN_ITEMS = 2`, `MAX_ITEMS = 4`) d'une même
  catégorie, assemblées depuis l'inventaire dans
  [CompositionPopup.tscn](scenes/atelier/CompositionPopup.tscn).
- **Composition libre**, y compris plusieurs fois la même variété.
- Interaction : la grille d'ingrédients possédés est une grille d'icônes où
  **taper sur une case fait cycler sa quantité sélectionnée** (0→1→2→…→stock
  possédé→0), plafonnée par `MAX_ITEMS` au total sur toute la composition —
  pas de toggle binaire (impossible d'atteindre le minimum de 2 avec une
  seule variété en stock) ni de boutons +/- séparés.
- Une composition d'**1 seule plante n'est plus vendable du tout** :
  `MIN_ITEMS = 2` est vérifié dans `is_valid_composition`, donc hérité par
  `QuestService.matches`/`complete_quest`.

### 9.2 Valeur

```
valeur = (Σ prix marché courant de chaque plante)
		 × pénalité de répétition (§9.3)
		 × bonus de diversité (§9.3)
		 × bonus accessoire (§11, ×1.00 par défaut)
```

Implémenté dans `BouquetService.compute_value`.

### 9.3 Diversité — barème actuel (réécrit par design v4)

Deux effets multiplicatifs distincts et cumulables :

**Pénalité de répétition — plate** (`_SAME_VARIETY_PENALTY = 0.8`) :
s'applique **une seule fois** dès qu'au moins une variété apparaît en
plusieurs exemplaires, peu importe le nombre de doublons ou de variétés
concernées.

**Bonus de diversité**, indexé sur le nombre de variétés **distinctes** :

| Variétés distinctes | Bonus |
|---|---|
| 1 | ×1.00 (neutre — la pénalité s'en charge déjà) |
| 2 | ×1.00 |
| 3 | ×1.15 |
| 4 | ×1.30 |

| Composition | Distinctes | Pénalité répétition | Bonus diversité | Multiplicateur total |
|---|---|---|---|---|
| 4× A (identique) | 1 | ×0.8 | ×1.00 | **×0.8** |
| 2× A + 1× B | 2 | ×0.8 | ×1.00 | **×0.8** |
| A + B (1 chacune) | 2 | ×1.00 | ×1.00 | **×1.00** |
| A + B + C | 3 | ×1.00 | ×1.15 | **×1.15** |
| 2× A + B + C | 3 | ×0.8 | ×1.15 | **×0.92** |
| A + B + C + D | 4 | ×1.00 | ×1.30 | **×1.30** |

> **Pourquoi une pénalité plate et pas dégressive.** Une première version
> pénalisait chaque exemplaire en trop (0.8² pour 3 identiques, 0.8³ pour 4).
> Mathématiquement, toute pénalité qui décroît avec la quantité, appliquée
> uniquement à l'intérieur d'une composition, est contournable en
> **fractionnant** la vente en compositions plus petites (moins pénalisées
> chacune). Une pénalité plate rend fractionner et combiner strictement
> équivalents (1×[4 identiques] = 2×[2 identiques] = même total), ce qui
> supprime l'incitation sans ajouter de mémoire à l'économie (contraire au
> principe « le marché n'a pas de mémoire », §8).

### 9.4 Vente — bouton « Vendre » unique et intelligent

Un seul bouton, pas de choix explicite entre marché et client : `_on_sell_button_pressed`
vérifie d'abord si la composition satisfait la quête client active
(`QuestService.matches`) → si oui, `QuestService.complete_quest` (récompense
fixe de quête, §13) ; sinon `BouquetService.sell_bouquet` (valeur marché,
§9.2). Le joueur ne voit jamais les deux chemins comme un choix — l'app
route automatiquement vers le meilleur cas d'usage.

Chaque vente (marché ou quête) consomme aussi **1 utilisation** de
l'accessoire porté (§11.2), via `AccessoryService.consume_use`.

---

## 10. Graines de rareté (Boutique → Graines)

[`seed_shop_service.gd`](autoload/seed_shop_service.gd) — 3 paliers
au-dessus de « commune », achetables avec des Pièces d'or, un seul en attente
par catégorie à la fois :

| Palier | Coût | [POINT OUVERT] |
|---|---|---|
| Peu commune | 50 | jamais recalibré depuis l'audit v4 |
| Rare | 120 | jamais recalibré |
| Légendaire | 250 | jamais recalibré |

- Acheter une graine **verrouille l'onglet Graines de la catégorie** en
  boutique jusqu'à ce qu'elle soit plantée.
- Au début du cycle suivant, cette graine achetée **remplace** le tirage
  commun pour ce cycle (une seule plante par catégorie et par cycle, comme
  toujours) — tirage uniforme au sein du palier acheté, en excluant les
  variétés déjà complétées (`_draw_from_rarity`).
- Une fois plantée, l'onglet se réactive et le tirage commun reprend son
  cours normal au cycle suivant (sauf nouvel achat).
- Les arbres (Leçon) n'ont pas de graines en boutique — pas de rareté
  supérieure pour cette catégorie actuellement.

---

## 11. Accessoires (Boutique → Accessoires)

[`accessory_service.gd`](autoload/accessory_service.gd) +
[`accessory_def.gd`](scripts/resources/accessory_def.gd).

### 11.1 Catalogue actuel

Deux familles, une par type de composition. Un accessoire par défaut par
famille, gratuit et illimité (toujours sélectionné en repli — jamais
« aucun accessoire »).

**Famille Bouquet (sport)** :

| Accessoire | Coût du lot | Bonus | Défaut ? |
|---|---|---|---|
| Cordon blanc | 0 | ×1.00 | oui (illimité) |
| Cordon de jute | 20 | ×1.10 | |
| Ruban rose | 35 | ×1.12 | |
| Ruban rouge | 40 | ×1.15 | |
| Ruban bleu | 45 | ×1.15 | |
| Cordon doré | 90 | ×1.25 | |
| Ruban doré | 110 | ×1.30 | |

**Famille Panier (activity)** :

| Accessoire | Coût du lot | Bonus | Défaut ? |
|---|---|---|---|
| Sac en papier | 0 | ×1.00 | oui (illimité) |
| Sac en tissu | 25 | ×1.10 | |
| Cagette en plastique | 40 | ×1.12 | |
| Cagette en bois | 70 | ×1.20 | |
| Panier en osier | 100 | ×1.28 | |

### 11.2 Lot de 5 utilisations (design v4, implémenté)

- Acheter un accessoire (hors accessoire par défaut) donne un **lot de
  `LOT_SIZE = 5` utilisations**, pas un objet permanent.
- Chaque **vente** d'un bouquet/panier portant cet accessoire — marché
  (`BouquetService.sell_bouquet`) ou quête client
  (`QuestService.complete_quest`) — consomme **1 utilisation**
  (`AccessoryService.consume_use`), sans traitement spécial pour les quêtes.
- Lot épuisé (0 utilisation) → l'accessoire redevient non possédé, son bouton
  se réactive en boutique pour un nouvel achat.
- L'accessoire par défaut n'est jamais décompté (`remaining_uses` renvoie le
  sentinel `-1`).
- Sauvegarde : `owned_accessories` est un `Dictionary{accessory_id →
  uses_restantes}` (migration de schéma v7→v8, voir §22).

### 11.3 Carrousel de sélection (Atelier)

Dans `CompositionPopup`, un carrousel (‹ précédent / actuel / suivant ›,
swipe ou boutons) parcourt les accessoires **possédés** de la famille
correspondante — rôle principal : répondre aux exigences de quêtes clients
(§13), pas maximiser le profit (le gain net par accessoire reste modéré,
volontairement, cf. plainte initiale du joueur documentée dans
`design_v4_economy_audit.md`).

---

## 12. Décorations (Boutique → Décorations)

[`decoration_service.gd`](autoload/decoration_service.gd) — pur sink
cosmétique, **aucun impact gameplay**, achat unique permanent (jamais un
lot d'utilisations, contrairement aux accessoires), un seul équipé par
emplacement (`Slot`: FENCE, PATH, THEME).

| Décoration | Coût | Emplacement |
|---|---|---|
| Clôture en bois | 150 | Clôture |
| Clôture en pierre | 250 | Clôture |
| Chemin de gravier | 150 | Chemin |
| Chemin de dalles | 250 | Chemin |
| Thème Printemps | 300 | Thème |
| Thème Automne | 300 | Thème |

**[À FAIRE]** Les décorations achetées/équipées n'ont pas encore de rendu
visuel dans le Jardin lui-même (le service gère l'état, l'UI d'achat/
équipement existe en boutique, mais aucune scène de jardin ne lit
`equipped_decorations` pour afficher clôture/chemin/thème).

---

## 13. Quêtes clients

[`quest_service.gd`](autoload/quest_service.gd) — **une seule quête active
à la fois**, jamais limitée dans le temps (persiste jusqu'à satisfaction —
contraste avec le petit boulot, §14, qui tourne toutes les 24 h
indépendamment de sa complétion).

### 13.1 Tutoriel scripté (après la quête d'introduction, voir §13.3)

| # | Catégorie | Diversité min | Accessoire requis | Valeur min | Récompense | Enseigne |
|---|---|---|---|---|---|---|
| 1 | Bouquet | 1 | Ruban rouge | — | 50 | les accessoires |
| 2 | Panier | 3 | — | — | 70 | le bonus de diversité |
| 3 | Bouquet | 1 | — | 80 | 100 | composer pour la valeur |

Une 1ʳᵉ étape "vendre un panier sans contrainte" existait ici à l'origine,
mais l'onboarding progressif global (TutorialService) enseigne déjà
composer+vendre AVANT même que le marque-page de quête ne se débloque, et la
quête d'introduction elle-même (§13.3) exige déjà une vraie vente — retirée
car elle n'apprenait plus rien de neuf à ce stade.

### 13.2 Génération aléatoire (à partir de la 5e quête)

- Catégorie tirée parmi **Sport ou Activité uniquement** (jamais Leçon —
  les arbres n'ont pas de composition à l'Atelier).
- `min_distinct_varieties` tiré entre 1 et le nombre de variétés disponibles
  dans la catégorie (borné par `MAX_ITEMS = 4`).
- 50 % de chance d'exiger un accessoire **achetable de la même catégorie**
  que la quête (jamais l'accessoire par défaut, ni un accessoire de l'autre
  famille — un ruban de bouquet exigé sur une quête panier serait impossible
  à satisfaire, ce carrousel n'apparaît jamais dans CompositionPopup pour
  cette catégorie).
- Récompense **[POINT OUVERT] non calibré** : `20 + 15 × min_distinct_varieties`
  → de 35 (diversité 1) à 80 (diversité 4). Récompense **fixe**, jamais le
  prix marché réel de la composition livrée.

### 13.3 Interaction avec l'onboarding progressif (TutorialService)

Le marque-page de quête (et donc tout le système ci-dessus, y compris les 4
quêtes scriptées) reste **caché jusqu'au dernier palier** de l'onboarding
global (`STAGE_QUESTS_UNLOCKED`, voir §18) — atteint seulement après 1ʳᵉ
récolte, 20 puis 50 or gagnés, achat d'une graine peu commune et sa pousse
effective. À ce moment précis, `TutorialService.refresh()` déclenche
`QuestService.start_tutorial_intro_quest()` : une quête « bienvenue » écrite
à la main (3 variétés dont une peu commune), assignée directement à `active`
**sans passer par `TUTORIAL_QUESTS`**. C'est donc elle, pas
`TUTORIAL_QUESTS[0]`, que le joueur voit en tout premier.

Cette quête d'intro ne porte pas le marqueur `is_tutorial_step` (voir
`generate_quest`) : sa complétion ne fait donc jamais avancer
`tutorial_index`, qui ne bouge que pour une quête réellement tirée de
`TUTORIAL_QUESTS`. `TUTORIAL_QUESTS[0]` ("le Ruban rouge") reste donc bien
la 2ᵉ quête proposée au joueur, jamais sautée.

### 13.4 Complétion

`complete_quest` : valide la composition, retire l'inventaire consommé
(tout ou rien), crédite la récompense fixe, consomme 1 utilisation de
l'accessoire porté (§11.2), avance `tutorial_index` d'un cran uniquement si
la quête complétée vient réellement de `TUTORIAL_QUESTS` (voir §13.3),
régénère immédiatement une nouvelle quête active. Historique
`quests.completed` jamais purgé (alimente le succès « quêtes complétées »,
§15).

---

## 14. Petits boulots

[`odd_job_service.gd`](autoload/odd_job_service.gd) — une tâche courte et
variée par jour, indépendante des 3 catégories principales.

| Tâche | Récompense |
|---|---|
| Atteindre 8000 pas aujourd'hui | 5 or |
| Boire 5 grands verres d'eau | 5 or |
| Lire pendant 15 minutes | 5 or |
| Faire une séance de méditation | 5 or |

- Tirage **déterministe par date calendaire** (même job garanti pour la même
  journée, y compris après redémarrage) — un seul par jour, complété ou non.
- **Aucune pénalité si ignoré** — cohérent avec le principe « jamais
  punitif ». Revenu plafond garanti : 5 or/jour ≈ 35 or/semaine si fait
  chaque jour.

---

## 15. Succès (Journal → Succès)

[`achievement_service.gd`](autoload/achievement_service.gd) +
[`achievement_def.gd`](scripts/resources/achievement_def.gd) — le mot
« badge » du design v2 est devenu un système de **succès purement vitrine**,
non exclusif, jamais dépensable (contrairement à la monnaie, qui circule).

6 types de déclencheur (`AchievementDef.Trigger`) :

| Trigger | Lit | 
|---|---|
| HARVEST_COUNT | `stats.total_harvests` (cumul à vie) |
| SENIORITY_DAYS | jours depuis `stats.first_launch_date` |
| GOLD_MILESTONE | `stats.total_gold_earned` (cumul à vie, pas le solde courant) |
| SPECIFIC_SALE | `stats.max_bouquet_diversity_sold` (max jamais atteint) |
| HERBARIUM_COMPLETION | % de variétés `complete` dans l'Herbier, toutes catégories |
| QUESTS_COMPLETED | `quests.completed.size()` |

**Catalogue actuel (11 succès)** :

| id | Trigger | Seuil | Nom |
|---|---|---|---|
| recolte_10 | HARVEST_COUNT | 10 | 10 récoltes |
| recolte_50 | HARVEST_COUNT | 50 | 50 récoltes |
| anciennete_7j | SENIORITY_DAYS | 7 | Une semaine avec Hebdi |
| anciennete_30j | SENIORITY_DAYS | 30 | Un mois avec Hebdi |
| pecule_100 | GOLD_MILESTONE | 100 | 100 Pièces d'or gagnées |
| pecule_1000 | GOLD_MILESTONE | 1000 | 1000 Pièces d'or gagnées |
| bouquet_complet | SPECIFIC_SALE | 4 | Premier bouquet 4 variétés vendu |
| herbier_50pct | HERBARIUM_COMPLETION | 50 | Herbier à moitié rempli |
| herbier_100pct | HERBARIUM_COMPLETION | 100 | Herbier complet |
| client_1 | QUESTS_COMPLETED | 1 | Premier client satisfait |
| client_20 | QUESTS_COMPLETED | 20 | Commerçant de confiance |

Déblocage : `check_all()` idempotent, jamais de re-verrouillage. Vue dédiée
[AchievementsView.tscn](scenes/journal/AchievementsView.tscn) : carte par
succès, badge visuel doré si débloqué (avec date), sinon un indice textuel
généré selon le type de déclencheur — purement informatif, aucune action.

---

## 16. Système de badges hérité (vestige interne)

Le système de badges original (v2 §7) — un badge par catégorie, seuil en
cycles complets non consécutifs — **tourne toujours en interne** :
`_check_badge` dans `habit_service.gd` continue d'incrémenter `badges` et
`badge_currency` à chaque plante complétée, avec les seuils inchangés
(Bouquet 4, Panier 4, Arbre 1, `data/badges/*.tres`). Ce n'est plus surfacé
comme monnaie dépensable nulle part dans l'app (aucune boutique de
récompenses ne le lit) : son seul rôle visible aujourd'hui est d'avoir été
**converti en succès déjà débloqués** lors de la migration de schéma v5→v6
(§22) pour les joueurs qui avaient déjà des badges avant le revamp, et
d'alimenter un compteur de progression affiché uniquement en mode
développeur (§23, Jardin). Candidat naturel à un nettoyage futur si le
compteur legacy n'a plus d'usage.

---

## 17. Récompenses réelles — retirées de la vision

Le mécanisme de récompenses réelles échangeables contre une monnaie
(design v2 §7.2) n'est **plus un pilier de la vision** (voir §1). Il n'y a
aucune trace de ce mécanisme dans l'implémentation actuelle au-delà du
vestige décrit en §16 — aucune monnaie dédiée, aucun écran de rédemption.
Si le sujet revient un jour, il repartirait d'une page blanche plutôt que
d'une fonctionnalité mise en pause.

---

## 18. Navigation et structure de l'app

### 18.1 Barre de navigation — 4 onglets

[Main.tscn](scenes/main/Main.tscn) / [main.gd](scenes/main/main.gd) : barre
basse fixe (88px) à **4 boutons** — **Jardin, Atelier, Marché, Journal** —
chacun avec une icône dédiée (`nav_bar_icon.gd`, textures grises/vertes
pré-rendues selon l'état actif). Onglet initial : Jardin.
Pas d'onglet Réglages dans la barre.

### 18.2 Réglages — overlay, pas un onglet

`Main/SettingsOverlay` : overlay plein écran (fond assombri + carte) affiché
par-dessus tout, y compris la barre de nav. Point d'entrée unique
actuel : un bouton discret (icône engrenage, `modulate` alpha réduit) en
haut à droite du Jardin — **temporaire, en attendant la fin du
développement**.

### 18.3 Popups au niveau `Main`, pas au niveau des onglets

`CompositionPopup`, `QuestPopup`, `ShopPopup`, `JournalPopup` sont des
enfants directs de `Main` (siblings de la zone d'onglet et de la barre de
nav), pas des enfants de l'écran qui les ouvre — nécessaire pour qu'un
popup puisse assombrir/bloquer toute l'interface, barre de nav comprise.

### 18.4 Écrans « triforce » à cartes d'entrée

Trois écrans (Atelier, Marché, Journal) partagent le même patron visuel :
un en-tête (titre + sous-titre d'invite), puis 1 à 3 cartes d'entrée avec
icône sprite + libellé, chacune ouvrant un popup dédié. Aucune de ces cartes
n'a de logique propre au-delà d'émettre un signal `*_requested` capté par
`main.gd`.

- **Atelier** : `Cards` (Bouquet, Panier) + `QuestTabButton` flottant
  (onglet en forme de signet, bord doré) → `QuestPopup`.
- **Marché** : `SeedsCard` / `AccessoriesCard` / `DecorationsCard` (agencées
  1 en haut, 2 en bas) → `ShopPopup(kind)`.
- **Journal** : `HerbariumCard` / `TrackerCard` / `AchievementsCard` (même
  agencement) → `JournalPopup(view_id)`.

`JournalPopup` instancie l'une des 3 scènes (`Herbarium.tscn` /
`Tracker.tscn` / `AchievementsView.tscn`) selon la carte tapée — ce n'est
**pas** une tab-bar permettant de basculer d'une vue à l'autre sans refermer
le popup ; chaque carte du Journal rouvre le popup sur une vue différente.

### 18.5 Jardin — carousel de parcelles

[Garden.tscn](scenes/garden/Garden.tscn) : un `ScrollContainer` en carousel
horizontal fait main (drag, seuil de vélocité 800 px/s ou 30 % de la largeur
d'écran pour décider du snap, tween d'accroche, points de pagination),
hébergeant les 3 `Parcelle.tscn` (Sport/Activité/Leçon dans cet ordre). Le
bouton Réglages (§18.2) vit sur cet écran.

Chaque `Parcelle` affiche : prompt de catégorie, sprite de plante (réel ou
procédural via `PlantPlaceholder`), pastilles de progression (une par
`max_stage`, dorées si `is_gilded`), particules dorées si engrais, et un
bouton d'action dont le texte change selon l'état : *Arroser* → *Ajouter de
l'engrais* (uniquement pour les cycles hebdo, une fois le cap atteint) →
*Terminé* (désactivé).

---

## 19. Thème visuel

- Police unique : `Baloo2.ttf`, variation semi-bold (`wght: 600`), taille par
  défaut 19.
- Palette (`scripts/util/palette.gd`, source de vérité que le thème
  `.tres` mirrore) : surfaces crème/blanc cassé chaud, texte brun chaud,
  vert `PRIMARY` comme couleur de marque, `GOLD` réservé aux bonus/dorure/
  succès. Un unique tag BBCode `GOLD_ICON_BBCODE` (icône pièce d'or 18×18)
  est réutilisé partout où de l'or est affiché en texte riche.
- **Point ouvert non résolu** : les accents `SPORT`/`ACTIVITY`/`LESSON`
  (`Palette.category_accent`) pointent tous vers la **même couleur**
  actuellement — l'API existe pour les différencier mais n'est pas exploitée
  visuellement.
- Convention établie pour toute sous-navigation par onglets : boutons
  simples stylés avec les styleboxes `TabBar` du thème (`tab_selected`/
  `tab_unselected`), jamais un vrai nœud `TabBar` (ne peut pas s'étirer sur
  toute la largeur) ni de gros boutons de bascule pleins.

---

## 20. Notifications et contexte d'usage

Objectif inchangé depuis v2 : aider à se motiver le soir en rentrant du
travail.

- Rappel doux quotidien, **heure configurable** (par défaut 19 h 00), un
  seul par jour, ton non culpabilisant.
- Pas de relance en cas d'oublis répétés.

**Implémentation** (inchangée, vérifiée de bout en bout sur émulateur) :
rappel branché sur Android via le plugin communautaire cengiz-pz
« Notification Scheduler » (min Godot 4.7), câblage isolé dans
[`ReminderService`](autoload/reminder_service.gd) — aucune classe du plugin
n'est référencée hors de
[`reminder_backend_android.gd`](autoload/reminder_backend_android.gd), chargé
uniquement sur Android. Hors Android, no-op propre. Permission
`POST_NOTIFICATIONS` demandée au premier lancement ; refus → rien de
planifié. Changer l'heure annule et replanifie (identifiant fixe, répété
24 h). Icône `ic_stat_reminder` recopiée automatiquement à l'export.

---

## 21. Fiabilité du moteur temporel

Toute la logique de dates passe par un **seam d'horloge unique** dans
[`IsoWeek`](scripts/util/iso_week.gd) : par défaut l'heure murale réelle,
remplaçable par une date fixe (tests) ou décalée par `dev_offset_seconds`
(simulation dev). Permet :

- **Tests unitaires headless** dans [`tests/`](tests/) — `IsoWeek`, le
  rollover de `HabitService`, et désormais aussi `MarketService`,
  `BouquetService`, `AccessoryService`, `SeedShopService`, `QuestService`,
  `SaveManager`, `SpriteLibrary`. Lancer :
  `godot --headless res://tests/RunTests.tscn` (code de sortie = nb
  d'échecs). Exclus de l'export Android.
- **Outils dev « avancer la date simulée »** (Réglages, mode dev, §23) :
  exercent le VRAI chemin de rollover (backfill, herbier, badges) sans
  attendre de vraies semaines.

---

## 22. Sauvegarde et migrations de schéma

[`save_manager.gd`](autoload/save_manager.gd) — JSON plain (pas une
Resource typée, pour que les renommages de champ ne cassent jamais une
sauvegarde ancienne). **`SCHEMA_VERSION` actuelle : 8.**

| Migration | Ajoute / change |
|---|---|
| v1→v2 | Fondation économie : `gold_currency=0`, `inventory`, `seed_shop`, `market`, `quests` (forme array), `achievements` |
| v2→v3 | `owned_accessories` (array « possédé/non ») |
| v3→v4 | `odd_jobs` (day/job_id/completed) |
| v4→v5 | `owned_decorations`, `equipped_decorations` |
| v5→v6 | Bloc `stats` ; conversion des 3 badges legacy (≥1) en succès déjà débloqués ; `total_gold_earned` planché sur `gold_currency` courant |
| v6→v7 | `quests.active` : Array (par catégorie) → Dictionary unique ; quêtes en cours abandonnées (non punitif) ; `tutorial_index=4` pour les joueurs existants |
| v7→v8 | `owned_accessories` : Array → `Dictionary{id → uses_restantes}` ; tout accessoire déjà possédé reçoit un lot neuf de 5 utilisations |

Un filet de sécurité générique comble ensuite toute clé racine manquante
par rapport à `_default_data()`, quelle que soit la version.

---

## 23. Mode développeur

Accessible depuis Réglages (`DevModeToggle`) — active un ensemble d'outils
qui ne touchent jamais aux règles réelles (`complete_today` reste inchangé) :

- **Jardin** (par parcelle) : bouton « Compléter le cycle (dev) » +
  compteur de progression cycles-complets/seuil de badge legacy (§16).
- **Réglages** :
  - Avancer la date simulée d'1 semaine / d'1 mois → relance
	`check_week_rollover`.
  - Avancer le cycle des 3 catégories d'un coup.
  - +500 Pièces d'or (test).
  - +4 plantes de test par catégorie dans l'inventaire.
  - Forcer une nouvelle fluctuation de marché.
  - Forcer une nouvelle quête.
  - Réinitialiser toute la progression (reset complet + horloge simulée
    remise à zéro).

---

## 24. État d'implémentation

| Fonctionnalité | État |
|---|---|
| 3 catégories, 1 tâche par catégorie | ✅ |
| Croissance à stades (3/2 hebdo, 4 mensuel) + engrais + dorure secrète arbre | ✅ |
| Tirage aléatoire uniforme de la graine commune | ✅ |
| Tableau de suivi hebdo (heatmap couleur + `X/Y`) | ✅ |
| Herbier (grille, verrouillage, cadres or/argent, découverte auto par sprites) | ✅ |
| Inventaire (couche consommable, séparée de l'Herbier) | ✅ |
| Marché (prix par rareté, fluctuation ±20 % déterministe) | ✅ |
| Atelier — composition bouquet/panier, diversité + pénalité répétition | ✅ |
| Bouton « Vendre » unique auto-routé marché/quête | ✅ |
| Graines de rareté supérieure (boutique, verrouillage d'onglet) | ✅ |
| Accessoires — 2 familles, lot de 5 utilisations | ✅ |
| Décorations de jardin (achat/équipement) | ✅ (rendu visuel en jardin **[À FAIRE]**) |
| Quêtes clients — tutoriel scripté 4 étapes + génération aléatoire | ✅ |
| Petits boulots quotidiens (5 tâches, tirage déterministe) | ✅ |
| Succès — 11 succès, 6 types de déclencheur | ✅ |
| Badges legacy (vestige interne, non surfacé) | ✅ (candidat nettoyage) |
| Navigation 4 onglets (Jardin/Atelier/Marché/Journal) | ✅ |
| Réglages en overlay (temporaire, gear sur Jardin) | ✅ |
| Sauvegarde JSON, migration v1→v8 | ✅ |
| Mode développeur (pousse, cycle, or, inventaire, marché, quête, reset, date simulée) | ✅ |
| Notifications locales (rappel quotidien Android) | ✅ (vérifié sur émulateur) |
| Tests unitaires headless (10 suites, `tests/`) | ✅ |
| Thème global cosy/clair (Baloo 2, palette, cartes) | ✅ |
| Pipeline de sprites (découverte auto + repli procédural) | ✅ |
| **Contenu complet (~50/~50/~12 variétés)** | ⏳ **[À FAIRE]** — 10/8/4 aujourd'hui |
| **Rendu visuel des décorations dans le Jardin** | ⏳ **[À FAIRE]** |
| **Accents visuels différenciés par catégorie** (`Palette.category_accent`) | ⏳ **[À FAIRE]** — API prête, non exploitée |
| **Prix de base marché, coûts graines/quêtes aléatoires** | ⏳ **[POINT OUVERT]** — jamais recalibrés depuis l'audit v4 |
| Récompenses réelles échangeables | ❌ retiré de la vision (§17) |

---

## 25. Prévu pour plus tard (V2)

- Collections saisonnières (le champ `season` a disparu du nouveau pipeline
  de découverte auto — à réintroduire explicitement si repris).
- 4e catégorie bien-être/sommeil avec élevage d'animaux (les petits boulots
  couvrent une partie du besoin sans être une vraie catégorie).
- PNJ nommés avec système d'affection façon Stardew Valley pour les quêtes
  clients (volontairement hors scope, trop lourd pour cette itération).
- Tirage de variété pondéré par la performance (couleurs rares), si souhaité
  — toujours 100 % uniforme aujourd'hui.
- Éditeur de récompenses/rédemption in-app — sans objet tant que le pilier
  des récompenses réelles reste hors vision (§17).

### Points de calibrage encore ouverts

- Prix de base par rareté au Marché (10/20/40/80).
- Coût des graines de rareté supérieure (50/120/250).
- Formule de récompense des quêtes aléatoires (`20 + 15×diversité`).
- Rythme de rachat des accessoires à N=5 utilisations — le document v4
  documente un repli à N=3 si ça s'avère trop lent à l'usage.
