# Hebdi — Rééquilibrage v4 : accessoires à usages limités + diversité pénalisante

> **Statut de ce document.** **Décidé, en cours d'implémentation.** Complète
> [`design_v4_economy_audit.md`](design_v4_economy_audit.md) (constat) et
> couvre deux changements distincts, décidés par le joueur :
> 1. les accessoires se vendent désormais **par lot de 5 utilisations**
>    (§1-2), une quête complétée consomme une utilisation au même titre
>    qu'une vente au marché ;
> 2. le **multiplicateur de diversité des bouquets/paniers est réécrit**
>    (§6) pour pénaliser activement la répétition d'une même variété, plutôt
>    que de la bonifier légèrement comme avant.

---

## 1. Principe

- Acheter un accessoire (hors accessoire par défaut, toujours gratuit et
  illimité) donne un **lot de N utilisations**, pas un objet permanent.
- Chaque **vente** d'un bouquet/panier portant cet accessoire — que ce soit
  au marché (`BouquetService.sell_bouquet`) ou à un client
  (`QuestService.complete_quest`) — consomme **1 utilisation** du lot.
- Une fois le lot épuisé (0 utilisation restante), l'accessoire redevient
  "non possédé" : son bouton se réactive dans la boutique Accessoires, prêt
  pour un nouvel achat.
- L'accessoire par défaut de la catégorie (Cordon blanc / Sac en papier)
  reste inchangé : gratuit, illimité, toujours sélectionné en repli — c'est
  le filet de sécurité qui garantit qu'il y a toujours un accessoire
  disponible, même à sec.

Ce changement ne touche **ni** les coûts d'achat (`cost_gold`) **ni** les
bonus (`bonus_multiplier`) déjà en place — il ajoute une seule variable :
le nombre d'utilisations par lot.

---

## 2. N = 5 est-il un bon nombre ?

Coût par utilisation obtenu en divisant le coût du lot par 5, comparé au
gain net par utilisation sur les deux profils de bouquet de l'audit (§6 de
`design_v4_economy_audit.md`) :

| Accessoire | Coût du lot | Coût/utilisation (÷5) | Gain/utilisation (bouquet 42 or) | Solde net | Gain/utilisation (bouquet 105 or) | Solde net |
|---|---|---|---|---|---|---|
| Cordon de jute | 20 | 4 | 4,2 | **+0,2** | 10,5 | **+6,5** |
| Ruban rose | 35 | 7 | 5,0 | −2,0 | 12,6 | **+5,6** |
| Ruban rouge | 40 | 8 | 6,3 | −1,7 | 15,75 | **+7,75** |
| Ruban bleu | 45 | 9 | 6,3 | −2,7 | 15,75 | **+6,75** |
| Cordon doré | 90 | 18 | 10,5 | −7,5 | 26,25 | **+8,25** |
| Ruban doré | 110 | 22 | 12,6 | −9,4 | 31,5 | **+9,5** |

**Lecture** : à N=5, tous les accessoires deviennent nettement rentables sur
un bouquet diversifié (105 or), et les moins chers restent à peu près
neutres même sur le bouquet le plus faible (42 or) — les plus chers
(Cordon doré, Ruban doré) deviennent perdants s'ils sont "gâchés" sur une
composition faible. **C'est exactement la tension recherchée** : garder
l'accessoire premium pour les bouquets qui le méritent, plutôt qu'un choix
sans conséquence une fois acheté.

→ **N=5 tient déjà la route avec les coûts actuels, sans toucher aux
chiffres existants.** Décision : **N=5 pour tous les accessoires** (plus
simple, plus dans l'ADN de l'application) — la variante par palier (§3)
reste documentée ci-dessous à titre de référence, mais n'est **pas**
retenue pour cette itération.

### Rythme de rachat attendu

Une seule parcelle par catégorie (Sport/Activité), un cycle complet par
semaine ISO — un lot de 5 utilisations dure donc **plusieurs semaines** pour
un joueur qui ne vend pas à chaque cycle (composition à 2-4 plantes, pas
toujours réunies en un seul cycle). C'est un sink discret, pas intrusif —
cohérent avec le rythme "suivi hebdomadaire" du jeu plutôt qu'une économie à
gérer activement. Si ça semble trop lent à l'usage, baisser à 3 est l'ajustement
le plus direct (garde les mêmes soldes nets, juste plus fréquent).

---

## 3. Variante non retenue : lots différenciés par palier

Alternative à un N unique pour tous les accessoires : des lots plus courts
pour les accessoires premium (renforce le côté "précieux, à garder pour les
grandes occasions"), plus longs pour les basiques (utilisation libérale,
sans y penser) :

| Palier | Accessoires | Lot proposé |
|---|---|---|
| Basique | Cordon de jute, Sac en tissu | 8 |
| Intermédiaire | Ruban rose/rouge/bleu, Cagette plastique/bois | 5 |
| Premium | Cordon doré, Ruban doré, Panier en osier | 3 |

Effet : un Ruban doré à 3 utilisations (110 or, soit ~37 or/utilisation)
n'est quasiment jamais rentable sur un bouquet faible mais très rentable sur
le meilleur bouquet possible — pousse à réserver le "beau" accessoire aux
compositions qui le valorisent vraiment, sans toucher aux coûts d'achat.

**Compromis** : un peu plus de complexité (une table de lots au lieu d'une
constante), pour un signal plus fort. Un N=5 uniforme (§2) reste plus simple
à comprendre et déjà suffisant pour créer la tension recherchée — la
variante par palier est un raffinement optionnel, pas un prérequis.

---

## 4. Ce que ça implique côté implémentation (pour cadrer, pas encore fait)

- **Sauvegarde** : `owned_accessories` (actuellement `Array[String]`, juste
  "possédé ou non") doit devenir un compteur par accessoire (ex.
  `Dictionary{accessory_id: uses_restantes}`) — migration de schéma
  nécessaire (v7 → v8, comme les migrations précédentes du projet).
- **Consommation** : un nouveau point d'entrée (ex.
  `AccessoryService.consume_use(accessory_id)`) appelé à la fois par
  `BouquetService.sell_bouquet` et `QuestService.complete_quest` — les deux
  chemins de vente existants — décrémente le compteur ; à 0, l'entrée est
  effacée et `is_owned()` redevient `false`.
- **CompositionPopup** : `_prune_selection()` doit basculer vers
  l'accessoire par défaut de la catégorie (pas vers `""`) quand l'accessoire
  choisi vient de s'épuiser en cours de partie, pour rester cohérent avec
  le comportement déjà en place (§ session précédente : toujours un
  accessoire sélectionné, jamais "aucun").
- **Boutique** : la ligne "possédé" (bouton gris "-", cf. dernier
  changement) redevient une ligne achetable dès que le compteur tombe à 0 —
  gratuit avec l'architecture actuelle (`_build_accessories` relit déjà
  `AccessoryService.is_owned()` à chaque `_refresh()`).
- **Tests** : `accessory_service_test.gd` et `quest_service_test.gd`
  auront besoin de nouveaux cas (achat = N utilisations, décompte à la
  vente, ré-achat après épuisement, accessoire par défaut jamais décompté).

---

## 5. Ce qui n'est PAS proposé ici

- **Prix des graines de rareté (50/120/250)** : ce sont des achats uniques
  qui débloquent un contenu *permanent* (une variété qui produira 2-3 items
  à chaque cycle, pour toujours une fois complétée) — un ressort différent
  de l'accessoire, pas touché par ce document.
- **Prix de base au marché (10/20/40/80) ou fluctuation (±20 %)** : non
  identifiés comme le problème par le constat initial ; les toucher
  changerait aussi l'équilibre graines/quêtes sans rapport avec la plainte
  sur les accessoires.
- **Récompenses de quêtes ou petits boulots** : non concernés.

---

## 6. Multiplicateur de diversité — réécriture complète

L'ancien barème (`design_v3_reward_system.md` §4, "validé") récompensait
même une composition à une seule variété répétée (×1.05) — ce qui
contredit l'objectif affiché ("encourager la récolte diversifiée"). Nouveau
principe : **deux effets multiplicatifs distincts et cumulables**, plutôt
qu'un seul barème indexé sur le nombre de variétés distinctes.

### 6.1 Pénalité de répétition — plate, pas dégressive (corrigé, voir §8)

Dès qu'**au moins une variété** apparaît en plusieurs exemplaires dans la
composition, un facteur **×0.8 s'applique une seule fois** — peu importe le
nombre de doublons ou combien de variétés sont concernées :

| Composition | Pénalité |
|---|---|
| Aucune variété répétée | ×1.00 |
| Au moins une variété répétée (2, 3, 4 exemplaires, une ou plusieurs variétés) | ×0.80 |

**Version initiale abandonnée** : la première mouture appliquait ×0.8 *par
exemplaire en trop* (0.8² pour 3 identiques, 0.8³ pour 4) — une pénalité qui
empire avec la quantité incite toujours à **fractionner la vente** en
plusieurs compositions plus petites, moins pénalisées chacune (2×[2
identiques] rapportait alors plus qu'1×[4 identiques]). C'est un défaut
mathématique inévitable dès qu'une pénalité *par composition* décroît avec
la quantité, quelle que soit sa valeur exacte — voir §8 pour le détail du
calcul. Une pénalité plate rend fractionner et combiner strictement
équivalents, ce qui supprime l'incitation à fractionner.

### 6.2 Bonus de diversité (révisé)

Indexé sur le nombre de variétés **distinctes**, indépendamment des
répétitions (qui sont déjà traitées en §6.1) :

| Variétés distinctes | Bonus |
|---|---|
| 1 | ×1.00 (neutre — la pénalité §6.1 s'en charge déjà) |
| 2 | ×1.00 ("pas besoin de multiplicateur") |
| 3 | ×1.15 |
| 4 | ×1.30 |

### 6.3 Formule complète

```
valeur = (Σ prix marché de chaque plante)
         × (pénalité de répétition, §6.1 — ×0.8 si au moins une variété répétée, sinon ×1.00)
         × (bonus de diversité, §6.2, selon le nombre de distinctes)
         × (bonus accessoire, inchangé)
```

### 6.4 Exemples

| Composition | Distinctes | Pénalité répétition | Bonus diversité | Multiplicateur total |
|---|---|---|---|---|
| 4× A (identique) | 1 | ×0.8 (répétée) | ×1.00 | **×0.8** |
| 2× A + 1× B | 2 | ×0.8 (A répétée) | ×1.00 | **×0.8** |
| 2× A + 2× B | 2 | ×0.8 (A et B répétées, une seule fois) | ×1.00 | **×0.8** |
| A + B (1 chacune) | 2 | ×1.00 | ×1.00 | **×1.00** |
| A + B + C | 3 | ×1.00 | ×1.15 | **×1.15** |
| 2× A + B + C | 3 | ×0.8 (A répétée) | ×1.15 | **×0.92** |
| A + B + C + D | 4 | ×1.00 | ×1.30 | **×1.30** |

Résultat direct de la plainte initiale : vendre 4 fois la même variété passe
de ×1.05 (léger bonus, ancien barème design v3) à **×0.8** (pénalité nette)
— sans jamais aller sous 0 (un joueur qui n'a que des doublons reste
vendable, juste moins valorisé qu'une vente diversifiée), et sans créer
d'incitation à fractionner la vente (voir §8).

---

## 7. Décisions actées

1. **N=5 utilisations, uniforme pour tous les accessoires** (pas de lots
   différenciés par palier).
2. **Une remise à un client (quête) consomme une utilisation**, exactement
   comme une vente au marché — pas de traitement spécial pour les quêtes.
3. **Multiplicateur de diversité réécrit** selon §6 ci-dessus — remplace
   entièrement l'ancien barème `_DIVERSITY_MULTIPLIER_BY_DISTINCT_COUNT`
   (design v3).
4. **Pénalité de répétition corrigée en pénalité plate** (§8) — la version
   initiale dégressive (×0.8 par exemplaire en trop) créait une incitation
   à fractionner la vente, corrigée avant tout déploiement au joueur.

---

## 8. Correctif : le fractionnement de vente (post-lancement immédiat)

**Constat du joueur** : avec la pénalité initiale (×0.8 par exemplaire en
trop, §6.1 version originale), vendre 2 bouquets de 2 identiques rapportait
plus qu'1 bouquet de 4 identiques :

- 1×[4 identiques] : pénalité 0.8³ = 0.512 sur 4 unités → valeur = 4p×0.512 = 2.048p
- 2×[2 identiques] : pénalité 0.8¹ = 0.8 sur 2 unités, deux fois → valeur = 2×(2p×0.8) = 3.2p

**Cause exacte, pas juste un mauvais réglage.** N'importe quelle pénalité
qui **décroît** avec la quantité de doublons, appliquée uniquement *à
l'intérieur d'une composition* (donc sans mémoire entre ventes), est
mathématiquement toujours contournable par fractionnement : découper une
grosse composition très pénalisée en plusieurs petites compositions moins
pénalisées rapporte plus, quelle que soit la valeur exacte du multiplicateur
choisi. Formellement, avec `V(n) = n·p·pénalité(n)` la valeur d'une
composition de n exemplaires identiques, l'absence d'incitation à
fractionner exigerait `V(a+b) ≥ V(a)+V(b)` pour toute décomposition valide —
ce qui, combiné à l'exigence que `pénalité` décroisse avec n (pour
réellement pénaliser l'empilement), ne peut être satisfait que si
`pénalité` est **constante** au-delà du premier exemplaire (une fonction
strictement décroissante rend `V` toujours sous-additive). Fermer le trou
sans ajouter de mémoire à l'économie (contraire au principe "le marché n'a
pas de mémoire", design v3 §3) imposait donc une pénalité plate plutôt que
dégressive.

**Fix retenu** : `_SAME_VARIETY_PENALTY` (×0.8) s'applique désormais UNE
SEULE FOIS dès qu'au moins une variété est répétée, peu importe le nombre de
doublons — voir §6.1 (corrigé) et `autoload/bouquet_service.gd::compute_value`.
Avec cette version : 1×[4 identiques] = 4p×0.8 = 3.2p, exactement égal à
2×[2 identiques] = 2×(2p×0.8) = 3.2p — combiner et fractionner rapportent
désormais rigoureusement la même chose, plus aucune incitation à fractionner.

**Compromis accepté** : on perd la granularité "3 identiques puni plus que 2
identiques" (les deux donnent maintenant la même pénalité ×0.8) — c'est le
prix mathématique nécessaire pour éliminer l'exploit sans ajouter d'état
persistant (compteur de ventes cumulées) à l'économie.
