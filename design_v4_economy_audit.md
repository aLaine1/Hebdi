# Hebdi — Audit du marché actuel (avant rééquilibrage)

> **Statut de ce document.** Constat factuel, **pas de proposition**. Sert de
> point de départ à une passe de rééquilibrage à venir (constat du joueur :
> les accessoires coûtent cher à l'achat pour un gain perçu faible, sauf pour
> répondre à une quête précise). Toutes les valeurs ci-dessous sont extraites
> du code/contenu actuel, avec référence de fichier. Les points déjà marqués
> **[POINT OUVERT]** dans le code (non calibrés à l'origine) sont signalés
> comme tels.

---

## 1. Vue d'ensemble du flux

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

Règle anti-abus en vigueur (inchangée) : tout ce qui est **acheté** en
boutique (graines, accessoires, décorations) n'est **jamais revendable** —
seul ce qui est **récolté** dans le jardin peut être vendu.

---

## 2. Revenus

### 2.1 Vente au marché (prix à l'unité)

Prix de base par rareté (`autoload/market_service.gd:12-17`, marqué
**[POINT OUVERT] non calibré**) :

| Rareté | Prix de base |
|---|---|
| Commune | 10 |
| Peu commune | 20 |
| Rare | 40 |
| Légendaire | 80 |

- Fluctuation hebdomadaire **±20 %** autour du prix de base, tirage
  déterministe par (semaine ISO, variété), sans mémoire ni réaction aux
  ventes du joueur (`market_service.gd:81-93`).
- Recalculée une fois par semaine ISO, à la première lecture (pas de timer).
- Aucun prix par variété individuelle n'est authored — le prix ne dépend
  **que** de la rareté (`plant_variety_def.gd`, convention `rarity.txt`).

### 2.2 Bouquets et paniers (Atelier)

- 2 à 4 plantes d'une même catégorie (`bouquet_service.gd:14,20`).
- **Valeur = (somme des prix marché courants) × multiplicateur de diversité
  × bonus accessoire** (`bouquet_service.gd:50-63`).

Multiplicateur de diversité, indexé sur le nombre de variétés **distinctes**
(`bouquet_service.gd:24-29`, barème "validé" contrairement aux prix ci-dessus) :

| Variétés distinctes | Multiplicateur |
|---|---|
| 1 (répétée) | ×1.05 |
| 2 | ×1.15 |
| 3 | ×1.30 |
| 4 | ×1.50 |

### 2.3 Quêtes client

Tutoriel scripté, 4 étapes dans l'ordre puis génération aléatoire
(`autoload/quest_service.gd:27-36`) :

| # | Catégorie | Diversité min | Accessoire requis | Valeur min | Récompense |
|---|---|---|---|---|---|
| 1 | Panier | 1 | — | — | 30 |
| 2 | Bouquet | 1 | ruban_rouge | — | 50 |
| 3 | Panier | 3 | — | — | 70 |
| 4 | Bouquet | 1 | — | 80 | 100 |

Génération aléatoire ensuite (`quest_service.gd:95-113`, **[POINT OUVERT] non
calibré**) : `récompense = 20 + 15 × diversité_min` → de **35** (diversité 1)
à **80** (diversité 4). 50 % de chance d'exiger un tag d'accessoire
**achetable** (jamais l'accessoire par défaut). Récompense **fixe**, pas le
prix marché de la composition.

### 2.4 Petits boulots quotidiens

5 tâches, chacune **5 or** flat, une seule par jour, tirage déterministe par
date (`data/odd_jobs/*.tres`, `odd_job_service.gd`). Revenu plafond garanti :
**5 or/jour ≈ 35 or/semaine** si fait chaque jour.

### 2.5 Succès

Aucune récompense en or — vitrine pure (`achievement_def.gd:4-6`,
`achievement_service.gd:20-29`). Deux paliers (`pecule_100`/`pecule_1000`)
**lisent** `stats.total_gold_earned` (or gagné cumulé à vie, jamais dépensé)
comme condition de déblocage, mais ne redistribuent rien.

---

## 3. Dépenses

### 3.1 Graines de rareté (Marché → Graines)

Coût par palier (`seed_shop_service.gd:14-18`, **[POINT OUVERT] non
calibré**) :

| Palier | Coût |
|---|---|
| Peu commune | 50 |
| Rare | 120 |
| Légendaire | 250 |

Achat = **un seul tirage** garanti dans le palier au prochain cycle de la
catégorie (verrouille l'onglet le temps de la plantation) — pas un objet
permanent, contrairement aux accessoires/décorations ci-dessous.

### 3.2 Accessoires (Marché → Accessoires)

Schéma (`scripts/resources/accessory_def.gd`) : achat unique, **jamais
consommé**, bonus multiplicatif appliqué à *chaque* vente future d'un
bouquet/panier de la bonne famille.

**Famille Bouquet (sport)** :

| Accessoire | Coût | Bonus | Défaut ? |
|---|---|---|---|
| Cordon blanc | 0 | ×1.00 | oui (gratuit, illimité) |
| Cordon de jute | 20 | ×1.10 | |
| Ruban rose | 35 | ×1.12 | |
| Ruban rouge | 40 | ×1.15 | |
| Ruban bleu | 45 | ×1.15 | |
| Cordon doré | 90 | ×1.25 | |
| Ruban doré | 110 | ×1.30 | |

**Famille Panier (activity)** :

| Accessoire | Coût | Bonus | Défaut ? |
|---|---|---|---|
| Sac en papier | 0 | ×1.00 | oui (gratuit, illimité) |
| Sac en tissu | 25 | ×1.10 | |
| Cagette en plastique | 40 | ×1.12 | |
| Cagette en bois | 70 | ×1.20 | |
| Panier en osier | 100 | ×1.28 | |

### 3.3 Décorations (Marché → Décorations)

Pur sink cosmétique, **aucun impact gameplay** (`decoration_def.gd:5`) :

| Décoration | Coût | Emplacement |
|---|---|---|
| Clôture en bois | 150 | Clôture |
| Clôture en pierre | 250 | Clôture |
| Chemin de gravier | 150 | Chemin |
| Chemin de dalles | 250 | Chemin |
| Thème Printemps | 300 | Thème |
| Thème Automne | 300 | Thème |

---

## 4. Approvisionnement (offre de plantes)

Une plante qui termine son cycle (dernier arrosage du dernier stade) crédite
**2 exemplaires** d'un coup dans l'inventaire ; un arrosage supplémentaire
avec engrais après complétion en crédite **1 de plus** (max **3 par cycle**)
— `autoload/habit_service.gd:133-177`.

Une seule parcelle par catégorie (Sport hebdomadaire, Activité hebdomadaire,
Leçon mensuelle) : Sport et Activité fournissent chacune un cycle complet
par semaine ISO, Leçon (arbres) une fois par mois. Les arbres n'ont pas
d'équivalent bouquet/panier à l'Atelier — seule la vente à l'unité au Marché
leur est ouverte.

### Rareté réellement disponible (contenu actuel)

| Catégorie | Variétés totales | Communes | Peu commune | Rare | Légendaire |
|---|---|---|---|---|---|
| Fleurs (sport) | 10 | 7 | 1 | 1 | 1 |
| Légumes (activity) | 8 | 5 | 1 | 1 | 1 |

Conséquence directe : un bouquet/panier "réaliste" (sans achat de graine de
rareté) est presque toujours composé de variétés **communes** (10 ou 20 or
pièce) — les compositions à 40-80 or/plante exigent d'avoir déjà investi
dans une graine de rareté supérieure (§3.1), qui elle-même coûte 50 à 250 or
pour un seul tirage.

---

## 5. État de départ et plafonds

- `gold_currency` démarre à **0** pour une nouvelle sauvegarde
  (`save_manager.gd:51`).
- Aucun plafond (haut ou bas) codé sur `gold_currency` — seuls les points de
  dépense vérifient `gold_currency >= coût` avant de décrémenter.
- `add_gold()` est le seul point d'entrée des **gains** ; les dépenses
  décrémentent directement (le compteur `total_gold_earned`, cumulatif à
  vie, n'est jamais affecté par une dépense — `save_manager.gd:180-188`).

---

## 6. Exemples chiffrés (illustratifs, pas une proposition)

Valeurs **avant** fluctuation hebdomadaire (±20 % dans un sens ou l'autre).

**Bouquet le plus courant** (4× la même variété commune, diversité 1) :
`10 × 4 × 1.05 = 42 or`

**Bouquet diversifié réaliste** (4 variétés communes distinctes) :
`10 × 4 × 1.50 = 60 or`

**Bouquet avec 1 variété rare + 3 communes** (diversité 4, suppose une
graine "rare" déjà achetée et menée à terme) :
`(40+10+10+10) × 1.50 = 105 or`

**Gain net apporté par un accessoire** = valeur du bouquet **avant**
accessoire × (bonus − 1). Coût amorti sur le nombre de ventes nécessaire
pour rentabiliser l'achat unique (l'accessoire n'est jamais consommé) :

| Accessoire (coût) | Gain/vente sur bouquet à 42 or | Ventes pour rentabiliser | Gain/vente sur bouquet à 105 or | Ventes pour rentabiliser |
|---|---|---|---|---|
| Cordon de jute (20) | +4,2 or | 5 | +10,5 or | 2 |
| Ruban rouge (40) | +6,3 or | 7 | +15,75 or | 3 |
| Ruban doré (110) | +12,6 or | 9 | +31,5 or | 4 |

Observation : le gain par vente d'un accessoire est **noyé dans le bruit**
de la fluctuation hebdomadaire (±20 % du prix de base, soit ±8 à ±10 or rien
que sur un bouquet à 42-60 or) — un joueur peut difficilement percevoir
l'effet de l'accessoire d'une vente à l'autre, alors qu'une seule graine de
rareté supérieure (50 à 250 or, tirage unique, non permanent) coûte souvent
plus cher que l'accessoire le plus onéreux (110 or) pour un effet non
cumulatif.

**Revenu récurrent garanti** : 5 or/jour de petits boulots (≈35 or/semaine)
+ quêtes tutoriel (30, 50, 70, 100 or, une fois chacune) puis quêtes
aléatoires (35 à 80 or, rythme dépendant du joueur) — l'essentiel du revenu
au long cours vient de la vente/composition des récoltes, elle-même limitée
à 2-3 cycles utiles par semaine (Sport + Activité, 1 parcelle chacune).
