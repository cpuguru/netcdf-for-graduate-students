# Part 5: gridded data and discrete sampling geometries (R)
# Run from the scripts folder: Rscript part5_grids_and_dsg_r.R
library(ncdf4)

args <- commandArgs(trailingOnly = FALSE)
script <- sub("^--file=", "", args[grep("^--file=", args)])
DATA <- if (length(script)) file.path(dirname(normalizePath(script)), "..", "data") else file.path("..", "data")

# Mean of a (lon, lat) field weighted by cos(latitude), skipping missing cells.
area_weighted_mean <- function(field, lat) {
  w <- matrix(cos(lat * pi / 180), nrow = nrow(field), ncol = ncol(field), byrow = TRUE)
  valid <- !is.na(field)
  sum(field[valid] * w[valid]) / sum(w[valid])
}

# --- Gridded: NOAA OISST, one day on a 0.25 degree grid.
nc <- nc_open(file.path(DATA, "oisst_20260601.nc"))
lat <- ncvar_get(nc, "lat")
lon <- ncvar_get(nc, "lon")
sst <- ncvar_get(nc, "sst")                    # (lon, lat)
cat("OISST grid:", length(lat), "latitudes x", length(lon), "longitudes\n")
cat(sprintf("  global mean, unweighted: %.2f\n", mean(sst, na.rm = TRUE)))
cat(sprintf("  global mean, weighted by cos(latitude): %.2f\n", area_weighted_mean(sst, lat)))
ilat <- which(lat >= 30 & lat <= 45)
ilon <- which(lon >= 280 & lon <= 300)
sub <- sst[ilon, ilat]
cat(sprintf("  regional mean, unweighted: %.2f\n", mean(sub, na.rm = TRUE)))
cat(sprintf("  regional mean, weighted by cos(latitude): %.2f\n", area_weighted_mean(sub, lat[ilat])))
i <- which.min(abs(lat - 35.125))
cat(sprintf("  mean along %.3f N: %.2f\n", lat[i], mean(sst[, i], na.rm = TRUE)))
nc_close(nc)

# --- TrajectoryProfile: Blue Hen deployment stored as one long row dimension.
bh <- nc_open(file.path(DATA, "bluehen_deployment_subset.nc"))
cat("Blue Hen deployment\n")
cat("  featureType:", ncatt_get(bh, 0, "featureType")$value, "\n")
pid <- ncvar_get(bh, "profile_id")
depth <- ncvar_get(bh, "depth")
temp <- ncvar_get(bh, "temperature")
tflag <- ncvar_get(bh, "temperature_qartod_summary_flag")
profiles <- unique(pid)
cat("  rows:", length(pid), " profiles:", length(profiles), "\n")
# Rows of each profile are stored together, so a profile is a slice of rows.
starts <- c(1, which(diff(pid) != 0) + 1)
ends <- c(starts[-1] - 1, length(pid))
cat("  contiguous blocks of rows:", length(starts), "\n")
k <- which(pid[starts] == 1324502805)
rows <- starts[k]:ends[k]
cat(sprintf("  profile 1324502805: rows %d to %d, %d rows\n", starts[k], ends[k], length(rows)))
good <- !is.na(temp[rows]) & tflag[rows] == 1
cat("  good temperature rows in that profile:", sum(good), "\n")
deepest <- vapply(seq_along(starts), function(b) {
  s <- starts[b]:ends[b]
  ok <- !is.na(temp[s]) & tflag[s] == 1 & !is.na(depth[s])
  if (any(ok)) max(depth[s][ok]) else NA_real_
}, 0)
deepest <- deepest[!is.na(deepest)]
cat("  profiles with good temperature:", length(deepest), "\n")
cat(sprintf("  median deepest good temperature depth: %.2f m\n", median(deepest)))
nc_close(bh)

# --- Profiles: one Argo file holding two profiles of the same cycle.
ar <- nc_open(file.path(DATA, "argo_D1902311_113.nc"))
platform <- trimws(ncvar_get(ar, "PLATFORM_NUMBER")[1])
cat("Argo float", platform, "cycle", ncvar_get(ar, "CYCLE_NUMBER")[1], "\n")
cat("  featureType:", ncatt_get(ar, 0, "featureType")$value, "\n")
units <- ncatt_get(ar, "JULD", "units")$value
when <- as.POSIXct("1950-01-01", tz = "UTC") + ncvar_get(ar, "JULD")[1] * 86400
cat(sprintf("  time: %s UTC, position %.3f N, %.3f E\n", format(when, "%Y-%m-%d %H:%M:%S"),
            ncvar_get(ar, "LATITUDE")[1], ncvar_get(ar, "LONGITUDE")[1]))
pres <- ncvar_get(ar, "PRES_ADJUSTED")          # (N_LEVELS, N_PROF)
temp <- ncvar_get(ar, "TEMP_ADJUSTED")
psal <- ncvar_get(ar, "PSAL_ADJUSTED")
scheme <- ncvar_get(ar, "VERTICAL_SAMPLING_SCHEME")
mode <- ncvar_get(ar, "DATA_MODE")
qc_p <- ncvar_get(ar, "PRES_ADJUSTED_QC")
qc_t <- ncvar_get(ar, "TEMP_ADJUSTED_QC")
qc_s <- ncvar_get(ar, "PSAL_ADJUSTED_QC")
for (p in 1:ncol(pres)) {
  chars <- function(x) strsplit(x[p], "")[[1]]
  good <- !is.na(pres[, p]) & !is.na(temp[, p]) & !is.na(psal[, p]) &
    chars(qc_p) == "1" & chars(qc_t) == "1" & chars(qc_s) == "1"
  cat(sprintf("  profile %d: %s, data mode %s\n", p, sub(":.*", "", scheme[p]), substr(mode, p, p)))
  cat(sprintf("    good levels: %d of %d, pressure %.2f to %.2f dbar\n", sum(good), nrow(pres),
              min(pres[good, p]), max(pres[good, p])))
  cat(sprintf("    temperature %.2f to %.2f, salinity %.2f to %.2f\n",
              min(temp[good, p]), max(temp[good, p]), min(psal[good, p]), max(psal[good, p])))
}
nc_close(ar)
