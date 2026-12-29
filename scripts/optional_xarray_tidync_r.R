# Optional: the same OISST subset with tidync (R).
# Run after installing tidync. From the scripts folder: Rscript optional_xarray_tidync_r.R
.libPaths(c(file.path(dirname(normalizePath(sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)))), "..", "Rlib"), .libPaths()))
library(tidync)

args <- commandArgs(trailingOnly = FALSE)
script <- sub("^--file=", "", args[grep("^--file=", args)])
DATA <- if (length(script)) file.path(dirname(normalizePath(script)), "..", "data") else file.path("..", "data")
t <- tidync(file.path(DATA, "oisst_20260601.nc"))
print(t)
x <- t |> hyper_filter(lat = lat >= 30 & lat <= 45, lon = lon >= 280 & lon <= 300) |> hyper_tibble()
cat("subset rows:", nrow(x), "\n")
cat(sprintf("subset mean: %.2f\n", mean(x$sst, na.rm = TRUE)))
