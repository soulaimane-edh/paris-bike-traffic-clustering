# Classification des profils horaires des compteurs cyclables à Paris

**Comment les profils de fréquentation des compteurs cyclables parisiens se distinguent-ils selon l’heure et le type de jour ?**

Ce projet de science des données analyse les comptages cyclables de Paris en 2024. Il construit un profil horaire normalisé pour chaque compteur, puis regroupe les profils similaires avec une classification ascendante hiérarchique (CAH) de Ward. Une ACP facilite la visualisation et K-means sert de méthode de comparaison.

Projet réalisé par **Soulaimane ED-DAHMANI**, Université de Strasbourg, dans le cadre du cours *Science des données et IA pour l’actuariat*.

## Données et périmètre

- **Source :** [Paris Data — historique des comptages horaires de vélos](https://opendata.paris.fr/explore/dataset/comptage-velo-historique-donnees-compteurs/information/).
- **Période étudiée :** année 2024 ; heures interprétées dans le fuseau `Europe/Paris`.
- **Observations initiales :** 1 505 640 lignes et six colonnes sélectionnées.
- **Sélection :** 178 identifiants après nettoyage, 160 avec au moins 90 % de couverture annuelle, puis **159 compteurs** après exclusion d’un compteur avec de longues périodes de comptages nuls.
- **Unité de classification :** un identifiant de compteur. Un même site peut comporter plusieurs compteurs.

Le fichier préparé [`data/profils_compteurs_2024.csv`](data/profils_compteurs_2024.csv) contient les 159 identifiants et 48 proportions par compteur. Le fichier brut, d’environ 1,6 Go une fois décompressé, n’est pas inclus dans le dépôt. Le portail de Paris Data fournit la source et ses conditions d’utilisation.

## Méthode

1. **Préparer les données.** Contrôle des identifiants, dates, doublons, couverture temporelle et comptages nuls. Les zéros observés sont inclus dans le calcul des moyennes ; ils ne sont pas tous assimilés à des données manquantes.
2. **Construire 48 variables.** Pour chaque compteur, calculer le comptage moyen pour chaque heure de la journée, séparément en semaine et le week-end : 24 + 24 créneaux.
3. **Normaliser.** Diviser chacune des 48 moyennes par leur somme pour le même compteur. Les proportions somment à 1 et décrivent la forme du profil indépendamment du volume global de trafic.
4. **Regrouper.** Calculer les distances euclidiennes entre les profils et appliquer la CAH avec `ward.D2`. Comparer les partitions de 2 à 6 groupes à l’aide de la silhouette moyenne.
5. **Visualiser et comparer.** Projeter les profils sur les deux premiers axes d’une ACP centrée, non réduite, puis comparer la partition retenue à K-means avec deux groupes et 25 initialisations.

> Une proportion horaire est calculée par rapport à la somme des 48 moyennes horaires du compteur. Elle ne représente pas directement la part de tous les passages annuels.

## Résultats principaux

| Indicateur | Résultat observé |
|---|---:|
| Nombre de groupes retenus par la CAH | 2 |
| Effectifs des groupes | 72 et 87 compteurs |
| Silhouette moyenne de la CAH à 2 groupes | 0,312 |
| Silhouette moyenne de K-means à 2 groupes | 0,322 |
| Accord CAH / K-means après correspondance des groupes | 151 / 159 compteurs (94,97 %) |
| Variance représentée par les deux premiers axes de l’ACP | 61,23 % + 20,34 % = 81,57 % |

La partition en deux groupes présente la silhouette la plus élevée **parmi les découpages testés de 2 à 6 groupes**. Le score reste modéré : les groupes ne sont pas parfaitement séparés.

En semaine, le groupe 1 présente un pic relatif marqué à **8 h** (environ 9,49 %), tandis que le groupe 2 atteint son maximum à **18 h** (environ 7,04 %). Les pourcentages sont des moyennes de proportions normalisées, pas des parts du trafic annuel.

![Profils horaires moyens par groupe, semaine et week-end](figures/profils-horaires.webp)

L’ACP ne crée pas les groupes : elle projette les profils en deux dimensions et les couleurs représentent les groupes obtenus par la CAH. Les deux méthodes produisent des regroupements proches, sans être identiques.

![Comparaison des groupes CAH et K-means sur le plan de l’ACP](figures/comparaison-cah-kmeans.webp)

## Structure du dépôt

```text
.
├── data/
│   └── profils_compteurs_2024.csv       # 159 profils préparés
├── figures/
│   ├── profils-horaires.webp
│   ├── acp-groupes.webp
│   └── comparaison-cah-kmeans.webp
├── scripts/
│   └── analyse_profils.R                # analyse à partir du CSV préparé
├── Rapport_Classification_ParisBike.Rmd # analyse complète depuis les données brutes
└── README.md
```

## Reproduire l’analyse à partir des profils préparés

**Prérequis :** R, Rscript et le package R `cluster`. Depuis la racine du dépôt :

```r
install.packages("cluster")
```

```bash
Rscript scripts/analyse_profils.R
```

Le script vérifie les colonnes et les sommes des profils, puis génère dans `resultats/` les silhouettes, les affectations CAH/K-means, la table de comparaison, le dendrogramme, les profils horaires et une projection ACP. Le dossier `resultats/` est généré localement et n’est pas versionné. Les numéros des groupes K-means sont alignés sur ceux de la CAH pour faciliter la comparaison : ces étiquettes sont arbitraires.

## Reproduire le rapport complet depuis les données brutes

1. Sur [Paris Data](https://opendata.paris.fr/explore/dataset/comptage-velo-historique-donnees-compteurs/information/), télécharger dans les pièces jointes l’archive `2024-comptage-velo-donnees-compteurs.zip`, puis la décompresser.
2. Placer son CSV à la racine du dépôt sous le nom `2024-comptage-velo-donnees-compteurs.csv`. Le rapport suppose ce nom ; si la source a changé, vérifier que les colonnes attendues sont toujours présentes.
3. Installer les dépendances et générer le rapport HTML :

```r
install.packages(c("data.table", "cluster", "rmarkdown", "knitr"))
rmarkdown::render("Rapport_Classification_ParisBike.Rmd", output_format = "html_document")
```

Cette exécution complète nécessite suffisamment d’espace disque et de mémoire. Elle reconstruit localement le fichier `profils_compteurs_2024.csv` à partir des données brutes ; le CSV préparé versionné reste dans `data/`.

## Limites et pistes

- La silhouette modérée suggère des groupes partiellement superposés ; le choix de deux groupes concerne les partitions examinées.
- La normalisation privilégie la forme des profils et ne compare pas le volume absolu de trafic.
- L’analyse de sensibilité du rapport montre que la standardisation des variables modifie l’affectation de 48 compteurs sur 159 : la partition dépend donc du poids accordé aux heures.
- Des moyennes annuelles peuvent masquer les effets saisonniers. Les comptages seuls ne permettent pas de déterminer le motif des déplacements ou de conclure à une panne.
- Plusieurs compteurs d’un même site ne sont pas nécessairement indépendants. Une suite possible serait de comparer les profils par saison ou par sens de circulation.

## Outils

**R · data.table · cluster · R Markdown · CAH de Ward · K-means · ACP · silhouette**
