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
```

- `<variety_id>` = l'identifiant exact de la variété (voir liste ci-dessous).
- `<n>` = numéro de stade, de `1` à N (3 fleurs / 2 fruits-légumes / 4 arbres).

Exemple pour le Coquelicot : `assets/sprites/flower_001/stage_1.png`,
`.../stage_2.png`, `.../stage_3.png`.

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
