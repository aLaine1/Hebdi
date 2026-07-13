# Cahier des charges — Sprites de plantes (génération IA)

Ce document décrit **comment produire les images** des plantes pour Hebdi. L'app
les charge automatiquement par convention de nommage ; un repli procédural s'affiche
pour toute image manquante. Commence par le **pilote** (8 variétés, 23 images) pour
valider le rendu avant la production de masse.

---

## 1. Direction artistique

**Ambiance : doux & cosy, clair & coloré** (esprit Finch / Habits Garden).

- Style **illustration plate et arrondie**, contours doux (léger cerne clair ou pas
  de cerne), **couleurs pastel mais lumineuses**, dégradés très doux.
- Formes **rondes et mignonnes**, jamais anguleuses ni réalistes/effrayantes.
- Lumière douce et homogène (pas de contraste dur, pas d'ombre portée marquée).
- Cohérence totale entre toutes les plantes : même style, même épaisseur de trait,
  même niveau de saturation, même point de vue (**vue de face, légèrement de
  trois-quarts au-dessus**).

## 2. Spécifications techniques

| | Valeur |
|---|---|
| Format | **PNG**, canal alpha (fond **transparent**) |
| Dimensions | **512 × 512 px**, carré |
| Fond | **Transparent** — aucun décor, aucun sol, aucun cadre |
| Cadrage | Plante **centrée horizontalement**, **enracinée en bas-centre** sur une ligne de sol invisible commune |
| Marge | ~10 % de marge vide en haut et sur les côtés ; la plante « pose » vers le bas |
| Interdit | Pas de texte, pas de pot/jardinière, pas d'ombre portée, pas de bordure, pas de fond coloré |
| Échelle | La plante grandit **en hauteur ET en volume** d'un stade au suivant (même variété = même identité qui grossit) |

> **Important :** la « dorure » (bonus) et le cadre de l'herbier sont ajoutés **par
> l'app** (particules + cadre). Ne PAS les dessiner sur le sprite.

## 3. Stades par catégorie

Le nombre d'images par variété dépend de la catégorie :

| Catégorie | Élément | Stades | Progression |
|---|---|---|---|
| **Sport** | Fleurs | **3** | `stage_1` petite pousse (2 feuilles) → `stage_2` bouton/tige montée → `stage_3` fleur épanouie |
| **Activité** | Fruits & légumes | **2** | `stage_1` jeune plant → `stage_2` fruit/légume mûr et généreux |
| **Leçon** | Arbres | **4** | `stage_1` germe/pousse → `stage_2` arbuste → `stage_3` petit arbre → `stage_4` arbre mature |

Le **dernier stade** est l'état « accompli » : le plus beau et le plus complet.

## 4. Nommage & emplacement

Dépose les fichiers ainsi (l'app construit ces chemins automatiquement) :

```
assets/sprites/<variety_id>/stage_<n>.png
assets/sprites/<variety_id>/name.txt
```

- `<variety_id>` = l'identifiant technique de la variété (voir liste ci-dessous).
- `<n>` = numéro de stade, de `1` à N (3 fleurs / 2 fruits-légumes / 4 arbres).
- `name.txt` = **une seule ligne**, le nom affiché dans l'app (ex. `Coquelicot`).
  Pas besoin de le taper ailleurs (dans le `.tres` de la variété) : c'est ce
  fichier qui fait foi. Sans lui, l'app affiche l'id technique en repli
  (ex. `flower_004`) plutôt qu'un nom vide.

Exemple pour le Coquelicot : `assets/sprites/flower_001/stage_1.png`,
`.../stage_2.png`, `.../stage_3.png`, `.../name.txt` (contenant `Coquelicot`).

> L'app accepte aussi la variante **sans underscore** (`stage1.png`, `stage2.png`…)
> si ton outil de génération nomme les fichiers ainsi — mais `stage_<n>.png` reste
> la forme recommandée.

## 5. Lot pilote (à faire en premier — 23 images)

| variety_id | Nom | Catégorie | Stades |
|---|---|---|---|
| `flower_001` | Coquelicot | Fleur | 3 |
| `flower_002` | Tulipe | Fleur | 3 |
| `flower_003` | Bouton d'or | Fleur | 3 |
| `vegetable_001` | Carotte | Fruit/légume | 2 |
| `vegetable_002` | Tomate | Fruit/légume | 2 |
| `vegetable_003` | Courgette | Fruit/légume | 2 |
| `tree_001` | Chêne | Arbre | 4 |
| `tree_002` | Cerisier | Arbre | 4 |

Une fois le pilote validé dans l'app, on passe au catalogue complet
(~50 fleurs / ~50 fruits-légumes / ~12 arbres).

## 6. Prompts IA réutilisables

**Prompt de style (à mettre en préfixe de chaque génération) :**

> *Cute cozy flat illustration of a plant, soft rounded shapes, gentle pastel
> colors, soft even lighting, minimal soft outline, centered, rooted at the bottom
> center, front view slightly from above, isolated on a fully transparent
> background, no ground, no pot, no shadow, no frame, no text, mobile game asset,
> Finch / Habits Garden art style, 512x512.*

**Prompt négatif :** *photorealistic, harsh shadows, drop shadow, background,
scenery, pot, planter, frame, border, text, watermark, dark, scary, cluttered.*

**Compléter avec la variété + le stade :**

| Catégorie | Modèle à insérer |
|---|---|
| Fleur — stade 1 | « a tiny **{nom}** sprout, two small round leaves, just emerging » |
| Fleur — stade 2 | « a young **{nom}** with a closed bud on a slender stem, a few leaves » |
| Fleur — stade 3 | « a fully bloomed **{nom}** flower, vivid but soft petals, cheerful » |
| Fruit/légume — stade 1 | « a young **{nom}** plant, small leafy sprout, not yet fruiting » |
| Fruit/légume — stade 2 | « a ripe **{nom}**, plump and generous, ready to harvest » |
| Arbre — stade 1 | « a tiny tree seedling of a **{nom}**, a sprout with two leaves » |
| Arbre — stade 2 | « a small **{nom}** shrub, a few branches and leaves » |
| Arbre — stade 3 | « a young **{nom}** tree, rounded leafy canopy, slender trunk » |
| Arbre — stade 4 | « a mature **{nom}** tree, full rounded canopy, sturdy trunk » |

*Exemple complet (Coquelicot, stade 3) :* préfixe de style + « a fully bloomed
**poppy (coquelicot)** flower, vivid but soft red petals, cheerful » + prompt négatif.

## 7. Contrôle qualité (avant intégration)

- Fond **réellement transparent** (pas un damier ni du blanc).
- Plante **centrée** et **posée en bas** (baseline cohérente entre les 3/4 stades).
- Même **identité visuelle** entre les stades d'une même variété (couleur, style).
- Même **niveau de zoom/échelle** relative que les autres variétés de la catégorie.
- Aucune ombre/cadre/texte parasite.

> Petites variations de cadrage acceptables : je peux appliquer une normalisation
> légère à l'intégration si besoin (recadrage/rognage de la transparence).

---

## 8. Génération en batch (style verrouillé) — méthode recommandée

Objectif : produire toutes les images en **une seule session** avec un style
**identique** d'une image à l'autre. Principe : un **bloc de style figé** (le même
mot pour mot partout) + une **image d'ancrage** réutilisée en référence + une
**graine (seed) fixe**. Seul le sujet change d'une image à l'autre.

### 8.1 Recette de cohérence
1. **Génère d'abord l'image d'ancrage** : le stade final du Coquelicot
   (`flower_001` / stade 3). Itère jusqu'à ce que le style te plaise — c'est lui
   qui fixe la charte.
2. **Verrouille la graine** utilisée pour cette image (seed), et **réutilise-la**
   pour tout le batch (Midjourney `--seed`, SD/API `seed=…`, etc.).
3. **Réutilise l'ancre comme référence de style** si l'outil le permet
   (Midjourney `--sref <url>`, IP-Adapter, « in the exact same style as this
   image », ControlNet reference…).
4. Pour **chaque image** du manifeste : `BLOC DE STYLE` + `sujet` + `NÉGATIF`,
   même seed, même référence. Ne change QUE le `sujet`.

### 8.2 Bloc de style (à copier tel quel, en préfixe de chaque prompt)
```
Cute cozy flat illustration, soft rounded shapes, gentle pastel colors, soft even
lighting, minimal soft outline, single plant centered and rooted at the bottom
center, front view slightly from above, isolated on a fully transparent
background, no ground, no pot, no shadow, no frame, no text, consistent mobile
game asset style (Finch / Habits Garden), 512x512.
```

### 8.3 Prompt négatif (le même pour tout le batch)
```
photorealistic, harsh shadows, drop shadow, background, scenery, pot, planter,
frame, border, text, watermark, dark, scary, cluttered, multiple plants
```

### 8.4 Manifeste des 23 images du pilote
Prompt complet d'une ligne = **§8.2** + colonne *Sujet* + **§8.3**. Le fichier de
sortie va dans `assets/sprites/<dossier>/stage_<n>.png`.

| # | Fichier de sortie | Sujet (à insérer entre style et négatif) |
|---|---|---|
| 1 | `flower_001/stage_1.png` | a tiny red poppy (coquelicot) sprout, two small round green leaves, just emerging |
| 2 | `flower_001/stage_2.png` | a young red poppy plant, one closed bud on a slender stem, a few leaves |
| 3 | `flower_001/stage_3.png` | a fully bloomed red poppy flower, soft red petals, dark center, cheerful **(image d'ancrage)** |
| 4 | `flower_002/stage_1.png` | a tiny tulip sprout, two small round green leaves, just emerging |
| 5 | `flower_002/stage_2.png` | a young tulip plant, one closed bud on an upright stem, a couple of long leaves |
| 6 | `flower_002/stage_3.png` | a fully bloomed pink tulip flower, soft rounded petals, cheerful |
| 7 | `flower_003/stage_1.png` | a tiny buttercup (bouton d'or) sprout, two small round leaves, just emerging |
| 8 | `flower_003/stage_2.png` | a young buttercup plant, a small closed bud on a thin stem, small leaves |
| 9 | `flower_003/stage_3.png` | a fully bloomed bright yellow buttercup flower, soft glossy petals, cheerful |
| 10 | `vegetable_001/stage_1.png` | a young carrot plant, small leafy green sprout, no root showing yet |
| 11 | `vegetable_001/stage_2.png` | a ripe orange carrot with lush green leafy top, plump, ready to harvest |
| 12 | `vegetable_002/stage_1.png` | a young tomato plant, small leafy green sprout, not yet fruiting |
| 13 | `vegetable_002/stage_2.png` | a ripe tomato plant with plump red tomatoes and green leaves, ready to harvest |
| 14 | `vegetable_003/stage_1.png` | a young zucchini (courgette) plant, small leafy green sprout, not yet fruiting |
| 15 | `vegetable_003/stage_2.png` | a ripe green zucchini (courgette) with big leaves, plump, ready to harvest |
| 16 | `tree_001/stage_1.png` | a tiny oak tree seedling, a sprout with two small leaves |
| 17 | `tree_001/stage_2.png` | a small oak sapling shrub, a few branches and rounded leaves |
| 18 | `tree_001/stage_3.png` | a young oak tree, rounded leafy green canopy, slender trunk |
| 19 | `tree_001/stage_4.png` | a mature oak tree, full rounded leafy canopy, sturdy trunk, a few acorns |
| 20 | `tree_002/stage_1.png` | a tiny cherry tree seedling, a sprout with two small leaves |
| 21 | `tree_002/stage_2.png` | a small cherry tree sapling shrub, a few branches with small leaves |
| 22 | `tree_002/stage_3.png` | a young cherry tree with a rounded canopy and a few pink blossoms, slender trunk |
| 23 | `tree_002/stage_4.png` | a mature cherry tree in bloom, full canopy covered in soft pink blossoms, sturdy trunk |

### 8.5 Après génération
- Vérifie le **contrôle qualité §7** (fond transparent, cadrage, cohérence).
- Dépose les fichiers dans `assets/sprites/<dossier>/stage_<n>.png`.
- Ajoute aussi `assets/sprites/<dossier>/name.txt` (une ligne, le nom de la
  colonne « Nom » du tableau ci-dessus) — c'est lui qui donne le nom affiché.
- Les sprites (et noms) apparaissent automatiquement dans l'app (aucun code à
  écrire) ; les variétés sans image gardent le repli procédural, celles sans
  `name.txt` affichent leur id technique en attendant.

### 8.6 Catalogue complet (plus tard)
Même méthode : garder **le même bloc de style, la même seed et la même image
d'ancrage** que le pilote pour que les ~112 variétés restent cohérentes avec les 8
premières. Je fournirai le manifeste étendu (id + noms) quand on y sera.
