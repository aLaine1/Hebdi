# Document de design v2 — Hebdi

> **À propos de cette version.** Ce document remplace `initial_design.md` et décrit
> l'application **telle qu'elle est réellement implémentée** (prototype V1
> fonctionnel), en intégrant les décisions prises pendant le développement. Les
> écarts assumés par rapport au design initial sont signalés par un bloc
> **« Évolution vs design initial »**. Ce qui reste prévu mais non implémenté est
> marqué **[À FAIRE]** ou **[V2]**.

---

## 1. Vision

Une application mobile simple et légèrement ludique pour aider à accomplir des
tâches quotidiennes (sport, apprentissage, loisirs), en particulier le soir en
rentrant du travail. Le cœur de l'expérience : chaque habitude tenue fait grandir
une plante dans une **petite ferme/jardin**, que l'on collectionne dans un
**herbier**. Les accomplissements importants donnent des **badges** échangeables
contre de **vraies récompenses** choisies par l'utilisateur.

Positionnement : plus simple qu'Habitica (pas de configuration lourde, pas de RPG
complexe), plus riche qu'un tracker minimaliste (Streaks, Loop), dans l'esprit de
Habits Garden / Finch mais avec une collection à plusieurs dimensions.

**Principe directeur : jamais punitif.** Aucune mécanique ne fait perdre quelque
chose d'acquis. La motivation vient de la progression et de la collection, pas de
la peur de perdre. Ce principe est respecté partout : pas de « mort » de plante,
une semaine ratée n'annule aucun progrès et s'affiche simplement `0/3` dans le
suivi (un fait, pas une punition).

---

## 2. Catégories et mapping

Trois catégories indépendantes, affichées comme trois **parcelles** en parallèle,
chacune avec sa propre plante en cours. **Ordre d'affichage fixe partout**
(parcelles, onglets Herbier, colonnes Suivi) : Sport → Activité → Leçon.

| Catégorie (`id`) | Élément cultivé | Type de cycle | Fréquence cible (suivi) |
|---|---|---|---|
| Sport (`sport`) | Fleurs 🌸 | Hebdomadaire | 3× / semaine |
| Activité (`activity`) | Fruits & légumes 🥕 | Hebdomadaire | 2× / semaine |
| Leçon (`lesson`) | Arbres 🌳 | **Mensuel** | 1× / semaine |

La *fréquence cible* ne sert qu'au tableau de suivi (heatmap couleur) : elle est
indépendante de la mécanique de pousse. L'ordre unique vient de `CATEGORY_PATHS`
([content_db.gd](autoload/content_db.gd)) et de l'ordre des parcelles dans
[Garden.tscn](scenes/garden/Garden.tscn).

**[V2]** Ajout possible d'une 4e catégorie (bien-être / sommeil → élevage
d'animaux). Non prévu à court terme ; les 3 catégories sont actuellement définies
en dur dans le chargement du contenu.

---

## 3. Mécanique de croissance

### 3.1 Cycles, stades et unité d'arrosage

L'app distingue deux **échelles de cycle**, unifiées par la même règle de pousse :
1 arrosage = +1 stade, jusqu'au cap de la catégorie ; l'arrosage suivant donne de
l'engrais.

| | Fleurs (Sport) | Fruits (Activité) | Arbre (Leçon) |
|---|---|---|---|
| Type de cycle | Hebdo | Hebdo | **Mensuel** |
| Durée d'un cycle | 1 semaine ISO | 1 semaine ISO | 1 mois calendaire |
| Unité d'un « arrosage » | 1 jour | 1 jour | 1 semaine |
| Nombre de stades (`max_stage`) | **3** | **2** | **4** |
| Arrosage max | 1 / jour | 1 / jour | 1 / semaine |

> **Évolution vs design initial.** Le design initial prévoyait « 3 stades » pour
> toutes les plantes (§3.1) mais décrivait déjà l'arbre comme « plus lent, 1 par
> mois, 1 session d'apprentissage par semaine » (§4.1). L'implémentation a tranché :
> **l'arbre est un cycle mensuel à 4 stades** (arrosé 1×/semaine), les **fleurs à
> 3 stades**, et les **fruits à 2 stades** (2/2) plus un **stade secret** à l'engrais
> (voir §3.2).

### 3.2 Gestion du surplus et « dorure »

Pour éviter l'impression d'effort perdu au-delà du cap de stades, l'arrosage
excédentaire donne un **bonus doré** (cadre doré dans l'herbier, particules et
pastilles dorées dans le jardin). L'origine du bonus **dépend du type de cycle** :

- **Fleurs & fruits (Sport, Activité)** : chaque arrosage au-delà du stade final
  donne un **engrais**. Au moins un engrais → plante dorée : les **pastilles de
  pousse passent de blanc à doré**, avec les particules. Même règle pour les deux,
  seul le nombre de pastilles change (3 pour les fleurs, 2 pour les fruits). Un
  fruit se complète donc à **2/2** (2 pastilles blanches), puis un **3ᵉ arrosage
  bonus** (3/2) dore ses 2 pastilles.
- **Arbre (Leçon)** : l'engrais a peu de sens sur un rythme d'1×/semaine. Le bonus
  doré devient un **objectif secret de régularité** : les 4 semaines qui ont fait
  grandir l'arbre se sont **suivies sans interruption**.

> **Évolution vs design initial.** La dorure était classée en V2 dans le scope
> minimal (§9.3) ; elle est finalement implémentée dès la V1. La règle spécifique
> à l'arbre (4 semaines consécutives) est un ajout, l'engrais ne s'y appliquant pas.

### 3.3 Semaine/cycle raté ou incomplet

- Aucune perte, aucune « mort » de plante.
- En dessous du cap, la plante reste bloquée à son stade atteint.
- Une plante **au moins au stade 1** rejoint l'herbier en fin de cycle, marquée
  « incomplète » si elle n'a pas atteint son stade final. Une plante **jamais
  arrosée (stade 0)** n'est pas considérée comme « rencontrée » : elle reste
  verrouillée dans l'herbier plutôt que d'y apparaître vide.
- Une variété incomplète peut être **complétée plus tard** si l'utilisateur
  retombe dessus par tirage aléatoire (les incomplètes restent dans le pool).

---

## 4. Système de collection

### 4.1 Volume cible

- **Fleurs** : ~50 variétés · **Fruits & légumes** : ~50 variétés · **Arbres** : ~12
  (1 par mois → collection annuelle).
- À raison d'1 nouvelle graine par cycle, la collection complète d'une catégorie
  prend ~1 an.
- **État actuel [À FAIRE]** : 8 variétés de démonstration seulement (3 fleurs,
  2 arbres, 3 fruits). Le rendu des plantes est **procédural** (formes dessinées
  au runtime) en attendant de vrais sprites — les champs sprite existent déjà sur
  la ressource `PlantVarietyDef` mais ne sont pas encore renseignés.

### 4.2 Tirage de la graine

- **Aléatoire uniforme** parmi les variétés **non encore complétées** de la
  catégorie. Une variété déjà complète sort du pool ; une incomplète peut
  retomber. Si toutes sont complètes, le tirage repioche dans l'ensemble.

> **Décision (point ouvert du design initial tranché).** Pas de tirage de couleur
> pondéré par la performance de la semaine précédente. Tirage **100 % uniforme**,
> plus simple et suffisant pour la V1.

### 4.3 Collections saisonnières **[V2]**

Après la collection de base, ajout de pools saisonniers (printemps/été/automne/
hiver). Le champ `season` est déjà présent sur les variétés (`""` = collection de
base) mais inactif.

---

## 5. Tableau de suivi (Tracker)

Vue permanente façon « raid tracker » : un **tableau** avec **une ligne par
semaine ISO** de l'année en cours et **une colonne par catégorie**. Chaque cellule
est colorée selon le taux de complétion et affiche le compte brut `X/Y`.

| Complétions / semaine | Couleur |
|---|---|
| 100 % | Vert |
| Intermédiaire | Dégradé jaune → orange |
| 0 % | Rouge |
| Semaine future / sans donnée | Case grisée |

- Les lignes de toute l'année sont générées à l'avance et grisées tant qu'aucune
  donnée n'existe ; la vue se cale automatiquement sur la semaine courante.
- L'historique se remplit tout seul, y compris pour les semaines où l'app est
  restée fermée (comblées à `0/cible`) et pour les catégories à cycle mensuel
  (une entrée par semaine ISO écoulée, indépendamment de la fin du mois).

> **Décision (vue annuelle abandonnée).** Le design initial évoquait aussi une
> « vue année en mini-carrés façon heatmap GitHub ». **La table actuelle suffit
> pour le suivi** ; la vue annuelle en mini-carrés n'est pas retenue.

---

## 6. L'Herbier (vue collection)

- Une grille **par catégorie** (onglets), affichant **toutes** les variétés de la
  collection.
- Compteur `X / Total` par catégorie.
- Chaque case part **verrouillée** (silhouette générique, nom masqué « ??? »).
  Le **sprite** et le **nom** se révèlent séparément :
  - dès qu'une variété est **rencontrée** (stade > 0), le **sprite réel** de la
    case suit la progression en direct (mis à jour à chaque nouveau stade) ;
  - le **nom**, lui, reste masqué « ??? » (façon Pokédex) tant que la variété
    n'a pas atteint son **stade final** (3/3 fleur, 2/2 fruit/légume, 4/4
    arbre) — seul le nom est le vrai « spoiler », le sprite ne l'est pas.
- Une case complétée affiche le nom, le meilleur stade atteint, et un **cadre** :
  argent (complet) ou **or** (complet + doré). Redécouvrir une variété met à jour
  son meilleur stade sans jamais régresser ni dupliquer l'entrée. Le compteur
  `X / Total` ne compte que les variétés révélées (complétées).

> **Évolution vs design initial.** Pas de filtres séparés (obtenus / manquants /
> rares) : l'état visuel de chaque case (verrouillée / argent / or) porte déjà
> toute l'information. La semaine d'obtention est stockée mais pas affichée dans
> la case pour l'instant.

---

## 7. Badges et récompenses réelles

### 7.1 Déclenchement des badges

- **Un badge par catégorie**, avec un seuil qui dépend du rythme de la plante :

| Catégorie | Badge | Seuil (cycles complets) |
|---|---|---|
| Sport (fleurs) | Bouquet | **4** plantes complétées |
| Activité (fruits) | Panier | **4** plantes complétées |
| Leçon (arbre) | Arbre | **1** arbre complété |

- Le crédit se fait **au moment où la plante atteint son stade final** (une fois
  par cycle), pas à la fin de la semaine/mois : un bouquet/panier terminé compte
  immédiatement.
- **Fleurs & fruits** : il faut **4 plantes complétées** (4 semaines à 100 %) pour
  un badge Bouquet/Panier — l'idée de « collection » (un bouquet, un panier).
- **Arbre** : un arbre met ~1 mois (4 arrosages hebdo) à pousser ; **le compléter
  suffit** à obtenir un badge (seuil 1). Pas de notion de « verger » à assembler.

> **Décision confirmée : les cycles n'ont PAS à être consécutifs.** Le design
> initial parlait de « 4 semaines vertes d'affilée ». Ce choix a été **délibérément
> changé** : compter des cycles complets non consécutifs est plus cohérent avec le
> principe « jamais punitif » — une semaine ratée ne remet pas le compteur à zéro,
> elle ne fait juste pas avancer vers le badge. L'idée de « régularité
> consécutive » est conservée ailleurs, comme **bonus doré secret de l'arbre**
> (cf. §3.2).

> **Évolution vs design initial.** Le scope V1 (§9.6) ne prévoyait qu'un seul type
> de badge ; l'implémentation en propose **trois**, un par catégorie.

### 7.2 Boutique de récompenses réelles

- Les badges sont une **monnaie unique et fongible** : peu importe de quelle
  catégorie ils viennent à la dépense (le détail par catégorie est conservé pour
  la collection, jamais décrémenté).
- Chaque récompense a un **coût en badges**. L'échange **consomme** les badges,
  sans retour en arrière (dépense assumée, cohérente avec le principe directeur).
- Récompenses par défaut proposées, pour ne pas laisser un écran vide :

| Récompense | Coût |
|---|---|
| Petit plaisir (café, snack…) | 1 badge |
| Moyen plaisir (sortie, resto…) | 3 badges |
| Grand plaisir (achat, week-end…) | 8 badges |

- **[À FAIRE]** Édition de la liste de récompenses depuis l'app (les récompenses
  sont pour l'instant définies dans les données du projet, pas éditables en jeu).

---

## 8. Notifications et contexte d'usage

Objectif : aider à se motiver le soir en rentrant du travail.
- Rappel doux quotidien, **heure configurable** (par défaut 19 h 00), un seul par
  jour, ton non culpabilisant (ex. « Ta parcelle t'attend 🌱 »).
- Pas de notification de relance en cas d'oublis répétés.

**Implémentation.** Le rappel quotidien répété est branché sur Android via le
plugin communautaire **cengiz-pz « Notification Scheduler »** (min Godot 4.7). Le
câblage est isolé dans le service `ReminderService`
([autoload/reminder_service.gd](autoload/reminder_service.gd)), qui ne référence
**aucune** classe du plugin : tout le couplage vit dans un backend chargé
uniquement sur Android ([autoload/reminder_backend_android.gd](autoload/reminder_backend_android.gd)).
Hors Android (ou tant que le plugin n'est pas installé), le service est un no-op
propre — le réglage de l'heure reste sauvegardé, seule l'émission réelle est
absente.

- La permission `POST_NOTIFICATIONS` (obligatoire Android 13+) est demandée **au
  premier lancement** ; en cas de refus, rien n'est planifié (jamais culpabilisant).
- Changer l'heure annule le rappel précédent et en replanifie un (même identifiant
  fixe) à la prochaine occurrence, répété toutes les 24 h.
- Icône de statut monochrome `ic_stat_reminder` : placée dans le dossier d'assets
  que le plugin attend, `assets/NotificationSchedulerPlugin/android/drawable/`. À
  l'export, le plugin recopie automatiquement ce dossier vers `android/build/res/`
  (voir `NotificationSchedulerPlugin.gd::_export_begin`). Source SVG éditable :
  [assets/notification/ic_stat_reminder.svg](assets/notification/ic_stat_reminder.svg).

**Statut : vérifié de bout en bout** sur émulateur Pixel 8 (Android 16, API 36) —
permission demandée au 1er lancement, planification avec le bon délai (calculé sur
l'horloge murale), alarme déclenchée à l'heure, notification postée avec le bon
canal, titre et icône.

> **Prérequis de build.** Le plugin doit être installé dans l'éditeur Godot (dépose
> `addons/NotificationSchedulerPlugin/`, AAR natif inclus). L'export Android requiert
> un chemin JDK valide dans les réglages d'éditeur Godot (`export/android/java_sdk_path`,
> ex. le JBR d'Android Studio). Build : `Godot --headless --export-debug "Android"
> builds/android/hebdi.apk`. Non testable hors appareil/émulateur Android 13+.

---

## 9. État d'implémentation V1

| Fonctionnalité | État |
|---|---|
| 3 catégories, 1 tâche par catégorie | ✅ |
| Croissance à stades (3 hebdo / 4 mensuel) + engrais | ✅ |
| Tirage aléatoire uniforme de la graine | ✅ |
| Dorure (engrais + régularité secrète de l'arbre) | ✅ |
| Tableau de suivi hebdo (heatmap couleur + `X/Y`) | ✅ |
| Herbier (grille, verrouillage, cadres or/argent) | ✅ |
| 3 badges (1 par catégorie), déclenchement non consécutif | ✅ (vérifié sur émulateur) |
| Boutique de récompenses (échange de badges) | ✅ |
| Sauvegarde JSON avec migration de schéma | ✅ |
| Mode développeur (pousse, complétion, badges, reset, **simulation de date**) | ✅ |
| Notifications locales (rappel quotidien Android) | ✅ |
| **Tests unitaires** (IsoWeek + rollover + SpriteLibrary) | ✅ (runner headless `tests/`) |
| Thème global cosy/clair (Baloo 2, palette, cartes) | ✅ |
| Pipeline de sprites (SpriteLibrary + repli procédural) | ✅ (prêt ; images à produire) |
| **Sprites par variété** (images) | ⏳ **[À FAIRE]** (voir `docs/sprite_spec.md`, repli procédural en attendant) |
| **Contenu complet (~112 variétés)** | ⏳ **[À FAIRE]** (8 de démo) |
| **Éditeur de récompenses in-app** | ⏳ **[À FAIRE]** |

### Fiabilité du moteur temporel

Toute la logique de dates passe par un **seam d'horloge unique** dans
[`IsoWeek`](scripts/util/iso_week.gd) (`_now_provider`) : par défaut l'heure murale
réelle, remplaçable par une date fixe (tests) ou décalée par `dev_offset_seconds`
(simulation). Cela permet deux choses :

- **Tests unitaires headless** dans [`tests/`](tests/) — `IsoWeek` (semaines ISO
  52/53, bornes d'année, `next_week_id`, backfill) et le rollover de `HabitService`
  (crédit à la complétion, seuils de badge, comblement du heatmap, herbier).
  Lancer : `godot --headless res://tests/RunTests.tscn` (code de sortie = nb d'échecs).
  Exclus de l'export Android.
- **Outil dev « avancer la date simulée »** (Réglages, mode dev) : bump l'horloge
  d'1 semaine / 1 mois puis laisse `check_week_rollover` s'exécuter — exerce le VRAI
  chemin de rollover (backfill, herbier, badges) qu'on ne verrait sinon qu'avec de
  vraies semaines qui passent.

---

## 10. Prévu pour plus tard (V2)

- Collections saisonnières (printemps/été/automne/hiver).
- 4e catégorie bien-être/sommeil avec système d'élevage d'animaux.
- Tirage de variété pondéré par la performance (couleurs rares), si souhaité.

### Points du design initial désormais tranchés

- **Tirage de couleur** : uniforme, pas de pondération en V1.
- **Nombre de badges pour les récompenses** : 1 / 3 / 8 badges (petit / moyen / grand).
- **Consécutivité des badges** : non consécutifs (décision assumée, cf. §7.1).
- **Vue annuelle du suivi** : abandonnée au profit de la table.
