# Reproduit la classification à partir des profils préparés.
# Exécution depuis la racine du dépôt : Rscript scripts/analyse_profils.R

if (!requireNamespace("cluster", quietly = TRUE)) {
  stop("Le package 'cluster' est nécessaire : install.packages('cluster').")
}

chemin <- file.path("data", "profils_compteurs_2024.csv")
if (!file.exists(chemin)) stop("Fichier introuvable : ", chemin)
profils <- read.csv(chemin, check.names = FALSE, stringsAsFactors = FALSE)

identifiant <- "Identifiant du compteur"
variables <- c(sprintf("semaine_%02d", 0:23), sprintf("week_end_%02d", 0:23))
manquantes <- setdiff(c(identifiant, variables), names(profils))
if (length(manquantes)) stop("Colonnes manquantes : ", paste(manquantes, collapse = ", "))
if (anyNA(profils[[identifiant]]) || anyDuplicated(profils[[identifiant]])) {
  stop("Les identifiants doivent être présents et uniques.")
}
if (!all(vapply(profils[variables], is.numeric, logical(1)))) {
  stop("Les 48 colonnes de profil doivent être numériques.")
}
x <- as.matrix(profils[variables])
if (nrow(x) < 7L || any(!is.finite(x)) || any(x < 0)) {
  stop("Les profils doivent être finis, non négatifs et au nombre d'au moins 7.")
}
if (any(abs(rowSums(x) - 1) > 1e-8)) stop("Chaque profil doit sommer à 1.")

# Distance euclidienne, Ward.D2 et choix du nombre de groupes.
distances <- dist(x, method = "euclidean")
cah <- hclust(distances, method = "ward.D2")
ks <- 2:6
silhouettes <- data.frame(
  groupes = ks,
  silhouette_moyenne = vapply(ks, function(k) {
    mean(cluster::silhouette(cutree(cah, k = k), distances)[, "sil_width"])
  }, numeric(1))
)
groupes_cah <- cutree(cah, k = 2)

# ACP centrée, sans réduction, sur les mêmes variables que la CAH.
acp <- prcomp(x, center = TRUE, scale. = FALSE)
variance <- acp$sdev^2 / sum(acp$sdev^2)

# K-means : mêmes profils, même nombre de groupes que la CAH.
set.seed(123)
km <- kmeans(x, centers = 2, nstart = 25)
groupes_km <- km$cluster
table_brute <- table(factor(groupes_cah, levels = 1:2),
                     factor(groupes_km, levels = 1:2))
# Les étiquettes d'un clustering sont arbitraires : les aligner avant comparaison.
if (table_brute[1, 2] + table_brute[2, 1] >
    table_brute[1, 1] + table_brute[2, 2]) {
  groupes_km <- 3L - groupes_km
}
comparaison <- table(CAH = groupes_cah, Kmeans = groupes_km)
silhouette_km <- mean(cluster::silhouette(groupes_km, distances)[, "sil_width"])
accord <- mean(groupes_cah == groupes_km)

dir.create("resultats", showWarnings = FALSE)
write.csv(silhouettes, file.path("resultats", "silhouettes_cah.csv"), row.names = FALSE)
write.csv(data.frame(identifiant = profils[[identifiant]], CAH = groupes_cah,
                     Kmeans = groupes_km),
          file.path("resultats", "groupes_compteurs.csv"), row.names = FALSE)
write.csv(as.data.frame.matrix(comparaison),
          file.path("resultats", "comparaison_partitions.csv"), row.names = TRUE)

couleurs <- c("blue", "darkorange")
png(file.path("resultats", "dendrogramme.png"), width = 1100, height = 700, res = 120)
plot(cah, labels = FALSE, main = "Classification hiérarchique des compteurs",
     xlab = "Compteurs", sub = "", ylab = "Hauteur de fusion")
dev.off()

png(file.path("resultats", "profils_horaires.png"), width = 1100, height = 700, res = 120)
maximum_moyen <- max(vapply(1:2, function(g) {
  max(colMeans(x[groupes_cah == g, , drop = FALSE]))
}, numeric(1)))
plot(NA, xlim = c(0, 23), ylim = c(0, maximum_moyen * 100),
     xlab = "Heure locale", ylab = "Proportion moyenne (%)",
     main = "Profils horaires moyens par groupe")
for (g in 1:2) {
  for (j in 1:2) {
    type_jour <- c("semaine", "week_end")[j]
    colonnes <- sprintf("%s_%02d", type_jour, 0:23)
    lignes <- colMeans(x[groupes_cah == g, colonnes, drop = FALSE]) * 100
    lines(0:23, lignes, col = couleurs[g], lty = j, lwd = 2)
  }
}
legend("topright", legend = c("Groupe 1 - semaine", "Groupe 1 - week-end",
                              "Groupe 2 - semaine", "Groupe 2 - week-end"),
       col = rep(couleurs, each = 2), lty = rep(1:2, 2), lwd = 2, cex = 0.8)
dev.off()

png(file.path("resultats", "acp_cah_kmeans.png"), width = 1400, height = 650, res = 120)
par(mfrow = c(1, 2))
for (methode in c("CAH de Ward", "K-means")) {
  groupe <- if (methode == "CAH de Ward") groupes_cah else groupes_km
  plot(acp$x[, 1], acp$x[, 2], col = couleurs[groupe], pch = 19,
       xlab = sprintf("Axe 1 (%.2f %%)", variance[1] * 100),
       ylab = sprintf("Axe 2 (%.2f %%)", variance[2] * 100), main = methode)
  legend("topright", legend = c("Groupe 1", "Groupe 2"),
         col = couleurs, pch = 19, cex = 0.8)
}
dev.off()

cat("\nEffectifs CAH :\n"); print(table(groupes_cah))
cat("\nSilhouettes CAH :\n"); print(silhouettes)
cat(sprintf("\nSilhouette K-means : %.3f\n", silhouette_km))
cat(sprintf("Concordance CAH/K-means : %.2f %%\n", 100 * accord))
cat(sprintf("Variance ACP axes 1 et 2 : %.2f %% et %.2f %%\n",
            100 * variance[1], 100 * variance[2]))
cat("\nRésultats enregistrés dans le dossier resultats/.\n")
