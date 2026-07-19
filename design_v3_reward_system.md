# Hebdi — Design v3 : Refonte du système de récompenses / progression

> **Statut de ce document.** Spécification proposée, **non implémentée** — vient
> remplacer intégralement la **Partie 7 (« Badges et récompenses réelles »)** du
> [`design_v2.md`](design_v2.md), et introduit une nouvelle couche entre le
> Jardin (§3) et l'Herbier (§6) de ce même document. Tout ce qui suit est marqué
> **[À FAIRE]** par défaut sauf mention contraire. Les points encore ouverts sont
> signalés **[POINT OUVERT]**.
>
> **Principe directeur inchangé : jamais punitif.** Toute nouvelle mécanique de
> ce document doit respecter la règle du design v2 (§1) : rien de ce qui est déjà
> acquis ne peut être perdu, et aucune mécanique ne doit créer un sentiment
> d'urgence anxiogène (FOMO).

---

## 1. Vue d'ensemble

Le système actuel (badge = monnaie unique, échangée directement contre des
récompenses réelles) est remplacé par une **économie à plusieurs couches**. La
monnaie s'appelle désormais **Pièces d'or** (thème fantasy léger, cohérent avec
l'idée de « petite ferme » qui devient aussi un petit commerce) :

```
Jardin (croissance) → Inventaire (stock) → Marché (vente) → Pièces d'or
                                ↓
                        Herbier (collection, inchangé, permanent)

Pièces d'or → Boutique (graines, accessoires, déco jardin)
Monnaie/Récolte/Ventes/Quêtes/Ancienneté → Succès (ex-"badges", vitrine pure)
```

> **Récompenses réelles mises de côté.** Le mécanisme de récompenses réelles
> échangeables (design v2 §7.2) n'est **pas repris** dans cette itération — il
> pourra être revisité dans une version ultérieure, potentiellement avec sa
> propre monnaie dédiée. Pour l'instant, les Pièces d'or ne servent qu'à
> l'économie interne du jeu (boutique, graines, accessoires, déco).

Deux systèmes qui portaient le même nom sont maintenant séparés :
- **Herbier** (§6 du design v2, inchangé) : trace *permanente* de découverte,
  jamais perdue, jamais consommée.
- **Inventaire** (nouveau, §2 ci-dessous) : stock *consommable* de plantes
  récoltées, vendable ou utilisable en bouquet/panier.

---

## 2. Inventaire

- Chaque plante qui atteint son **stade final** rejoint l'inventaire comme item
  consommable (en plus de mettre à jour l'Herbier, qui n'est jamais affecté par
  ce qui suit).
- L'inventaire est consommé par la vente (§3) ou la composition d'un
  bouquet/panier (§4).
- Vendre ou utiliser la dernière copie d'une variété **ne retire rien** de
  l'Herbier : les deux systèmes sont totalement indépendants une fois la
  variété rencontrée.

---

## 3. Marché simulé

- Chaque variété a un **prix de base**, dépendant de sa rareté (voir §5).
- Le prix fluctue chaque semaine de façon **« météo »** : variation aléatoire
  bornée à **±20 %** autour du prix de base, tirée indépendamment de tout
  historique ou action du joueur. Pas de mémoire, pas de réaction aux ventes du
  joueur — volontairement simple, pour éviter :
  - l'anxiété du « je dois vendre avant que ça baisse » ;
  - les stratégies d'abus (acheter/revendre en boucle).
- **Règle anti-abus** : tout ce qui a été **acheté** en boutique (graines,
  accessoires, décorations) est **non revendable**. Seul ce qui est **récolté**
  dans le jardin peut être vendu.

---

## 4. Bouquets et paniers

- Le joueur assemble jusqu'à **4 plantes** de sa catégorie (fleurs → bouquet,
  fruits/légumes → panier) depuis l'inventaire.
- **Composition libre**, y compris plusieurs fois la même variété.
- **Valeur = somme des prix marché des 4 plantes × multiplicateur de diversité.**
  - 1 seule variété répétée ×4 → multiplicateur **négligeable** (proche de 1,
	juste assez pour que ce ne soit jamais désavantageux vs vente individuelle).
  - Chaque variété distincte supplémentaire dans la composition augmente le
	multiplicateur.
  - **[PROPOSITION à valider]** barème indicatif :

	| Variétés distinctes dans le bouquet | Multiplicateur |
	|---|---|
	| 1 (ex: 4× la même fleur) | ×1.05 |
	| 2 | ×1.15 |
	| 3 | ×1.30 |
	| 4 (toutes différentes) | ×1.50 |

  - Objectif explicite : encourager la récolte diversifiée plutôt que la vente
	en vrac de la première variété venue.
- Un bouquet/panier terminé peut porter un **accessoire** (§6), qui ajoute un
  bonus multiplicatif additionnel compris entre **×1.10 et ×1.30** selon
  l'accessoire (ruban, panier, emballage…), cumulé avec le multiplicateur de
  diversité ci-dessus.

---

## 5. Graines et rareté

- **Une seule plante par catégorie et par cycle**, comme aujourd'hui (une
  parcelle = une plante). Ce qui change, c'est **la source de la graine**
  plantée à chaque nouveau cycle.
- **Pool commun (par défaut)** : si le joueur n'a rien acheté en boutique, le
  cycle suivant plante automatiquement une graine tirée au sort dans le pool
  commun de la catégorie — c'est la mécanique actuelle de tirage uniforme
  (design v2 §4.2), inchangée.
- **Graines de rareté supérieure (nouveau)** : 3 paliers au-dessus de « commune »
  (peu commune / rare / légendaire), achetables en boutique avec des Pièces d'or.
  - Acheter une graine **désactive l'onglet graines de la boutique** jusqu'à ce
	qu'elle soit plantée.
  - Au début du cycle suivant, **c'est cette graine achetée qui est plantée à
	la place du tirage commun** — elle remplace le tirage automatique pour ce
	cycle-là, elle ne s'y ajoute pas. Une seule plante pousse par catégorie et
	par cycle, comme aujourd'hui.
  - Une fois plantée, l'onglet se réactive en boutique et le tirage commun
    reprend son cours normal au cycle suivant (sauf nouvel achat).

---

## 6. Accessoires de personnalisation

- Achetables en boutique (ruban, panier, emballage, etc.), payés en Pièces d'or.
- Effet : bonus de valeur de vente sur le bouquet/panier qui les porte, compris
  entre **×1.10 et ×1.30** selon l'accessoire, volontairement modéré pour ne pas
  devenir une stratégie d'optimisation dominante — leur rôle principal est de
  **répondre à des exigences précises de quêtes client** (§7), pas de maximiser
  le profit.

---

## 7. Quêtes clients

- Un client formule une demande ponctuelle : bouquet/panier avec des critères
  précis (ex. « un bouquet avec un ruban rouge », « un panier de 3 variétés
  différentes »).
- Récompense : bonus de monnaie + progression vers les succès liés aux quêtes
  (§9).
- **[V2 / plus tard]** PNJ nommés avec système d'affection façon Stardew Valley
  — volontairement **hors scope de cette première itération**, pour ne pas
  bloquer le reste du revamp sur la partie la plus lourde à développer.

---

## 8. Petits boulots (quête quotidienne annexe)

- Une tâche courte et variée par jour (lecture, hydratation, méditation, etc.),
  **indépendante des 3 catégories principales** (Sport / Activité / Leçon).
- Optionnelle, récompense une petite somme de monnaie.
- **Aucune pénalité si ignorée** — cohérent avec le principe « jamais punitif ».
- Recoupe partiellement l'idée de 4e catégorie bien-être évoquée en V2 dans le
  design v2 (§10), mais reste volontairement une **quête annexe**, pas une vraie
  catégorie de croissance avec sa propre plante.

---

## 9. Personnalisation du jardin (sink cosmétique)

- Achats plus onéreux en boutique : décorations de parcelle (clôtures, chemins,
  météo, thèmes visuels).
- Aucun impact sur le gameplay — uniquement un sink de monnaie à long terme et
  un levier d'attachement visuel au jardin.

---

## 10. Succès / Titres (renommage de « badge »)

- Le mot **« badge »** ne désigne plus une monnaie mais devient un système de
  **succès/titres**, purement vitrine, déclenché par des accomplissements
  variés et non exclusifs :
  - récolte cumulée (nombre de plantes récoltées)
  - ancienneté (jours/mois d'utilisation)
  - monnaie possédée (paliers cumulés, pas juste le solde courant)
  - ventes spécifiques (ex. premier bouquet 4 variétés vendu)
  - complétion de l'Herbier (paliers de %)
  - quêtes clients complétées
- Aucun succès n'est dépensable — ils ne font que s'accumuler, à l'inverse de la
  monnaie qui, elle, circule.

---

## 11. Récompenses réelles — **[MIS DE CÔTÉ]**

Le design v2 (§1, §7.2) faisait des récompenses réelles échangées contre des
badges le cœur émotionnel de l'app. **Cette itération ne reprend pas ce
mécanisme** : les Pièces d'or ne servent qu'à l'économie interne (boutique,
graines, accessoires, décoration de jardin). Aucune grille de coûts vers des
récompenses réelles n'est définie pour l'instant.

Ce choix est assumé comme **temporaire** : le sujet pourra être revisité dans
une version ultérieure, potentiellement avec sa propre monnaie dédiée pour ne
pas dépendre des fluctuations du marché interne. À ce moment-là, il faudra
requalifier la vision de l'app (§1 du design v2), qui présente aujourd'hui les
récompenses réelles comme un pilier — pour l'instant ce pilier est en pause,
pas supprimé.

---

## 12. Impacts sur le reste du design v2

| Section design v2 affectée | Impact |
|---|---|
| §6 Herbier | Inchangé dans son fonctionnement ; devient la couche « permanente » à côté de l'Inventaire (nouveau, consommable). |
| §7 Badges et récompenses réelles | **Remplacée intégralement** par ce document. La partie « échange contre récompenses réelles » (§7.2) n'est pas reprise pour l'instant (voir §11 de ce doc). |
| §1 Vision | La mention des « vraies récompenses » comme pilier reste dans la vision long terme, mais n'est plus implémentée dans cette itération — pilier en pause, pas retiré. |
| §9 État d'implémentation V1 | Toute la Partie 7 de ce document est à ajouter comme nouvelles lignes **[À FAIRE]**. |
| §10 Prévu pour plus tard (V2) | Le système NPC/affection (§7 de ce doc), les récompenses réelles (§11 de ce doc) et les collections saisonnières restent V2. Les « petits boulots » (§8) anticipent partiellement la 4e catégorie bien-être déjà notée en V2. |

---

## 13. Décisions actées

1. **Récompenses réelles** : mises de côté pour cette itération, potentiellement
   revisitées en V2 (voir §11).
2. **Graine premium** : remplace le tirage commun du cycle, une seule plante par
   catégorie et par cycle (voir §5).
3. **Nom de la monnaie** : **Pièces d'or**.
4. **Barème de diversité** (§4) : validé tel que proposé (×1.05 / ×1.15 / ×1.30 /
   ×1.50). **Bonus accessoire** (§6) : ×1.10 à ×1.30 selon l'accessoire, cumulé
   avec le multiplicateur de diversité.

### Reste à calibrer (hors décisions de principe)

- Prix de base par variété/rareté sur le marché.
- Coût en Pièces d'or des graines rares, accessoires et décorations de jardin.
- Seuils précis des succès (§10).
